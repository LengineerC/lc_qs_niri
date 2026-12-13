.pragma library

// Calendar dates are local wall dates. Noon avoids DST transitions at midnight.
function addDays(day, count) {
    return new Date(day.getFullYear(), day.getMonth(), day.getDate() + count, 12);
}

function startOfWeek(day, firstDay) {
    return addDays(day, -((day.getDay() - firstDay + 7) % 7));
}

function shiftMonth(day, delta) {
    const last = new Date(day.getFullYear(), day.getMonth() + delta + 1, 0, 12);
    last.setDate(Math.min(day.getDate(), last.getDate()));
    return last;
}

function dateKey(day) {
    return [day.getFullYear(), String(day.getMonth() + 1).padStart(2, "0"),
        String(day.getDate()).padStart(2, "0")].join("-");
}

function localDate(key, time) {
    const [year, month, day] = key.split("-").map(Number);
    const [h, m] = (time || "12:00").split(":").map(Number);
    return new Date(year, month - 1, day, h, m);
}

function parseTime(value) {
    if (!value.trim())
        return "";
    const match = /^(\d{1,2})[:：]?(\d{2})$/.exec(value.trim());
    if (!match || Number(match[1]) > 23 || Number(match[2]) > 59)
        return null;
    return match[1].padStart(2, "0") + ":" + match[2];
}

function agenda(tasks, start, days) {
    const first = localDate(dateKey(start), "00:00");
    const end = dateKey(addDays(start, days));
    return tasks.filter(t => t.date < end && bounds(t).end > first).sort((a, b) => {
        const left = a.date + a.time;
        const right = b.date + b.time;
        return left < right ? -1 : left > right ? 1 : 0;
    });
}

function countdown(ms) {
    const seconds = Math.max(0, Math.ceil(ms / 1000));
    return String(Math.floor(seconds / 60)).padStart(2, "0")
        + ":" + String(seconds % 60).padStart(2, "0");
}

// Only one planner task runs at a time. Keep each paused task's own balance.
function toggleFocus(tasks, id, now) {
    if (!tasks.some(t => t.id === id && !t.completed && t.minutes > 0))
        return tasks;
    return tasks.map(t => {
        if (t.deadline)
            return Object.assign({}, t, { deadline: 0, remaining: Math.max(0, t.deadline - now) });
        if (t.id === id)
            return Object.assign({}, t, { deadline: now + (t.remaining || t.minutes * 60000), remaining: 0 });
        return t;
    });
}

function allDayReminderClock(task) {
    // Older all-day reminders stored only the enabled flag.
    return task.reminderClock ?? (task.reminder === 0 ? "09:00" : "");
}

function scheduledReminder(task) {
    const lead = task.reminder ?? (task.time ? 0 : -1);
    if (lead < 0)
        return Infinity;
    const time = task.time || allDayReminderClock(task);
    return time ? localDate(task.date, time).getTime() - lead * 60000 : Infinity;
}

function reminderTime(task) {
    return task.completed || task.reminded ? Infinity : scheduledReminder(task);
}

// Batch simultaneous reminders and persist their delivery before the next check.
function alarms(tasks, now) {
    let next = Infinity;
    const due = [];
    const finished = [];
    const updated = tasks.map(task => {
        const at = reminderTime(task);
        let t = task;
        if (at <= now) {
            if (now - at < 3600000)
                due.push(t);
            t = Object.assign({}, t, { reminded: true });
        } else {
            next = Math.min(next, at);
        }
        if (t.deadline && t.deadline <= now) {
            finished.push(t);
            t = Object.assign({}, t, { deadline: 0, remaining: 0 });
        }
        next = Math.min(next, t.deadline || Infinity);
        return t;
    });
    return { updated, next, due, finished };
}

// End dates are inclusive for all-day entries. Existing timed tasks have no
// end fields, so show a one-hour slot without changing their focus duration.
function bounds(task) {
    const start = localDate(task.date, task.time || "00:00");
    let end;
    if (!task.time) {
        end = localDate(task.endDate || task.date, "00:00");
        end.setDate(end.getDate() + 1);
    } else if (task.endTime) {
        end = localDate(task.endDate || task.date, task.endTime);
    } else {
        end = new Date(start.getTime() + 3600000);
    }
    return { start, end };
}

function dayDistance(a, b) {
    const ordinal = d => Date.UTC(d.getFullYear(), d.getMonth(), d.getDate());
    return (ordinal(b) - ordinal(a)) / 86400000;
}

function minutes(day) {
    return day.getHours() * 60 + day.getMinutes();
}

// Assign consecutive overlap groups independently, so a busy morning doesn't
// reduce the width of an unrelated afternoon appointment.
function layoutDay(parts) {
    parts.sort((a, b) => a.from - b.from || b.to - a.to);
    let first = 0;
    while (first < parts.length) {
        let last = first;
        let limit = parts[first].to;
        const ends = [];
        while (last < parts.length && parts[last].from < limit) {
            const part = parts[last++];
            const free = ends.findIndex(end => end <= part.from);
            part.lane = free < 0 ? ends.length : free;
            ends[part.lane] = part.to;
            limit = Math.max(limit, part.to);
        }
        for (let i = first; i < last; i++)
            parts[i].lanes = ends.length;
        first = last;
    }
}

function weekLayout(tasks, first) {
    const days = Array.from({ length: 7 }, () => []);
    const allDay = [];
    let count = 0;
    const lastKey = dateKey(addDays(first, 6));
    for (const task of tasks) {
        if (task.date > lastKey)
            continue;
        const { start, end } = bounds(task);
        const a = dayDistance(first, start);
        const b = dayDistance(first, end);
        const left = Math.max(0, a);
        const right = Math.min(7, b + (minutes(end) ? 1 : 0));
        if (right <= left || !(end > start))
            continue;
        count++;
        if (!task.time) {
            allDay.push({ task, day: left, span: right - left });
            continue;
        }
        for (let day = left; day < right; day++) {
            const from = day === a ? minutes(start) : 0;
            const to = day === b ? minutes(end) : 1440;
            if (to > from)
                days[day].push({ task, day, from, to });
        }
    }
    allDay.sort((a, b) => a.day - b.day || b.span - a.span);
    const lanes = [];
    for (const entry of allDay) {
        const free = lanes.findIndex(end => end <= entry.day);
        entry.lane = free < 0 ? lanes.length : free;
        lanes[entry.lane] = entry.day + entry.span;
    }
    days.forEach(layoutDay);
    return { allDay, rows: lanes.length, timed: [].concat(...days), count };
}

function upcoming(tasks, now) {
    const today = dateKey(now);
    let current = null;
    let ended = false;
    let next = null;
    for (const task of tasks) {
        if (!task.time || task.completed || task.date > today)
            continue;
        const { start, end } = bounds(task);
        if (end <= now && dateKey(end) === today)
            ended = true;
        if (start <= now && end > now && (!current || start > current.start))
            current = { task, start, end };
        if (start > now && (!next || start < next.start))
            next = { task, start, end };
    }
    return { current, next, ended };
}

// Count only the visible date cells, even for events covering several years.
function dayCounts(tasks, first, size) {
    const counts = Array.from({ length: size }, () => ({ total: 0, pending: 0 }));
    for (const task of agenda(tasks, first, size)) {
        const { start, end } = bounds(task);
        const stop = Math.min(size, dayDistance(first, end) + (minutes(end) ? 1 : 0));
        for (let i = Math.max(0, dayDistance(first, start)); i < stop; i++) {
            counts[i].total++;
            if (!task.completed)
                counts[i].pending++;
        }
    }
    return counts;
}

// The editor shows the preferred hour cycle. Calendar files always use HH:mm.
function editorTime(value, twelve) {
    if (!value || !twelve)
        return value;
    return String(Number(value.slice(0, 2)) % 12 || 12).padStart(2, "0") + value.slice(2);
}

function clockTime(text, twelve, pm) {
    const time = parseTime(text);
    if (!time || !twelve)
        return time || "";
    const hour = Number(time.slice(0, 2));
    if (hour < 1 || hour > 12)
        return "";
    return String(hour % 12 + (pm ? 12 : 0)).padStart(2, "0") + time.slice(2);
}
