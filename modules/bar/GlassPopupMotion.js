.pragma library

// GlassPopup's grow motion from Liquid Glass UI (MIT, see shaders/liquid_glass.LICENSE).
const opening = { omega: 2 * Math.PI / 0.94, zeta: 0.82 }
const closing = { omega: 2 * Math.PI / 0.56, zeta: 0.90 }

function stepSpring(state, target, spring, dt) {
    const { omega, zeta } = spring;
    const d = state.x - target;
    const wd = omega * Math.sqrt(1 - zeta * zeta);
    const b = (state.v + zeta * omega * d) / wd;
    const e = Math.exp(-zeta * omega * dt);
    const cos = Math.cos(wd * dt);
    const sin = Math.sin(wd * dt);
    const x = (d * cos + b * sin) * e;
    state.x = target + x;
    state.v = e * wd * (b * cos - d * sin) - zeta * omega * x;
    if (Math.abs(x) < 5e-4 && Math.abs(state.v) < 0.005)
        return false;
    return target !== 0 || state.x > 0.012 || Math.abs(state.v) > 0.15;
}

function advance(progress, velocity, target, dt) {
    const state = { x: progress, v: velocity };
    if (!stepSpring(state, target, target ? opening : closing, dt)) {
        state.x = target;
        state.v = 0;
    }
    return state;
}

function smooth(from, to, value) {
    const t = Math.max(0, Math.min(1, (value - from) / (to - from)));
    return t * t * (3 - 2 * t);
}

function lerp(a, b, t) {
    return a + (b - a) * t;
}

function shape(start, end, radius, progress, vertical) {
    const p = Math.max(0, progress);
    const lead = p >= 1 ? p : 1 - Math.pow(1 - p, 1.6);
    const follow = p >= 1 ? p : Math.pow(p, 1.4);
    const alongX = vertical ? lead : follow;
    const alongY = vertical ? follow : lead;
    const width = Math.max(1, lerp(start.width, end.width, alongX));
    const height = Math.max(1, lerp(start.height, end.height, alongY));
    const half = Math.min(width, height) / 2;
    const own = lerp(Math.min(start.width, start.height) / 2,
        Math.min(radius, half), Math.min(p, 1));
    const round = Math.max(own, 0.68 * half);
    return {
        x: lerp(start.x, end.x, alongX),
        y: lerp(start.y, end.y, alongY),
        width: width,
        height: height,
        radius: Math.min(half, lerp(own, round, 1 - smooth(0.35, 0.8, p)))
    };
}
