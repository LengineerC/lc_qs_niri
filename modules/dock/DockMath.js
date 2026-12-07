.pragma library

function normalizedAppId(value) {
    const appId = String(value || "").trim().toLocaleLowerCase();
    if (!appId)
        return "";
    const segments = appId.split(".");
    return segments.length > 1 ? segments[segments.length - 1] : appId;
}

function desktopKeys(entry) {
    const keys = [];
    function append(value) {
        const key = String(value || "").trim().toLocaleLowerCase();
        if (key && keys.indexOf(key) < 0)
            keys.push(key);
    }
    append(entry?.id);
    append(String(entry?.id || "").replace(/\.desktop$/, ""));
    append(entry?.startupClass);
    append(entry?.name);
    return keys;
}

function windowKeys(window) {
    const keys = [];
    function append(value) {
        const key = normalizedAppId(value);
        if (key && keys.indexOf(key) < 0)
            keys.push(key);
    }
    append(window?.appId ?? window?.app_id);
    append(window?.startupClass);
    return keys;
}

function matches(entry, window) {
    const entryKeys = desktopKeys(entry);
    const windowIds = windowKeys(window);
    return entryKeys.some(key => windowIds.indexOf(normalizedAppId(key)) >= 0);
}

function pinnedIdFor(entry) {
    return String(entry?.id || entry?.startupClass || entry?.name || "");
}

function pinnedMatches(entry, id) {
    const query = String(id || "").trim().toLocaleLowerCase();
    if (!entry || !query)
        return false;
    return desktopKeys(entry).some(key => key === query
        || key.replace(/\.desktop$/, "") === query
        || normalizedAppId(key) === normalizedAppId(query));
}

function isPinned(entry, ids) {
    return uniquePinnedIds(ids).some(id => pinnedMatches(entry, id));
}

function removePinned(ids, entry) {
    return uniquePinnedIds(ids).filter(id => !pinnedMatches(entry, id));
}

function uniquePinnedIds(value) {
    const result = [];
    for (const item of Array.isArray(value) ? value : []) {
        const id = String(item || "").trim();
        if (id && result.indexOf(id) < 0)
            result.push(id);
        if (result.length >= 64)
            break;
    }
    return result;
}

function resolvePinned(ids, entries) {
    const result = [];
    const used = new Set();
    for (const id of uniquePinnedIds(ids)) {
        const entry = Array.from(entries || []).find(candidate => {
            if (!candidate || used.has(candidate.id))
                return false;
            return pinnedMatches(candidate, id);
        });
        if (entry) {
            result.push(entry);
            used.add(entry.id);
        } else {
            result.push({id: String(id), name: String(id), missing: true,
                icon: "application-x-executable"});
        }
    }
    return result;
}

function windowGroups(windows, entries) {
    const groups = [];
    for (const window of windows || []) {
        if (!window)
            continue;
        let group = groups.find(candidate => candidate.windows.some(item =>
            matches(windowEntry(candidate.entry, entries, item), window)));
        if (!group) {
            const entry = entries.find(candidate => matches(candidate, window))
                ?? {
                    id: String(window.appId || ""),
                    name: String(window.appId || ""),
                    icon: "application-x-executable",
                    synthetic: true
                };
            group = {entry: entry, windows: []};
            groups.push(group);
        }
        group.windows.push(window);
    }
    return groups;
}

function windowEntry(entry, entries, window) {
    return entry ?? entries.find(candidate => matches(candidate, window))
        ?? {id: String(window?.appId ?? window?.app_id ?? ""), name: String(window?.appId ?? window?.app_id ?? "")};
}

function buildModel(pinnedIds, entries, windows, showRunning = true) {
    const pinnedEntries = resolvePinned(pinnedIds, entries);
    const items = pinnedEntries.map(entry => ({
        entry: entry,
        pinned: true,
        windows: []
    }));
    const visibleWindows = (windows || []).filter(window => showRunning
        || items.some(item => matches(item.entry, window)));
    for (const window of visibleWindows || []) {
        if (!window)
            continue;
        let item = items.find(candidate => {
            return matches(candidate.entry, window);
        });
        if (!item) {
            const entry = entries.find(candidate => matches(candidate, window))
                ?? {id: String(window.appId ?? window.app_id ?? ""),
                    name: String(window.appId ?? window.app_id ?? window.title ?? ""),
                    icon: "application-x-executable", synthetic: true};
            item = {entry: entry, pinned: false, windows: []};
            items.push(item);
        }
        item.windows.push(window);
    }
    return items.filter(item => item.pinned || item.windows.length > 0);
}

function isActive(item, focusedWindowId) {
    return Boolean(item?.windows?.some(window =>
        Number(window.id) === Number(focusedWindowId)));
}

function itemIndexAt(position, iconSize, spacing, count) {
    if (count <= 0)
        return -1;
    const step = iconSize + spacing;
    const index = Math.round((Number(position) - iconSize / 2) / step);
    return Math.max(0, Math.min(count - 1, index));
}

function scaleFor(index, pointerIndex, base, maximum) {
    if (pointerIndex < 0)
        return base;
    if (index === pointerIndex)
        return maximum;
    const influence = base + (maximum - base)
        / (Math.abs(index - pointerIndex) + 1);
    return Math.max(base, influence);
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
