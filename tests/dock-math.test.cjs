// Run with: node tests/dock-math.test.cjs
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(
    path.join(__dirname, '../modules/dock/DockMath.js'), 'utf8')
    .replace(/^\.pragma library\s*/, ''), context);

const entries = [
    {id: 'firefox.desktop', name: 'Firefox', startupClass: 'firefox'},
    {id: 'org.gnome.Nautilus.desktop', name: 'Files',
        startupClass: 'org.gnome.Nautilus'},
    {id: 'code.desktop', name: 'Code', startupClass: 'code'}
];

assert.deepEqual(Array.from(context.uniquePinnedIds(
    ['firefox', 'firefox', ' code.desktop ', ''])),
['firefox', 'code.desktop']);
assert.equal(context.resolvePinned(['files', 'unknown'], entries)[0].name,
    'Files');
assert.equal(context.resolvePinned(['code'], entries)[0].id,
    'code.desktop');
assert.equal(context.pinnedMatches(entries[1], 'files'), true);
assert.equal(context.pinnedMatches(entries[1], 'org.gnome.Nautilus'), true);
assert.equal(context.pinnedMatches(entries[1], 'org.gnome.Nautilus.desktop'),
    true);
assert.equal(context.pinnedMatches(entries[0], 'files'), false);
assert.equal(context.isPinned(entries[1], ['firefox', 'files']), true);
assert.deepEqual(Array.from(context.removePinned(
    ['firefox', 'files', 'org.gnome.Nautilus'], entries[1])), ['firefox']);

const windows = [
    {id: 1, appId: 'firefox', title: 'Mozilla'},
    {id: 2, appId: 'firefox', title: 'Reader'},
    {id: 3, app_id: 'kitty', title: 'Terminal'}
];
const model = context.buildModel(['firefox', 'files'], entries, windows);
assert.equal(model.length, 3);
assert.equal(model[0].windows.length, 2);
assert.equal(model[1].windows.length, 0);
assert.equal(model[2].entry.name, 'kitty');
assert.equal(context.isActive(model[0], 2), true);
assert.equal(context.isActive(model[0], 3), false);
assert.equal(context.closeTarget(model[0], 2), 2);
assert.deepEqual(Array.from(context.reorder(
    ['firefox', 'files', 'code'], 0, 2)),
['files', 'code', 'firefox']);
assert.equal(context.itemIndexAt(0, 42, 10, 9), 0);
assert.equal(context.itemIndexAt(21, 42, 10, 9), 0);
assert.equal(context.itemIndexAt(46, 42, 10, 9), 0);
assert.equal(context.itemIndexAt(47, 42, 10, 9), 1);
assert.equal(context.itemIndexAt(52, 42, 10, 9), 1);
assert.equal(context.itemIndexAt(457, 42, 10, 9), 8);
assert.equal(context.itemIndexAt(-100, 42, 10, 9), 0);
assert.equal(context.itemIndexAt(1000, 42, 10, 9), 8);
assert.equal(context.itemIndexAt(0, 42, 10, 0), -1);
assert.equal(context.scaleFor(0, 1, 1, 1.3), 1.15);
assert.equal(context.scaleFor(1, 1, 1, 1.3), 1.3);
assert.equal(context.scaleFor(0, 1, 0.88, 1.28) >= 0.88, true);
assert.equal(context.buildModel(['missing'], entries, [], true)[0].pinned, true);
assert.equal(context.buildModel(['firefox'], entries, windows, false).length, 1);
console.log('Dock matching, ordering, focus and scaling tests passed');
