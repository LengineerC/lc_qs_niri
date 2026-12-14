pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Qt can keep a negative theme lookup for the lifetime of the shell.
    // Only probe missing names, batching requests from the same UI update.
    property var files: new Map()
    readonly property var pending: new Set()
    readonly property var attempted: new Map()

    function source(icon, fallback = "application-x-executable") {
        const value = String(icon ?? "").trim();
        const name = value.replace(/^image:\/\/icon\/([^?]+)$/, "$1");
        if (name.startsWith("/"))
            return "file://" + name.split("/").map(encodeURIComponent).join("/");
        if (name.startsWith("file:") || name.startsWith("image:"))
            return name;
        if (name) {
            const themed = Quickshell.iconPath(name, true);
            if (themed)
                return themed;
            if (files.has(name))
                return files.get(name);
            // A later opening can recover even if installation took longer
            // than the single delayed retry.
            if (name.length <= 255 && !name.includes("/") && !name.includes("\0")
                    && Date.now() - (attempted.get(name) ?? 0) > 30000) {
                attempted.set(name, Date.now());
                pending.add(name);
                batch.start();
                retry.restart();
            }
        }
        return fallback ? Quickshell.iconPath(fallback) : "";
    }

    function retryMissing() {
        for (const name of attempted.keys())
            pending.add(name);
        if (pending.size)
            batch.start();
    }

    Connections {
        target: DesktopEntries
        function onApplicationsChanged() { root.retryMissing(); }
    }

    // Package managers may write the desktop file before the icon.
    Timer {
        id: retry
        interval: 2500
        onTriggered: root.retryMissing()
    }

    Timer {
        id: batch
        interval: 40
        onTriggered: {
            if (lookup.running || !root.pending.size)
                return;
            const names = Array.from(root.pending).slice(0, 100);
            for (const name of names)
                root.pending.delete(name);
            lookup.exec(["python3", Quickshell.shellPath("scripts/app_icons.py"), ...names]);
        }
    }

    Process {
        id: lookup
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim())
                    return;
                const results = Object.entries(JSON.parse(text));
                for (const [name] of results)
                    root.attempted.delete(name);
                if (results.length)
                    root.files = new Map([...root.files, ...results]);
            }
        }
        onExited: if (root.pending.size) batch.start()
    }
}
