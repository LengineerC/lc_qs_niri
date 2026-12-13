// Run with node tests/calendar.test.cjs
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
process.env.TZ = 'America/New_York';
const dates = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, '../common/Calendar.js'), 'utf8')
    .replace(/^\.pragma library\s*/, ''), dates);

const day = dates.localDate('2027-01-01');
for (const [start, expected] of [[0, '2026-12-27'], [1, '2026-12-28'], [6, '2026-12-26']])
    assert.equal(dates.dateKey(dates.startOfWeek(day, start)), expected);
assert.equal(dates.dateKey(dates.shiftMonth(dates.localDate('2024-01-31'), 1)), '2024-02-29');
for (const start of ['2026-03-07', '2026-10-31']) {
    const next = dates.addDays(dates.localDate(start), 2);
    assert.equal(next.getHours(), 12);
    assert.equal(next.getDay(), 1);
}
for (const [input, expected] of [['', ''], ['930', '09:30'], ['9:30', '09:30'],
    ['07：30', '07:30'], ['23:59', '23:59'], ['24:00', null], ['12:60', null], ['abc', null]])
    assert.equal(dates.parseTime(input), expected);

const tasks = ['09:30', '10:00', '09:30', '', '08:00'].map((time, id) => ({
    id, time, date: id === 4 ? '2027-01-02' : '2027-01-01',
    minutes: 25, completed: false, deadline: 0, remaining: 0
}));
assert.deepEqual(Array.from(dates.agenda(tasks, day, 1), t => t.id), [3, 0, 2, 1]);
assert.deepEqual(Array.from(dates.agenda(tasks, day, 7), t => t.id), [3, 0, 2, 1, 4]);

const now = dates.localDate('2027-01-01', '09:30').getTime();
let state = dates.alarms(tasks, now - 1);
assert.equal(state.next, now);
state = dates.alarms(state.updated, now);
assert.deepEqual(Array.from(state.due, t => t.id), [0, 2]);
assert.equal(state.next, now + 30 * 60000);
assert.equal(dates.alarms(JSON.parse(JSON.stringify(state.updated)), now + 1000).due.length, 0);
assert.equal(dates.alarms([{ ...tasks[0], completed: true }], now).next, Infinity);
assert.equal(dates.alarms([tasks[0]], now + 3600000).due.length, 0);

let focus = dates.toggleFocus(state.updated, 1, now);
focus = dates.toggleFocus(focus, 0, now + 1000);
assert.equal(dates.countdown(focus[1].remaining), '24:59');
assert.equal(focus[1].deadline, 0);
focus = dates.toggleFocus(focus, 1, now + 3000);
assert.equal(focus[1].deadline, now + 1502000);
assert.equal(focus[0].remaining, 1498000);
state = dates.alarms(focus, focus[1].deadline);
assert.equal(state.finished.length, 1);
assert.equal(state.updated[1].deadline, 0);
assert.equal(state.updated[1].completed, false);
assert.equal(dates.alarms(state.updated, focus[1].deadline).finished.length, 0);
console.log('PASS: local calendar, agenda, time entry, reminders and independent focus sessions');

const event = (date, time, endDate, endTime) => ({
    id: date + time, text: 'Local event', date, time, endDate, endTime,
    minutes: 0, completed: false, deadline: 0, remaining: 0
});
const first = dates.localDate('2026-12-28');
const meeting = event('2027-01-01', '09:00', '2027-01-01', '10:00');
const evening = event('2027-01-01', '23:00', '2027-01-02', '02:00');
const vacation = event('2026-12-26', '', '2026-12-30', '');
const layout = dates.weekLayout([
    vacation, event('2026-12-29', '', '2026-12-29', ''),
    event('2026-12-31', '', '2027-01-08', ''), meeting, evening,
    event('2027-01-01', '09:30', '2027-01-01', '10:30'),
    event('2027-01-01', '10:30', '2027-01-01', '11:30'),
    event('2027-01-03', '23:45', '2027-01-04', '00:00'),
    event('2027-01-04', '09:00', '2027-01-04', '10:00')
], first);
assert.equal(layout.count, 8);
assert.equal(layout.rows, 2);
assert.deepEqual(Array.from(layout.allDay, t => [t.day, t.span, t.lane]),
    [[0, 3, 0], [1, 1, 1], [3, 4, 0]]);
assert.deepEqual(Array.from(layout.timed, t => [t.day, t.from, t.to, t.lane, t.lanes]), [
    [4, 540, 600, 0, 2], [4, 570, 630, 1, 2], [4, 630, 690, 0, 1],
    [4, 1380, 1440, 0, 1], [5, 0, 120, 0, 1], [6, 1425, 1440, 0, 1]
]);
assert.equal(dates.agenda([evening], dates.addDays(day, 1), 1).length, 1);
assert.deepEqual(Array.from(dates.dayCounts([vacation], first, 7), t => t.total), [1,1,1,0,0,0,0]);
assert.equal(dates.upcoming([evening, meeting], day).next.task, evening);
assert.equal(dates.upcoming([evening, meeting], dates.localDate('2027-01-02', '01:00')).current.task, evening);
assert.equal(dates.bounds(tasks[0]).end - dates.bounds(tasks[0]).start, 3600000);
assert.equal(dates.toggleFocus([meeting], meeting.id, now)[0].deadline, 0);
assert.equal(dates.reminderTime({...meeting, reminder: -1}), Infinity);
assert.equal(dates.reminderTime({...meeting, reminder: 15}), dates.localDate(meeting.date, '08:45').getTime());
assert.equal(dates.reminderTime({...vacation, reminder: 0}), dates.localDate(vacation.date, '09:00').getTime());
const alert = {...vacation, reminder: 0, reminderClock: '17:42'};
const at = dates.localDate(alert.date, '17:42').getTime();
assert.equal(dates.reminderTime(alert), at);
assert.equal(dates.reminderTime({...alert, reminderClock: '00:00'}), dates.localDate(alert.date, '00:00').getTime());
assert.equal(dates.reminderTime({...alert, reminder: -1}), Infinity);
assert.equal(dates.reminderTime({...alert, completed: true}), Infinity);
assert.equal(dates.alarms([alert], at - 1).next, at);
const delivered = dates.alarms([alert], at);
assert.equal(delivered.due.length, 1);
assert.equal(dates.alarms(delivered.updated, at + 1000).due.length, 0);
assert.equal(dates.scheduledReminder(delivered.updated[0]), at);
assert.equal(dates.reminderTime({...meeting, reminder: 5, reminderClock: '17:42'}),
    dates.localDate(meeting.date, '08:55').getTime());
console.log('PASS: week grid, lanes, midnight, all-day spans, old records and alerts without timers');

for (let hour = 0; hour < 24; ++hour) {
    const canonical = String(hour).padStart(2, '0') + ':07';
    const field = dates.editorTime(canonical, true);
    assert.equal(field, String(hour % 12 || 12).padStart(2, '0') + ':07');
    assert.equal(dates.clockTime(field, true, hour >= 12), canonical);
    assert.equal(dates.clockTime(dates.editorTime(canonical, false), false, false), canonical);
}
assert.equal(dates.clockTime('12:00', true, false), '00:00');
assert.equal(dates.clockTime('12:00', true, true), '12:00');
assert.equal(dates.clockTime('05:42', true, true), '17:42');
for (const input of ['00:01', '13:00', '09:60', '', '01:']) {
    assert.equal(dates.clockTime(input, true, false), '');
}
console.log('PASS: 12/24-hour editor round trips, midnight, noon and invalid times');
