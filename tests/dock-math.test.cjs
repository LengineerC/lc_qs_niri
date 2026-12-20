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
assert.equal(context.findDesktop(entries, 'files'), entries[1]);
assert.equal(context.findDesktop(entries, 'org.gnome.Nautilus'), entries[1]);
assert.equal(context.findDesktop(entries, 'org.gnome.Nautilus.desktop'), entries[1]);
assert.equal(context.findDesktop([entries[0]], 'files'), null);

const running = context.processNames([
    'FlClash|/usr/lib/flclash/FlClash',
    'electron39|/usr/bin/electron39',
    'cc-switch|/usr/bin/cc-switch',
    'long-executable|/opt/apps/long-executable-name',
    'flatpak|/usr/bin/flatpak'
].join('\n'));
assert.equal(context.matchesBackgroundApp({id: 'flclash.desktop'}, running), true);
assert.equal(context.matchesBackgroundApp({startupClass: 'CC-Switch'}, running), true);
assert.equal(context.matchesBackgroundApp({command: ['/usr/bin/env', 'LANG=C', '/opt/apps/long-executable-name']}, running), true);
assert.equal(context.matchesBackgroundApp({name: 'LocalSend'}, new Set(['localsend'])), true);
assert.equal(context.matchesBackgroundApp({id: 'switch'}, running), false);
assert.equal(context.matchesBackgroundApp({id: 'test', command: ['electron39', '/opt/test']}, running), false);
assert.equal(context.matchesBackgroundApp({id: 'org.app.Example', command: ['flatpak', 'run', 'org.app.Example']}, running), false);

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
const dragSlots = [0, 1, 2, 3, 4];
assert.deepEqual(dragSlots.map(index => context.shiftedSlot(index, 1, 3)), [0, 3, 1, 2, 4]);
assert.deepEqual(dragSlots.map(index => context.shiftedSlot(index, 3, 1)), [0, 2, 3, 1, 4]);
assert.deepEqual(dragSlots.map(index => context.shiftedSlot(index, 2, 2)), dragSlots);
assert.deepEqual(dragSlots.map(index => context.shiftedSlot(index, -1, -1)), dragSlots);
const rest = context.lensLayout(9, 51, 2, 900, 450, 1);
const magnified = context.lensLayout(9, 51, 2, 900, 450, 1.8);
assert.equal(magnified.slots[4].scale, 1.8);
assert.equal(magnified.slots[3].scale, magnified.slots[5].scale);
assert.ok(magnified.slots[3].scale > magnified.slots[2].scale);
assert.ok(magnified.slots[2].scale > magnified.slots[1].scale);
assert.equal(magnified.slots[1].scale, 1);
assert.equal(magnified.slots[4].start + magnified.slots[4].size / 2, 450);
assert.ok(magnified.end - magnified.start > rest.end - rest.start);
const split = context.lensLayout(9, 51, 2, 900, 450, 1.8, 0, 4, 12);
assert.equal(split.slots.length, 9);
const before = split.slots[3].start + split.slots[3].size;
const after = split.slots[4].start;
assert.ok(Math.abs(after - before - 14) < 1e-8);
assert.ok(Math.abs(split.separator - (before + after) / 2) < 1e-8);
assert.equal(split.separatorScale, (split.slots[3].scale + split.slots[4].scale) / 2);
assert.ok(split.separatorScale > 1);
assert.equal(context.lensLayout(9, 51, 2, 900, 450, 1, 0, 4, 12).separatorScale, 1);
assert.equal(context.lensLayout(9, 51, 2, 900, 240, 1.8, 0, 4, 12).separatorScale, 1);
assert.equal(context.lensLayout(9, 51, 2, 900, 450, 1, 0, 9, 12).separator, -1);
assert.equal(context.lensLayout(9, 51, 2, 900, 450, 1, 0, 0, 12).separator, -1);

// Crossing the divider must produce the same lens motion as crossing a normal
// pair of icons. The extra gap contributes to placement, never to the zoom.
for (const pinned of [1, 6, 10, 11]) {
    const count = 12, size = 54, gap = 1, extra = 12, viewport = 1600;
    const step = size + gap;
    const base = context.lensLayout(count, size, gap, viewport, 0, 1, 0, pinned, extra);
    const leftCenter = base.slots[pinned - 1].start + size / 2;
    for (let i = 0; i <= 100; i++) {
        const t = i / 100;
        const actual = context.lensLayout(count, size, gap, viewport,
            leftCenter + t * (step + extra), 1.3, 0, pinned, extra);
        const ordinary = context.lensLayout(count, size, gap, viewport - extra,
            leftCenter + t * step, 1.3);
        assert.ok(Math.abs(actual.start - ordinary.start) < 1e-8);
        assert.ok(Math.abs(actual.end - ordinary.end - extra) < 1e-8);
        const left = actual.slots[pinned - 1], right = actual.slots[pinned];
        assert.ok(Math.abs(right.start - left.start - left.size - gap - extra) < 1e-8);
    }
}
for (const viewport of [300, 475, 500, 900]) {
    for (const pointer of [2, 80, 150, 450, 700]) {
        const layout = context.lensLayout(9, 51, 2, viewport, pointer, 1.8);
        assert.ok(layout.end <= layout.contentLength);
        for (const [i, slot] of layout.slots.entries()) {
            assert.equal(context.slotIndexAt(layout.slots, slot.start + slot.size / 2, 9), i);
            if (i > 0) {
                const previous = layout.slots[i - 1];
                assert.ok(slot.start >= previous.start + previous.size + 2 - 1e-8);
            }
        }
        if (viewport >= 9 * 51 + 8 * 2) {
            assert.ok(layout.start >= 0);
            assert.ok(layout.end <= viewport + 1e-8);
        }
    }
}
assert.equal(context.buildModel(['missing'], entries, [], true)[0].pinned, true);
assert.equal(context.buildModel(['firefox'], entries, windows, false).length, 1);
assert.equal(context.buildModel(['firefox', 'firefox.desktop', 'Firefox'],
    entries, [{id: 5, app_id: 'firefox.desktop'}]).length, 1);

const first = {id: 'org.example.Editor.desktop', name: 'First Editor'};
const second = {id: 'net.example.Editor.desktop', name: 'Second Editor'};
const editors = [first, second];
const editorWindows = [
    {id: 6, app_id: second.id},
    {id: 7, app_id: 'org.example.Editor'},
    {id: 8, app_id: 'Editor'},
    {id: 9, app_id: null, title: 'One'},
    {id: 10, app_id: null, title: 'Two'}
];
const editorModel = context.buildModel([first.id], editors, editorWindows);
assert.deepEqual(Array.from(editorModel, item => item.windows[0].id), [7, 6, 8, 9, 10]);
assert.equal(new Set(Array.from(editorModel, item => item.key)).size, 5);
assert.equal(context.findDesktop(editors, 'Editor'), null);
assert.equal(context.findDesktop([first], 'Editor'), first);
assert.deepEqual(Array.from(context.removePinned([first.id, second.id], first, editors)), [second.id]);
console.log('Dock matching, ordering, focus and scaling tests passed');
