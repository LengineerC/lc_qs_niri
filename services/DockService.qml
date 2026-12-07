pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import "../modules/dock/DockMath.js" as DockMath

// Dock state stays declarative; DockMath owns matching and ordering rules.
Singleton {
    id: root

    readonly property var applications: Array.from(
        DesktopEntries.applications.values).filter(entry =>
            entry && !entry.noDisplay && entry.name)
    readonly property var focusedWindowId: NiriService.focusedWindow?.id ?? -1
    readonly property var items: {
        // Read the revision so item bindings update for incremental Niri events.
        const revision = NiriService.stateRevision;
        const windows = Object.keys(NiriService.windowStates || {}).map(key =>
            NiriService.windowStates[key]);
        return DockMath.buildModel(ShellSettings.dockPinnedApps,
            applications, windows, ShellSettings.dockShowRunning);
    }
    readonly property int itemCount: items.length
    readonly property int pinnedItemCount: items.filter(item =>
        item.pinned).length
    readonly property bool hasRunningItems: items.some(item =>
        item.windows.length > 0)

    function itemKey(item) {
        return String(item?.entry?.id ?? item?.entry?.name ?? "");
    }

    function isPinned(item) {
        return DockMath.isPinned(item?.entry, ShellSettings.dockPinnedApps);
    }

    function findApplication(appId) {
        const query = String(appId ?? "").trim();
        if (!query)
            return null;
        return applications.find(entry =>
            DockMath.pinnedMatches(entry, query))
            ?? DesktopEntries.byId(query)
            ?? DesktopEntries.heuristicLookup(query)
            ?? null;
    }

    function togglePinned(item) {
        if (!item || item.entry?.missing)
            return;
        setPinned(item, !isPinned(item));
    }

    function setPinned(item, pinned) {
        if (!item)
            return;
        const key = itemKey(item);
        if (!pinned) {
            ShellSettings.dockPinnedApps = DockMath.removePinned(
                ShellSettings.dockPinnedApps, item.entry);
            return;
        }
        if (!isPinned(item))
            ShellSettings.dockPinnedApps =
                ShellSettings.dockPinnedApps.concat([key]);
    }

    function reorder(source, target) {
        ShellSettings.moveDockPinned(source, target);
    }

    function launch(item) {
        if (!item)
            return;
        if (item.windows.length > 0) {
            const focused = item.windows.find(window =>
                Number(window.id) === Number(focusedWindowId));
            const target = focused
                ? item.windows[(item.windows.indexOf(focused) + 1)
                    % item.windows.length]
                : item.windows[0];
            NiriService.focusWindow(Number(target.id));
            return;
        }
        const entry = findApplication(item.entry.id)
            ?? findApplication(item.entry.name);
        entry?.execute();
    }

    function close(item) {
        const target = DockMath.closeTarget(item, focusedWindowId);
        if (target)
            NiriService.closeWindow(Number(target));
    }

    function closeAll(item) {
        for (const window of item?.windows ?? [])
            NiriService.closeWindow(Number(window.id));
    }

    function status(): string {
        return JSON.stringify({
            enabled: ShellSettings.dockEnabled,
            position: ShellSettings.dockPosition,
            itemCount: itemCount,
            pinned: ShellSettings.dockPinnedApps,
            running: items.filter(item => item.windows.length > 0).length
        });
    }

    IpcHandler {
        target: "dock"

        function status(): string {
            return root.status();
        }

        function setEnabled(enabled: bool): void {
            ShellSettings.dockEnabled = enabled;
        }

        function setPosition(position: string): void {
            if (["top", "bottom", "left", "right"].indexOf(position) >= 0)
                ShellSettings.dockPosition = position;
        }

        function pin(appId: string): void {
            const entry = root.findApplication(appId);
            if (entry)
                root.setPinned({entry: entry, windows: []}, true);
        }

        function unpin(appId: string): void {
            const entry = root.findApplication(appId);
            if (entry) {
                root.setPinned({entry: entry, windows: []}, false);
                return;
            }
            const query = String(appId ?? "").trim().toLocaleLowerCase();
            ShellSettings.dockPinnedApps =
                ShellSettings.dockPinnedApps.filter(id =>
                    String(id).trim().toLocaleLowerCase() !== query);
        }

        function launch(appId: string): void {
            const item = root.items.find(candidate =>
                DockMath.pinnedMatches(candidate.entry, appId));
            if (item) {
                root.launch(item);
                return;
            }
            root.findApplication(appId)?.execute();
        }
    }
}
