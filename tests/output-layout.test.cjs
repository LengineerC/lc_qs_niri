const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const source = fs.readFileSync(path.join(__dirname, "../services/OutputLayout.js"), "utf8");
const context = vm.createContext({});
vm.runInContext(source.replace(/^\.pragma library\n/, ""), context);

function screen(name, x, y, logicalWidth, logicalHeight, automaticPosition = false) {
    return { name, x, y, logicalWidth, logicalHeight, automaticPosition, enabled: true };
}

function moves(before, after, resized) {
    return Array.from(context.positionsAfterResize(before, after, resized),
        ({ name, x, y }) => [name, x, y]);
}

const hdmi = screen("HDMI-A-1", 0, 0, 1920, 1080);
const smaller = screen("HDMI-A-1", 0, 0, 1280, 720);
const laptop = screen("eDP-1", 1920, 0, 1920, 1080);
const third = screen("DP-1", 3840, 0, 1920, 1080);
assert.deepEqual(moves([hdmi, laptop, third], [smaller, laptop, third], hdmi),
    [["eDP-1", 1280, 0], ["DP-1", 3200, 0]]);

const leftLaptop = screen("eDP-1", -1920, 0, 1920, 1080);
assert.deepEqual(moves([hdmi, leftLaptop], [smaller, leftLaptop], hdmi), []);

const below = screen("eDP-1", 640, 1080, 1920, 1080);
const rotated = screen("HDMI-A-1", 0, 0, 576, 1024);
assert.deepEqual(moves([hdmi, below], [rotated, below], hdmi),
    [["eDP-1", 0, 1024]]);

const smallerLaptop = screen("eDP-1", 1280, 0, 1920, 1080);
assert.deepEqual(moves([smaller, smallerLaptop], [hdmi, laptop], hdmi),
    [["eDP-1", 1920, 0]]);

const automatic = { ...smallerLaptop, automaticPosition: true };
assert.deepEqual(moves([hdmi, { ...laptop, automaticPosition: true }],
    [smaller, automatic], hdmi), []);

const detached = { ...laptop, x: 2000 };
assert.deepEqual(moves([hdmi, detached], [smaller, detached], hdmi), []);
assert.deepEqual(moves([hdmi, laptop], [hdmi, laptop], hdmi), []);
