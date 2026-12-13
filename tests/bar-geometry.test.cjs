// Run with: node tests/bar-geometry.test.cjs
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, '../modules/bar/BarGeometry.js'), 'utf8')
    .replace(/^\.pragma library\s*/, ''), context);
let cases = 0;
for (const edge of ['top', 'bottom', 'left', 'right']) {
    for (const [sw, sh] of [[1920, 1080], [800, 600], [400, 300]]) {
        for (const [cx, cy] of [[0, 0], [sw / 2, sh / 2], [sw, sh]]) {
            for (const progress of [0, 0.5, 1]) {
                const r = context.popupRect(edge, sw, sh, 40, 850, 650, cx, cy, progress);
                assert.ok(r.x >= 0 && r.y >= 0);
                assert.ok(r.x + r.width <= sw && r.y + r.height <= sh);
                if (edge === 'top') assert.equal(r.y, 40);
                if (edge === 'bottom') assert.equal(r.y + r.height, sh - 40);
                if (edge === 'left') assert.equal(r.x, 40);
                if (edge === 'right') assert.equal(r.x + r.width, sw - 40);
                if (edge === 'left' || edge === 'right')
                    assert.equal(r.width, r.fullWidth * progress);
                else
                    assert.equal(r.height, r.fullHeight * progress);
                const bridge = context.blobPopupRect(edge, r.x, r.y, r.width, r.height, 8);
                // The outer panel edge stays fixed; only the edge adjoining
                // the bar overlaps it, including during reveal/close.
                if (edge === 'top') {
                    assert.equal(bridge.y, 32);
                    assert.equal(bridge.y + bridge.height, r.y + r.height);
                } else if (edge === 'bottom') {
                    assert.equal(bridge.y, r.y);
                    assert.equal(bridge.y + bridge.height, sh - 32);
                } else if (edge === 'left') {
                    assert.equal(bridge.x, 32);
                    assert.equal(bridge.x + bridge.width, r.x + r.width);
                } else {
                    assert.equal(bridge.x, r.x);
                    assert.equal(bridge.x + bridge.width, sw - 32);
                }
                cases++;
            }
        }
    }
}

// The available span uses logical width for top/bottom and logical height for
// left/right. Large tray/workspace groups must stay inside their own sections.
for (const edge of ['top', 'bottom', 'left', 'right']) {
    for (const [width, height] of [[2048, 1152], [1280, 720], [640, 360]]) {
        for (const scale of [1, 1.25, 1.5]) {
            const px = value => Math.round(value * scale);
            const length = context.isVertical(edge) ? height : width;
            const margin = px(20);
            const gap = px(4);
            const launcher = px(30);
            const power = px(30);
            for (const controls of [px(260), px(800), px(1200)]) {
                const endExtent = context.endSectionLength(length - 2 * margin,
                    controls + power, power, launcher, px(160), gap);
                const start = margin + launcher + gap;
                const end = length - margin - endExtent - gap;
                assert.ok(endExtent >= power);
                for (const preferred of [px(240), px(520), px(1200)]) {
                    for (const anchor of [preferred / 2, px(120)]) {
                        const middle = context.fitMiddleSection(length, start, end, preferred, anchor);
                        assert.ok(middle.position >= start);
                        assert.ok(middle.position + middle.extent <= end);
                        assert.equal(middle.extent, Math.min(end - start, preferred));
                        const centered = Math.round(length / 2 - anchor);
                        if (centered >= start && centered + preferred <= end)
                            assert.equal(middle.position, centered);
                    }
                }
            }
        }
    }
}

// Exercise the real settings save/load functions without file IO.
const settings = fs.readFileSync(path.join(__dirname, '../common/ShellSettings.qml'), 'utf8');
const savedFields = [...settings.slice(settings.indexOf('    function save()'),
    settings.indexOf('    function applySavedSettings(')).matchAll(/^            \w+: (\w+),?$/gm)]
    .map(match => match[1]).filter(value => value !== '29');
const spotlightSearch = fs.readFileSync(path.join(__dirname, '../common/SpotlightSearch.js'), 'utf8');
const themeColors = fs.readFileSync(path.join(__dirname, '../common/ThemeColors.js'), 'utf8');
const state = {console: {warn(message, error) { throw error; }}, Font: {Normal: 400}, storageReady: true, applyingState: false,
    Qt: {callLater() {}}, saveTimer: {restart() {}}, root: {save() {}},
    ThemeColors: vm.runInNewContext(themeColors.replace(/^\.pragma library\s*/, '') + '\n({ hex, sanitizedOverrides })'),
    SpotlightSearch: vm.runInNewContext(spotlightSearch.replace(/^\.pragma library\s*/, '') + '\n({ engineFor })')};
for (const field of savedFields) state[field] = undefined;
state.settingsStorage = {setText(text) { state.saved = JSON.parse(text); }};
const settingsContext = vm.createContext(state);
vm.runInContext(settings.slice(settings.indexOf('    function stripFileProtocol('),
    settings.indexOf('    function load()')), settingsContext);
for (const edge of ['top', 'bottom', 'left', 'right']) {
    settingsContext.resetDefaults();
    settingsContext.barPosition = edge;
    settingsContext.save();
    assert.equal(settingsContext.saved.barPosition, edge);
    settingsContext.barPosition = 'top';
    settingsContext.applySavedSettings(JSON.stringify(settingsContext.saved));
    assert.equal(settingsContext.barPosition, edge);
}
settingsContext.resetDefaults();
assert.equal(settingsContext.dockAutoHide, false);
settingsContext.dockAutoHide = true;
settingsContext.save();
assert.equal(settingsContext.saved.dockAutoHide, true);
const autoHideSettings = JSON.stringify(settingsContext.saved);
settingsContext.resetDefaults();
settingsContext.applySavedSettings(autoHideSettings);
assert.equal(settingsContext.dockAutoHide, true);
settingsContext.applySavedSettings('{}');
assert.equal(settingsContext.barPosition, 'top');
assert.equal(settingsContext.dockAutoHide, false);
settingsContext.applySavedSettings('{"barPosition":"invalid"}');
assert.equal(settingsContext.barPosition, 'top');

settingsContext.resetDefaults();
assert.equal(settingsContext.dockAnimationDuration, 200);
settingsContext.animationDuration = 900;
settingsContext.dockAnimationDuration = 340;
settingsContext.save();
const durationSettings = JSON.stringify(settingsContext.saved);
settingsContext.resetDefaults();
settingsContext.applySavedSettings(durationSettings);
assert.equal(settingsContext.animationDuration, 900);
assert.equal(settingsContext.dockAnimationDuration, 340);
settingsContext.applySavedSettings('{"animationDuration": 1100}');
assert.equal(settingsContext.dockAnimationDuration, 200);
settingsContext.applySavedSettings('{"dockAnimationDuration": 900}');
assert.equal(settingsContext.dockAnimationDuration, 600);
settingsContext.applySavedSettings('{"dockAnimationDuration": 10}');
assert.equal(settingsContext.dockAnimationDuration, 40);

settingsContext.resetDefaults();
assert.equal(settingsContext.overviewBlurEnabled, true);
settingsContext.overviewBlurEnabled = false;
settingsContext.save();
const overviewSettings = JSON.stringify(settingsContext.saved);
settingsContext.resetDefaults();
settingsContext.applySavedSettings(overviewSettings);
assert.equal(settingsContext.overviewBlurEnabled, false);
settingsContext.applySavedSettings('{}');
assert.equal(settingsContext.overviewBlurEnabled, true);

settingsContext.resetDefaults();
assert.equal(settingsContext.spotlightSearchEngine, 'google');
for (const engine of ['google', 'bing', 'baidu']) {
    settingsContext.spotlightSearchEngine = engine;
    settingsContext.save();
    assert.equal(settingsContext.saved.spotlightSearchEngine, engine);
    const engineSettings = JSON.stringify(settingsContext.saved);
    settingsContext.resetDefaults();
    settingsContext.applySavedSettings(engineSettings);
    assert.equal(settingsContext.spotlightSearchEngine, engine);
}
settingsContext.applySavedSettings('{"spotlightSearchEngine":"invalid"}');
assert.equal(settingsContext.spotlightSearchEngine, 'google');

settingsContext.applySavedSettings(JSON.stringify({
    wallpaperAutoTheme: false, customThemeColor: 'AB0123',
    themeColorOverrides: {
        light: {primary: '#667788', secondary: 'invalid', background: '#000000'},
        dark: {primary: '#ccbbaa'}
    }
}));
settingsContext.save();
assert.equal(settingsContext.saved.customThemeColor, '#ab0123');
assert.equal(settingsContext.saved.wallpaperAutoTheme, false);
assert.deepEqual(settingsContext.saved.themeColorOverrides, {
    light: {primary: '#667788'}, dark: {primary: '#ccbbaa'}
});
settingsContext.resetDefaults();
settingsContext.save();
assert.equal(settingsContext.saved.customThemeColor, '');
assert.deepEqual(settingsContext.saved.themeColorOverrides, {light: {}, dark: {}});

assert.match(settings, /onBarPositionChanged: scheduleSave\(\)/);
console.log(`${cases} popup geometry cases and shell settings persistence tests passed`);
