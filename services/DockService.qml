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
        return DockMath.buildModel(ShellSettings.dockPinnedApps,
            applications, Object.values(NiriService.windowStates), ShellSettings.dockShowRunning);
    }
    readonly property int itemCount: items.length
    readonly property var itemKeys: items.map(item => item.key)
    readonly property var pinnedItems: items.filter(item => item.pinned)
    readonly property int pinnedItemCount: pinnedItems.length
    property var pendingLaunches: ({})
    property string spotlightDragId: ""

    onItemsChanged: finishLaunches()
    onFocusedWindowIdChanged: finishLaunches()

    function itemForKey(key) {
        return items.find(item => item.key === key) ?? null;
    }

    function findApplication(appId) {
        const query = String(appId ?? "").trim();
        if (!query)
            return null;
        return DockMath.findDesktop(applications, query);
    }

    function togglePinned(item) {
        if (item)
            setPinned(item.entry, !item.pinned);
    }

    function setPinned(entry, pinned) {
        if (!pinned) {
            ShellSettings.dockPinnedApps = DockMath.removePinned(
                ShellSettings.dockPinnedApps, entry, applications);
            return;
        }
        if (entry?.id && !entry.synthetic && !entry.missing
                && !DockMath.isPinned(entry, ShellSettings.dockPinnedApps,
                    applications)) {
            ShellSettings.dockPinnedApps = DockMath.uniquePinnedIds(
                ShellSettings.dockPinnedApps.concat([entry.id]));
        }
    }

    function reorder(source, target) {
        if (source === target || !pinnedItems[source] || !pinnedItems[target])
            return;
        ShellSettings.dockPinnedApps = DockMath.reorder(
            pinnedItems.map(item => item.entry.id), source, target);
    }

    function launch(item) {
        if (!item)
            return;
        const minimized = item.windows.filter(window => window.is_minimized === true);
        if (minimized.length > 0) {
            for (const window of minimized)
                NiriService.unminimizeWindow(window.id);
            return;
        }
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
        openNew(item);
    }

    function openNew(item) {
        if (!item?.entry?.execute)
            return;

        const now = Date.now();
        const previousLaunch = pendingLaunches[item.key];
        const launch = {
            existingWindows: item.windows.map(window => Number(window.id)),
            previousFocus: Number(focusedWindowId),
            bounceAt: previousLaunch?.bounceAt ?? now + 500,
            showBounce: previousLaunch?.showBounce ?? false,
            deadline: now + 10000
        };
        item.entry.execute();
        pendingLaunches = Object.assign({}, pendingLaunches, { [item.key]: launch });
    }

    function finishLaunches() {
        const launches = Object.entries(pendingLaunches ?? {});
        if (launches.length === 0)
            return;

        const now = Date.now();
        const focused = Number(focusedWindowId);
        const next = Object.assign({}, pendingLaunches);
        let changed = false;

        for (const [key, launch] of launches) {
            const item = itemForKey(key);
            // Some single-instance apps open by focusing an existing window.
            const arrived = item?.windows.some(window => {
                const id = Number(window.id);
                return !launch.existingWindows.includes(id)
                    || (id === focused && id !== launch.previousFocus);
            });
            if (!item || arrived || now >= launch.deadline) {
                delete next[key];
                changed = true;
            } else if (!launch.showBounce && now >= launch.bounceAt) {
                next[key] = Object.assign({}, launch, { showBounce: true });
                changed = true;
            }
        }
        if (changed)
            pendingLaunches = next;
    }

    function activateWindow(windowId) {
        if (NiriService.windowStates[String(windowId)]?.is_minimized === true)
            NiriService.unminimizeWindow(windowId);
        else
            NiriService.focusWindow(windowId);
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
            autoHide: ShellSettings.dockAutoHide,
            animationDuration: ShellSettings.dockAnimationDuration,
            position: ShellSettings.dockPosition,
            itemCount: itemCount,
            pinned: ShellSettings.dockPinnedApps,
            running: items.filter(item => item.windows.length > 0).length
        });
    }

    Timer {
        interval: 50
        repeat: true
        running: Object.keys(root.pendingLaunches).length > 0
        onTriggered: root.finishLaunches()
    }

    IpcHandler {
        target: "dock"

        function status(): string {
            return root.status();
        }

        function setEnabled(enabled: bool): void {
            ShellSettings.dockEnabled = enabled;
        }

        function setAutoHide(enabled: bool): void {
            ShellSettings.dockAutoHide = enabled;
        }

        function setPosition(position: string): void {
            if (["top", "bottom", "left", "right"].indexOf(position) >= 0)
                ShellSettings.dockPosition = position;
        }

        function pin(appId: string): void {
            const entry = root.findApplication(appId);
            if (entry)
                root.setPinned(entry, true);
        }

        function unpin(appId: string): void {
            const entry = root.findApplication(appId);
            if (entry) {
                root.setPinned(entry, false);
                return;
            }
            const query = DockMath.appKey(appId);
            ShellSettings.dockPinnedApps =
                ShellSettings.dockPinnedApps.filter(id =>
                    DockMath.appKey(id) !== query);
        }

        function launch(appId: string): void {
            const entry = root.findApplication(appId);
            const item = root.itemForKey("app:" + DockMath.appKey(entry?.id ?? appId));
            if (item) {
                root.launch(item);
                return;
            }
            entry?.execute();
        }
    }
}
