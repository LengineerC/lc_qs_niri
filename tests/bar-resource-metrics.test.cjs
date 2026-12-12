// Run with: node tests/bar-resource-metrics.test.cjs
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const repo = path.join(__dirname, '..');
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(
    path.join(repo, 'modules/bar/BarResourceMetrics.js'), 'utf8')
    .replace(/^\.pragma library\s*/, ''), context);

assert.deepEqual(Array.from(context.resourceKeys(true, true, true)),
    ['cpu', 'memory', 'temperature']);
assert.deepEqual(Array.from(context.resourceKeys(false, true, true)),
    ['memory', 'temperature']);
assert.deepEqual(Array.from(context.resourceKeys(true, false, true)),
    ['cpu', 'temperature']);
assert.deepEqual(Array.from(context.resourceKeys(true, true, false)),
    ['cpu', 'memory']);
assert.deepEqual(Array.from(context.resourceKeys(false, false, false)), []);
assert.deepEqual(Array.from(context.resourceKeys()), []);

const percentages = [
    [0, '0%'],
    [0.001, '0%'],
    [0.237, '24%'],
    [0.999, '100%'],
    [-0.2, '0%'],
    [1.5, '100%'],
    [Number.NaN, '0%'],
    ['0.5', '50%']
];
for (const [value, expected] of percentages)
    assert.equal(context.percentageText(value), expected, String(value));

assert.equal(context.temperatureText(42.6, true), '43°C');
assert.equal(context.temperatureText(42.6, false), '--°C');
assert.equal(context.temperatureText(undefined, false), '--°C');

const service = {
    cpuUsage: 0.44,
    memoryUsage: 0.66,
    cpuTemperature: 43,
    temperatureAvailable: true
};
assert.equal(context.progressFor('cpu', service), 0.44);
assert.equal(context.progressFor('memory', service), 0.66);
assert.equal(context.progressFor('temperature', service), 0.43);
assert.equal(context.progressFor('cpu', {...service, cpuUsage: 2}), 1);
assert.equal(context.progressFor('memory', {...service, memoryUsage: -1}), 0);
assert.equal(context.progressFor('temperature',
    {...service, temperatureAvailable: false}), 0);
assert.equal(context.progressFor('unknown', service), 0);

// A changed sample with the same displayed number must not restart Canvas painting.
assert.equal(context.progressFor('cpu', {...service, cpuUsage: 0.443}), 0.44);
assert.equal(context.progressFor('memory', {...service, memoryUsage: 0.656}), 0.66);
assert.equal(context.progressFor('temperature', {...service, cpuTemperature: 42.6}), 0.43);
assert.equal(context.progressFor('cpu', {...service, cpuUsage: 0.446}), 0.45);

assert.equal(context.textFor('cpu', service), '44%');
assert.equal(context.textFor('memory', service), '66%');
assert.equal(context.textFor('temperature', service), '43°C');
assert.equal(context.textFor('unknown', service), '');
assert.equal(context.warningFor('cpu', {...service, cpuUsage: 0.9}), true);
assert.equal(context.warningFor('cpu', {...service, cpuUsage: 0.899}), false);
assert.equal(context.warningFor('memory', {...service, memoryUsage: 0.9}), true);
assert.equal(context.warningFor('temperature',
    {...service, cpuTemperature: 85}), true);
assert.equal(context.warningFor('temperature',
    {...service, cpuTemperature: 84.9}), false);
assert.equal(context.warningFor('temperature',
    {...service, temperatureAvailable: false, cpuTemperature: 90}), false);
assert.equal(context.warningFor('unknown', service), false);
assert.equal(context.iconFor('cpu'), '󰻠');
assert.equal(context.iconFor('memory'), '󰍛');
assert.equal(context.iconFor('temperature'), '󰔏');
assert.equal(context.iconFor('unknown'), '󰍛');
assert.equal(context.reservedTextWidthFor('cpu', 30, 40), 30);
assert.equal(context.reservedTextWidthFor('memory', 30, 40), 30);
assert.equal(context.reservedTextWidthFor('temperature', 30, 40), 40);

// Guard the actual flicker regression: the Repeater model must only depend on
// settings toggles, never on the 2-second resource samples.
const moduleSource = fs.readFileSync(
    path.join(repo, 'modules/bar/PerformanceModule.qml'), 'utf8');
const modelStart = moduleSource.indexOf('readonly property var shownMetrics:');
assert.ok(modelStart >= 0);
const modelBlock = moduleSource.slice(modelStart,
    moduleSource.indexOf('\n\n', modelStart));
assert.ok(!/ResourceService/.test(modelBlock),
    'shownMetrics must not read live ResourceService values');
assert.ok(/ShellSettings\.showCpuUsage/.test(modelBlock));
assert.ok(/ShellSettings\.showMemoryUsage/.test(modelBlock));
assert.ok(/ShellSettings\.showCpuTemperature/.test(modelBlock));
assert.ok(/model: root\.compact \? \[\] : root\.shownMetrics/.test(moduleSource));
assert.ok(/required property string modelData/.test(moduleSource));

// TimeModule already relies on this render target to avoid Canvas flicker.
const discSource = fs.readFileSync(
    path.join(repo, 'modules/bar/ProgressDisc.qml'), 'utf8');
assert.ok(/renderTarget: Canvas\.Image/.test(discSource));

console.log('Bar resource metric selection, formatting, and repaint guards passed');
