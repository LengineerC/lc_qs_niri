// Run with: node tests/bar-datetime.test.cjs
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, '../modules/bar/BarDateTime.js'), 'utf8')
    .replace(/^\.pragma library\s*/, ''), context);
const cases = [
    ['HH:mm', false, ['HH', 'mm']],
    ['HH:mm:ss', false, ['HH', 'mm', 'ss']],
    ['h:mm AP', false, ['h', 'mm', 'AP']],
    ["hh'时'mm'分'", false, ["hh'时'", "mm'分'"]],
    ["HH 'o''clock' mm", false, ["HH'o''clock'", 'mm']],
    ['ss:mm:HH', false, ['ss', 'mm', 'HH']],
    ['HH:mm:ss.zzz ttt', false, ['HH', 'mm', 'ss', 'zzz', 'ttt']],
    ['MMM dd ddd', true, ['MMM', 'dd', 'ddd']],
    ['dddd, MMMM d yyyy', true, ['ddd', 'MMM', 'd', 'yyyy']],
    ['dd/MM/yyyy', true, ['dd', 'MM', 'yyyy']],
    ['yyyy年MM月dd日', true, ['yyyy年', 'MM月', 'dd日']],
    ["yyyy 'year' MMMM dd", true, ["yyyy'year'", 'MMM', 'dd']],
    ['', false, []]
];
for (const [format, date, expected] of cases)
    assert.deepEqual(Array.from(context.fieldFormats(format, date)), expected, format);
console.log(`${cases.length} configurable vertical date/time format cases passed`);

vm.runInContext(fs.readFileSync(path.join(__dirname, '../common/ClockFormat.js'), 'utf8')
    .replace(/^\.pragma library\s*/, ''), context);
const cycles = [
    ['HH:mm', 'hh:mm AP'],
    ['H:mm:ss', 'h:mm:ss AP'],
    ["HH'时'mm'分'", "hh'时'mm'分' AP"],
    ["HH:mm 'AP o''clock'", "hh:mm 'AP o''clock' AP"],
    ['HH:mm:ss.zzz ttt', 'hh:mm:ss.zzz ttt AP']
];
for (const [full, half] of cycles) {
    assert.equal(context.isTwelveHour(full), false);
    assert.equal(context.isTwelveHour(half), true);
    assert.equal(context.withHourCycle(full, true), half);
    assert.equal(context.withHourCycle(half, false), full);
    assert.equal(context.withHourCycle(half, true), half);
}
assert.equal(context.isTwelveHour("hh:mm 'AP'"), false);
assert.equal(context.isTwelveHour('HH:mm AP'), false);
assert.equal(context.withHourCycle('ap h:mm', false), 'H:mm');
assert.equal(context.withHourCycle('hh:mm AP t', false), 'HH:mm t');
assert.equal(context.withHourCycle('hh:mm', true), 'hh:mm AP');
assert.deepEqual(Array.from(context.fieldFormats('h:mm aP', false)), ['h', 'mm', 'aP']);
for (const [hour, expected] of [[0, 12], [1, 1], [11, 11], [12, 12], [13, 1], [23, 11]]) {
    const date = new Date(2026, 11, 12, hour);
    assert.equal(context.verticalField("hh'时'", date), String(expected).padStart(2, '0') + "'时'");
    assert.equal(context.verticalField("h'h'", date), expected + "'h'");
    assert.equal(context.verticalField('AP', date), 'AP');
}
