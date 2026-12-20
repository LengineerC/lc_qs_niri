.pragma library

function appKey(value) {
    return String(value ?? "").trim().toLowerCase().replace(/\.desktop$/, "");
}

function desktopKeys(entry) {
    return [entry?.id, entry?.startupClass, entry?.name].map(appKey)
        .filter(key => key !== "");
}

function processNames(output) {
    const names = new Set();
    for (const line of output.split("\n")) {
        const [comm, exe] = line.split("|");
        if (!comm || !exe || exe === "-")
            continue;
        names.add(appKey(comm));
        names.add(appKey(exe.split("/").pop()));
    }
    return names;
}

function matchesBackgroundApp(entry, names) {
    if (desktopKeys(entry).some(key => names.has(key)))
        return true;

    const command = Array.from(entry.command ?? []);
    let executable = appKey(command.shift()?.split("/").pop());
    if (executable === "env") {
        const program = command.find(arg => !arg.startsWith("-") && !arg.includes("="));
        executable = appKey(program?.split("/").pop());
    }
    // Shared launchers say nothing about which application is running.
    return !!executable && !/^(?:sh|bash|zsh|env|flatpak|snap|gtk-launch|java|python[\d.]*|electron\d*|node|wine(64)?|waydroid)$/.test(executable)
        && names.has(executable);
}

function exactDesktop(entries, query) {
    return entries.find(entry => appKey(entry.id) === query)
        ?? entries.find(entry => appKey(entry.startupClass) === query)
        ?? entries.find(entry => appKey(entry.name) === query);
}

function findDesktop(entries, id) {
    const query = appKey(id);
    if (!query)
        return null;

    const exact = exactDesktop(entries, query);
    if (exact)
        return exact;

    // A short app ID can stand in for a qualified ID only when the
    // association is unique. Different qualified IDs stay separate.
    const candidates = entries.filter(entry => desktopKeys(entry).some(key => {
        return query.includes(".") ? !key.includes(".") && query.endsWith("." + key)
            : key.endsWith("." + query);
    }));
    return candidates.length === 1 ? candidates[0] : null;
}

function isPinned(entry, ids, entries = [entry]) {
    return !!entry && uniquePinnedIds(ids).some(id => {
        const resolved = findDesktop(entries, id);
        return appKey(resolved?.id ?? id) === appKey(entry.id);
    });
}

function removePinned(ids, entry, entries = [entry]) {
    return uniquePinnedIds(ids).filter(id => !isPinned(entry, [id], entries));
}

function uniquePinnedIds(value) {
    const result = [];
    const seen = new Set();
    for (const item of Array.isArray(value) ? value : []) {
        const id = String(item ?? "").trim().slice(0, 512);
        const key = appKey(id);
        if (key && !seen.has(key)) {
            seen.add(key);
            result.push(id);
        }
        if (result.length === 64)
            break;
    }
    return result;
}

function resolvePinned(ids, entries) {
    const result = [];
    const used = new Set();
    for (const id of uniquePinnedIds(ids)) {
        const entry = findDesktop(entries, id) ?? {
            id, name: id, missing: true, icon: "application-x-executable"
        };
        const key = appKey(entry.id);
        if (!used.has(key)) {
            result.push(entry);
            used.add(key);
        }
    }
    return result;
}

function buildModel(pinnedIds, entries, windows, showRunning = true) {
    const items = new Map();
    for (const entry of resolvePinned(pinnedIds, entries)) {
        const key = "app:" + appKey(entry.id);
        items.set(key, {key, entry, pinned: true, windows: []});
    }

    for (const window of windows ?? []) {
        if (!window)
            continue;
        const appId = String(window.appId ?? window.app_id ?? "");
        const entry = findDesktop(entries, appId);
        const id = appKey(entry?.id ?? appId);
        const key = id ? "app:" + id : "window:" + window.id;
        let item = items.get(key);
        if (!item && showRunning) {
            item = {
                key,
                entry: entry ?? {
                    id: appId, name: appId || window.title,
                    icon: "application-x-executable", synthetic: true
                },
                pinned: false,
                windows: []
            };
            items.set(key, item);
        }
        if (item)
            item.windows.push(window);
    }
    return [...items.values()];
}

function isActive(item, focusedWindowId) {
    return Boolean(item?.windows?.some(window =>
        Number(window.id) === Number(focusedWindowId)));
}

function lensLayout(count, size, gap, viewport, pointer, magnification, scroll = 0,
                    pinnedCount = 0, separatorGap = 0) {
    const step = size + gap;
    const split = pinnedCount > 0 && pinnedCount < count ? pinnedCount : count;
    const separatorSpace = split < count ? separatorGap : 0;
    const rest = count * step - gap + separatorSpace;
    const origin = Math.max(0, (viewport - rest) / 2);
    // Map the two centers around the separator to one ordinary icon step.
    // Both zoom and anchoring must use this continuous coordinate, otherwise
    // the weights change while the anchor stalls inside the wider gap.
    let position = pointer - origin + gap / 2;
    if (separatorSpace > 0) {
        const leftCenter = (split - 0.5) * step;
        const progress = Math.max(0, Math.min(1,
            (position - leftCenter) / (step + separatorSpace)));
        position -= progress * separatorSpace;
    }
    const slotPosition = position / step;
    const weights = [];
    let weightedSize = 0;
    for (let index = 0; index < count; index++) {
        const distance = Math.abs(index + 0.5 - slotPosition) / 2.5;
        const weight = Math.max(0, 1 - distance * distance) ** 2;
        weights.push(weight);
        weightedSize += weight * size;
    }

    const overflow = rest > viewport;
    const zoom = overflow || weightedSize === 0 ? magnification - 1
        : Math.min(magnification - 1, (viewport - rest) / weightedSize);
    const length = rest + zoom * weightedSize;
    let offset = 0;
    const slots = weights.map((weight, index) => {
        const scale = 1 + zoom * weight;
        const fraction = Math.max(0, Math.min(1, slotPosition - index));
        offset += fraction * size * (scale - 1);
        return {scale, size: size * scale};
    });

    // Keep the point beneath the pointer in place as the surrounding cells grow.
    // Clamp the row to the viewport edges when every icon fits on screen.
    const start = Math.max(overflow ? -scroll : 0,
        Math.min(origin - offset, Math.max(0, viewport - length)));
    let cursor = start;
    let largest = size;
    let separator = -1;
    let separatorScale = 1;
    for (const [index, slot] of slots.entries()) {
        if (index === split) {
            separator = cursor + (separatorSpace - gap) / 2;
            separatorScale = (slots[index - 1].scale + slot.scale) / 2;
            cursor += separatorSpace;
        }
        slot.start = cursor;
        cursor += slot.size + gap;
        largest = Math.max(largest, slot.size);
    }
    const end = cursor - gap;
    return {slots, start, end, largest, separator, separatorScale,
        contentLength: Math.max(viewport, rest, end)};
}

function slotIndexAt(slots, position, count) {
    let best = -1;
    let distance = Infinity;
    for (let index = 0; index < Math.min(slots.length, count); index++) {
        const slot = slots[index];
        const candidate = Math.abs(position - slot.start - slot.size / 2);
        if (candidate < distance) {
            distance = candidate;
            best = index;
        }
    }
    return best;
}

function shiftedSlot(index, source, target) {
    if (source < 0 || target < 0)
        return index;
    if (index === source)
        return target;
    if (source < index && index <= target)
        return index - 1;
    if (target <= index && index < source)
        return index + 1;
    return index;
}

function reorder(ids, source, target) {
    const result = uniquePinnedIds(ids);
    if (source < 0 || source >= result.length || target < 0
            || target >= result.length || source === target)
        return result;
    result.splice(target, 0, result.splice(source, 1)[0]);
    return result;
}

function closeTarget(item, focusedWindowId) {
    if (!item?.windows?.length)
        return 0;
    return item.windows.find(window => Number(window.id)
        === Number(focusedWindowId))?.id ?? item.windows[0].id;
}
