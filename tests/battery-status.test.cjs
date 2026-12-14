// Run with: node tests/battery-status.test.cjs
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const context = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, '../services/BatteryStatus.js'), 'utf8')
    .replace(/^\.pragma library\s*/, ''), context);
const states = {Unknown: 0, Charging: 1, Discharging: 2, Empty: 3, FullyCharged: 4, PendingCharge: 5};
const {Charging, Discharging, PendingCharge, FullyCharged} = states;

function reading({state = Charging, level = 0.99, pluggedIn = true, idle = true,
                  status = '', limit = 0, data = ''} = {}) {
    const kernel = 'POWER_SUPPLY_STATUS=' + status + '\n' + data;
    return {...context.resolve(states, state, level, pluggedIn, idle, kernel, limit)};
}

// A stale charging state must not override a full battery or a stopped controller.
assert.equal(reading().state, FullyCharged);
assert.equal(reading({idle: false}).state, Charging);
assert.equal(reading({data: 'POWER_SUPPLY_POWER_NOW=2500000'}).state, Charging);
assert.equal(reading({data: 'POWER_SUPPLY_CURRENT_NOW=300000'}).state, Charging);
assert.equal(reading({data: 'POWER_SUPPLY_POWER_NOW=0\nPOWER_SUPPLY_CURRENT_NOW=300000'}).state, Charging);
assert.deepEqual(reading({level: 0.8, status: 'Full', data: 'POWER_SUPPLY_CAPACITY=100'}),
    {state: FullyCharged, percentage: 1, atLimit: false});
assert.equal(reading({level: 0.975, data: 'POWER_SUPPLY_CAPACITY_LEVEL=Full'}).state, FullyCharged);

// A charge ceiling must be reported by the device. 80% alone is not a limit.
assert.deepEqual(reading({level: 0.8, limit: 80, status: 'Not charging'}),
    {state: PendingCharge, percentage: 0.8, atLimit: true});
assert.equal(reading({level: 0.8, limit: 80, idle: false}).state, Charging);
assert.equal(reading({level: 0.8, limit: 80, state: FullyCharged}).atLimit, true);
assert.equal(reading({level: 0.8, idle: false}).atLimit, false);
assert.equal(reading({level: 0.8, state: PendingCharge}).state, PendingCharge);
assert.equal(reading({level: 0.8, data: 'POWER_SUPPLY_POWER_NOW=0'}).state, PendingCharge);
assert.equal(reading({level: 0.8, status: 'Not charging'}).atLimit, false);

// Unplugging invalidates old sysfs readings. Discharge wins even with AC attached.
assert.deepEqual(reading({state: Discharging, pluggedIn: false, status: 'Full', limit: 80}),
    {state: Discharging, percentage: 0.99, atLimit: false});
assert.equal(reading({state: Discharging, status: 'Full'}).state, Discharging);
assert.equal(reading({status: 'Discharging'}).state, Discharging);
assert.equal(reading({level: 0.65, data: 'POWER_SUPPLY_CAPACITY=255'}).percentage, 0.65);
