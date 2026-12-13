pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import "../common/Calendar.js" as Dates

Singleton {
    id: root

    property var tasks: []
    property bool initialized: false
    property bool storageError: false
    property int sequence: 0
    readonly property var runningTask: tasks.find(task => task.deadline > 0) ?? null
    property bool saving: false

    function refresh(): void {
        if (storageError && initialized)
            commit(tasks);
        else if (!saving)
            storage.reload();
    }

    function load(): void {
        // Construct at shell startup so reminders also work with the panel closed.
    }

    function commit(next): void {
        if (!initialized)
            return;
        schedule(next, true);
    }

    function saveTask(id, values): void {
        const span = Dates.bounds(values);
        if (!values.text || !Number.isInteger(values.minutes)
                || values.minutes < 0 || values.minutes > 180
                || !!values.time !== !!values.endTime || !(span.end > span.start))
            return;
        if (!id) {
            commit(tasks.concat([Object.assign(values, {
                id: Date.now() + "-" + (++sequence), completed: false, remaining: 0, deadline: 0
            })]));
        } else {
            commit(tasks.map(t => t.id !== id ? t : Object.assign({}, t, values,
                Dates.scheduledReminder(t) === Dates.scheduledReminder(values) ? {} : { reminded: false },
                t.minutes === values.minutes ? {} : { remaining: 0, deadline: 0 })));
        }
    }

    function toggleDone(id): void {
        commit(tasks.map(t => t.id !== id ? t : Object.assign({}, t, {
            completed: !t.completed, deadline: 0, remaining: 0
        })));
    }

    function removeTask(id): void {
        commit(tasks.filter(t => t.id !== id));
    }

    function toggleFocus(id): void {
        commit(Dates.toggleFocus(tasks, id, Date.now()));
    }

    function resetFocus(id): void {
        commit(tasks.map(t => t.id !== id ? t : Object.assign({}, t, {
            deadline: 0, remaining: 0
        })));
    }

    function notify(key, items): void {
        if (!items.length)
            return;
        const body = items.map(t => {
            const time = t.time ? Qt.formatTime(Dates.localDate(t.date, t.time),
                ShellSettings.use12HourClock ? "h:mm AP" : "HH:mm") : I18n.tr("calendarAllDay");
            const when = key === "calendarReminder" ? t.date + " " + time + "  " : "";
            return when + t.text + (t.location ? " · " + t.location : "");
        })
            .join("\n").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        Quickshell.execDetached(["notify-send", "--app-name=QuickShell", "--icon=appointment-soon",
            "--", I18n.tr(key), body]);
    }

    function schedule(items, changed): void {
        alarm.stop();
        const now = Date.now();
        const result = Dates.alarms(items, now);
        if (changed || result.updated.some((t, i) => t !== items[i])) {
            tasks = result.updated;
            saving = true;
            storage.setText(JSON.stringify({ version: 1, tasks: tasks }, null, 2));
        }
        notify("calendarReminder", result.due);
        notify("calendarFocusDone", result.finished);
        if (Number.isFinite(result.next)) {
            // Recheck wall time after sleep or a clock adjustment.
            alarm.interval = Math.max(1, Math.min(60000, result.next - now));
            alarm.start();
        }
    }

    Timer {
        id: alarm
        onTriggered: root.schedule(root.tasks, false)
    }

    FileView {
        id: storage
        path: ShellSettings.ready ? ShellSettings.stateDirectory + "/calendar-tasks.json" : ""
        atomicWrites: true
        printErrors: false
        watchChanges: false

        onLoaded: {
            if (!ShellSettings.ready)
                return;
            try {
                const data = JSON.parse(text());
                if (data.version !== 1 || !Array.isArray(data.tasks)
                        || !data.tasks.every(t => t && typeof t.id === "string"
                            && typeof t.text === "string" && typeof t.date === "string"
                            && Dates.dateKey(Dates.localDate(t.date)) === t.date
                            && typeof t.time === "string" && Dates.parseTime(t.time) === t.time
                            && (t.reminderClock === undefined || (typeof t.reminderClock === "string"
                                && Dates.parseTime(t.reminderClock) === t.reminderClock))
                            && Number.isInteger(t.minutes) && t.minutes >= 0 && t.minutes <= 180
                            && (t.endDate === undefined || (typeof t.endDate === "string"
                                && Dates.dateKey(Dates.localDate(t.endDate)) === t.endDate))
                            && (t.endTime === undefined || (typeof t.endTime === "string"
                                && Dates.parseTime(t.endTime) === t.endTime))
                            && typeof t.completed === "boolean"
                            && Number.isFinite(t.deadline) && Number.isFinite(t.remaining)))
                    throw new Error("Invalid calendar data");
                root.storageError = false;
                root.tasks = data.tasks;
                root.initialized = true;
                Qt.callLater(() => root.schedule(root.tasks, false));
            } catch (error) {
                root.storageError = true;
                console.warn("CalendarService:", error);
            }
        }
        onLoadFailed: error => {
            if (!ShellSettings.ready)
                return;
            root.initialized = error === FileViewError.FileNotFound;
            root.storageError = !root.initialized;
        }
        onSaveFailed: { root.saving = false; root.storageError = true; }
        onSaved: { root.saving = false; root.storageError = false; }
    }
}
