pragma Singleton
pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common
import "OutputLayout.js" as OutputLayout

Singleton {
    id: root

    property var outputs: []
    property bool refreshing: false
    property bool applying: false
    property string errorMessage: ""
    property var commandQueue: []
    property string operationOutput: ""
    property bool refreshAgain: false
    property var pendingPersistentOutput: null
    property var layoutBeforeResize: []
    property var pendingPositionOutputs: []
    property var persistentOutputs: ({})
    property bool persistenceDirectoryReady: false
    property bool persistenceStateReady: false
    property bool persistenceWritePending: false
    property int recoveryAttempt: 0
    property string recoveryTarget: ""

    readonly property bool persistenceReady:
        persistenceDirectoryReady && persistenceStateReady
    readonly property string niriConfigDirectory:
        stripFileProtocol(StandardPaths.standardLocations(
            StandardPaths.ConfigLocation)[0])
            + "/niri/lc_qs_niri"
    readonly property string persistentConfigFile:
        niriConfigDirectory + "/outputs.kdl"
    readonly property string persistentStateFile:
        ShellSettings.stateDirectory + "/outputs.json"

    readonly property int enabledCount:
        outputs.filter(output => output.enabled).length
    readonly property bool recovering: recoveryProcess.running
        || recoveryRetryTimer.running

    signal applyFinished(bool success, string message)

    function load() {
        // Forces singleton construction from shell.qml.
    }

    function stripFileProtocol(path) {
        return String(path || "").replace(/^file:\/\//, "");
    }

    function refresh() {
        if (applying)
            return;
        if (refreshProcess.running) {
            refreshAgain = true;
            return;
        }
        refreshing = true;
        refreshProcess.output = "";
        refreshProcess.errorOutput = "";
        refreshProcess.running = true;
    }

    function normalizeTransform(transform) {
        const value = String(transform || "normal")
            .toLowerCase().replace(/[_-]/g, "");
        switch (value) {
        case "90":
            return "90";
        case "180":
            return "180";
        case "270":
            return "270";
        case "flipped":
            return "flipped";
        case "flipped90":
            return "flipped-90";
        case "flipped180":
            return "flipped-180";
        case "flipped270":
            return "flipped-270";
        default:
            return "normal";
        }
    }

    function refreshText(refreshRate) {
        return (Number(refreshRate) / 1000).toFixed(3);
    }

    function modeValue(mode) {
        return mode.width + "x" + mode.height
            + "@" + refreshText(mode.refresh_rate);
    }

    function modeLabel(mode) {
        const rate = Number(refreshText(mode.refresh_rate))
            .toFixed(Number(mode.refresh_rate) % 1000 === 0 ? 0 : 2);
        return mode.width + " × " + mode.height + "  " + rate + " Hz"
            + (mode.is_preferred ? "  ★" : "");
    }

    function persistentRecordFor(output) {
        const name = String(output?.name || "");
        if (name && persistentOutputs[name])
            return persistentOutputs[name];

        const matchName = stableOutputName(output);
        if (!matchName)
            return null;
        const key = Object.keys(persistentOutputs).find(candidate =>
            persistentOutputs[candidate]?.matchName === matchName);
        return key === undefined ? null : persistentOutputs[key];
    }

    function normalizeOutput(output) {
        const modes = (output.modes || []).map(mode => ({
            width: Number(mode.width),
            height: Number(mode.height),
            refreshRate: Number(mode.refresh_rate),
            preferred: Boolean(mode.is_preferred),
            value: modeValue(mode),
            label: modeLabel(mode)
        }));
        const currentIndex = output.current_mode === null
                || output.current_mode === undefined
            ? -1 : Number(output.current_mode);
        const currentMode = currentIndex >= 0
                && currentIndex < modes.length
            ? modes[currentIndex]
            : modes.find(mode => mode.preferred) || modes[0] || {
                value: "auto",
                label: "Auto"
            };
        const logical = output.logical;
        const enabled = logical !== null && logical !== undefined;
        const persistent = persistentRecordFor(output);
        const restoredMode = !enabled && persistent?.mode
            ? String(persistent.mode) : currentMode.value;

        return {
            name: String(output.name || ""),
            make: String(output.make || ""),
            model: String(output.model || ""),
            serial: String(output.serial || ""),
            physicalWidth: Number(output.physical_size?.[0] || 0),
            physicalHeight: Number(output.physical_size?.[1] || 0),
            modes: modes,
            currentMode: restoredMode,
            enabled: enabled,
            automaticPosition: persistent
                ? Boolean(persistent.automaticPosition) : !enabled,
            x: enabled
                ? Math.round(Number(logical?.x || 0))
                : Math.round(Number(persistent?.x || 0)),
            y: enabled
                ? Math.round(Number(logical?.y || 0))
                : Math.round(Number(persistent?.y || 0)),
            logicalWidth: Math.round(Number(logical?.width || 0)),
            logicalHeight: Math.round(Number(logical?.height || 0)),
            scale: enabled
                ? Number(logical?.scale || 1)
                : clampedScale(persistent?.scale),
            transform: enabled
                ? normalizeTransform(logical?.transform)
                : normalizeTransform(persistent?.transform),
            vrrSupported: Boolean(output.vrr_supported),
            vrrEnabled: enabled
                ? Boolean(output.vrr_enabled)
                : Boolean(persistent?.vrrEnabled),
            maxBpc: enabled
                ? Number(output.max_bpc || 8)
                : allowedMaxBpc(persistent?.maxBpc
                    ?? output.max_bpc)
        };
    }

    function normalizedOutputs(payload) {
        return Object.keys(payload)
            .map(name => normalizeOutput(payload[name]))
            .sort((first, second) => {
                if (first.enabled !== second.enabled)
                    return first.enabled ? -1 : 1;
                return first.name.localeCompare(second.name);
            });
    }

    function updateOutputs(nextOutputs) {
        if (JSON.stringify(outputs) !== JSON.stringify(nextOutputs))
            outputs = nextOutputs;
        if (enabledCount > 0) {
            recoveryAttempt = 0;
            const recovered = outputs.find(output =>
                output.name === recoveryTarget && output.enabled);
            if (recovered && !recoveryProcess.running && persistenceReady) {
                persistOutputs([outputRecord(recovered)]);
                recoveryTarget = "";
            }
        } else if (!outputs.length) {
            recoveryAttempt = 0;
            recoveryTarget = "";
        }
        ensureEnabledOutput();
    }

    function clampedScale(value) {
        return Math.max(0.5, Math.min(4, Number(value) || 1));
    }

    function ensureEnabledOutput() {
        if (!outputs.length || enabledCount > 0 || applying
                || recoveryProcess.running || recoveryRetryTimer.running)
            return;
        const candidate = outputs[recoveryAttempt % outputs.length];
        const fallback = recoveryAttempt >= outputs.length;
        recoveryAttempt++;
        recoveryTarget = candidate.name;
        // Try the saved setup first; retry with a safe mode if it cannot light up.
        recoveryProcess.exec(fallback ? [
            "sh", "-c",
            'niri msg output "$1" mode auto; '
                + 'niri msg output "$1" scale 1; '
                + 'niri msg output "$1" transform normal; '
                + 'niri msg output "$1" position auto; '
                + 'niri msg output "$1" vrr off; '
                + 'niri msg output "$1" max-bpc 8; '
                + 'niri msg output "$1" on',
            "qs-output-recovery", candidate.name
        ] : ["niri", "msg", "output", candidate.name, "on"]);
    }

    function moveOutput(name, x, y) {
        const output = outputs.find(item => item.name === name);
        if (!output?.enabled || applying || recovering
                || !Number.isFinite(x) || !Number.isFinite(y))
            return;
        errorMessage = "";
        operationOutput = name;
        pendingPersistentOutput = outputRecord(output,
            undefined, undefined, undefined, undefined, false, x, y);
        commandQueue = [positionCommand(pendingPersistentOutput)];
        startOperation();
    }

    function stableOutputName(output) {
        const make = String(output?.make || "").trim();
        const model = String(output?.model || "").trim();
        const serial = String(output?.serial || "").trim();
        if (make && model && serial)
            return make + " " + model + " " + serial;
        return String(output?.name || "").trim();
    }

    function allowedMaxBpc(value) {
        const number = Math.round(Number(value) || 8);
        return [6, 8, 10, 12, 14, 16].includes(number)
            ? number : 8;
    }

    function outputRecord(output, enabled = undefined,
            mode = undefined, scale = undefined,
            transform = undefined, automaticPosition = undefined,
            x = undefined, y = undefined, vrrEnabled = undefined,
            maxBpc = undefined) {
        return {
            name: String(output.name),
            matchName: stableOutputName(output),
            make: String(output.make || ""),
            model: String(output.model || ""),
            serial: String(output.serial || ""),
            enabled: enabled === undefined
                ? Boolean(output.enabled) : Boolean(enabled),
            mode: String(mode === undefined
                ? output.currentMode : mode || "auto"),
            scale: clampedScale(scale === undefined
                ? output.scale : scale),
            transform: normalizeTransform(transform === undefined
                ? output.transform : transform),
            automaticPosition: automaticPosition === undefined
                ? (output.automaticPosition === undefined
                    ? !output.enabled
                    : Boolean(output.automaticPosition))
                : Boolean(automaticPosition),
            x: Math.round(Number(x === undefined ? output.x : x) || 0),
            y: Math.round(Number(y === undefined ? output.y : y) || 0),
            vrrEnabled: vrrEnabled === undefined
                ? Boolean(output.vrrEnabled) : Boolean(vrrEnabled),
            maxBpc: allowedMaxBpc(maxBpc === undefined
                ? output.maxBpc : maxBpc)
        };
    }

    function escapeKdlString(value) {
        return String(value || "")
            .replace(/\\/g, "\\\\")
            .replace(/"/g, "\\\"");
    }

    function formatConfigNumber(value) {
        const number = Number(value);
        if (!Number.isFinite(number))
            return "1";
        return Number(number.toFixed(4)).toString();
    }

    function serializeOutput(record) {
        const lines = [
            "output \"" + escapeKdlString(
                record.matchName || record.name) + "\" {"
        ];
        if (!record.enabled)
            lines.push("    off");
        if (record.mode && record.mode !== "auto")
            lines.push("    mode \""
                + escapeKdlString(record.mode) + "\"");
        lines.push("    scale "
            + formatConfigNumber(record.scale));
        lines.push("    transform \""
            + escapeKdlString(normalizeTransform(
                record.transform)) + "\"");
        if (!record.automaticPosition) {
            lines.push("    position x="
                + Math.round(Number(record.x) || 0)
                + " y=" + Math.round(Number(record.y) || 0));
        }
        if (record.vrrEnabled)
            lines.push("    variable-refresh-rate");
        lines.push("    max-bpc "
            + allowedMaxBpc(record.maxBpc));
        lines.push("}");
        return lines.join("\n");
    }

    function persistentRecords() {
        return Object.keys(persistentOutputs)
            .map(key => persistentOutputs[key])
            .filter(record => record && record.name)
            .sort((first, second) =>
                String(first.matchName || first.name).localeCompare(
                    String(second.matchName || second.name)));
    }

    function writePersistentFiles() {
        if (!persistenceReady) {
            persistenceWritePending = true;
            return;
        }

        persistenceWritePending = false;
        const records = persistentRecords();
        const configText = [
            "// Auto-generated by QuickShell display settings.",
            "// Changes made here can be overwritten from the settings window.",
            ""
        ].concat(records.map(record =>
            serializeOutput(record) + "\n")).join("\n");
        persistentConfigStorage.setText(configText);
        persistentStateStorage.setText(JSON.stringify({
            version: 1,
            outputs: records
        }, null, 2));
    }

    function seedPersistentOutputs() {
        const next = Object.assign({}, persistentOutputs);
        for (const output of outputs) {
            if (!output?.name || next[output.name])
                continue;
            const record = outputRecord(output);
            const duplicateKey = Object.keys(next).find(key =>
                next[key]?.matchName === record.matchName);
            if (!duplicateKey)
                next[record.name] = record;
        }
        persistentOutputs = next;
    }

    function persistOutputs(records) {
        seedPersistentOutputs();
        const next = Object.assign({}, persistentOutputs);
        for (const record of records) {
            for (const key of Object.keys(next)) {
                if (key === record.name
                        || next[key]?.matchName === record.matchName)
                    delete next[key];
            }
            next[record.name] = record;
        }
        persistentOutputs = next;
        writePersistentFiles();
    }

    function loadPersistentState(text) {
        try {
            const payload = JSON.parse(String(text));
            const records = Array.isArray(payload)
                ? payload : payload.outputs;
            if (!Array.isArray(records))
                throw new Error("Invalid output state");
            const restored = {};
            for (const record of records) {
                if (!record?.name)
                    continue;
                restored[String(record.name)] = {
                    name: String(record.name),
                    matchName: String(record.matchName
                        || record.name),
                    make: String(record.make || ""),
                    model: String(record.model || ""),
                    serial: String(record.serial || ""),
                    enabled: Boolean(record.enabled),
                    mode: String(record.mode || "auto"),
                    scale: clampedScale(record.scale),
                    transform: normalizeTransform(
                        record.transform),
                    automaticPosition:
                        Boolean(record.automaticPosition),
                    x: Math.round(Number(record.x) || 0),
                    y: Math.round(Number(record.y) || 0),
                    vrrEnabled: Boolean(record.vrrEnabled),
                    maxBpc: allowedMaxBpc(record.maxBpc)
                };
            }
            persistentOutputs = restored;
        } catch (error) {
            console.warn(
                "OutputService: cannot parse persistent state:",
                error);
            persistentOutputs = ({});
        }
        persistenceStateReady = true;
        if (persistenceWritePending)
            writePersistentFiles();
        refresh();
    }

    function applyOutput(name, enabled, mode, scale,
            transform, automaticPosition, x, y, vrrEnabled, maxBpc) {
        const current = outputs.find(output => output.name === name);
        if (!current || applying || recovering)
            return false;

        if (!enabled && current.enabled && enabledCount <= 1) {
            errorMessage = I18n.tr("cannotDisableLastOutput");
            applyFinished(false, errorMessage);
            return false;
        }

        errorMessage = "";
        operationOutput = name;
        commandQueue = [];
        pendingPersistentOutput = outputRecord(
            current, enabled, mode, scale, transform,
            automaticPosition, x, y, vrrEnabled, maxBpc);
        const requested = pendingPersistentOutput;
        if (current.enabled && enabled && enabledCount > 1
                && current.automaticPosition === requested.automaticPosition
                && (current.currentMode !== requested.mode
                    || current.scale !== requested.scale
                    || current.transform !== requested.transform))
            layoutBeforeResize = outputs;

        if (!enabled) {
            commandQueue.push(["niri", "msg", "output", name, "off"]);
        } else {
            if (!current.enabled)
                commandQueue.push(["niri", "msg", "output", name, "on"]);

            commandQueue.push([
                "niri", "msg", "output", name, "mode",
                String(mode || "auto")
            ]);
            commandQueue.push([
                "niri", "msg", "output", name, "scale",
                String(clampedScale(scale))
            ]);
            commandQueue.push([
                "niri", "msg", "output", name, "transform",
                normalizeTransform(transform)
            ]);
            if (automaticPosition) {
                commandQueue.push([
                    "niri", "msg", "output", name,
                    "position", "auto"
                ]);
            } else {
                commandQueue.push(positionCommand(requested));
            }
            if (current.vrrSupported) {
                commandQueue.push([
                    "niri", "msg", "output", name, "vrr",
                    vrrEnabled ? "on" : "off"
                ]);
            }
            commandQueue.push([
                "niri", "msg", "output", name, "max-bpc",
                String(maxBpc)
            ]);
        }

        startOperation();
        return true;
    }

    function positionCommand(output) {
        return ["niri", "msg", "output", output.name, "position", "set",
            String(output.x), String(output.y)];
    }

    function startOperation() {
        refreshProcess.discardResult = refreshProcess.running;
        applying = true;
        runNextCommand();
    }

    function runNextCommand() {
        if (commandQueue.length === 0) {
            operationReadProcess.output = "";
            operationReadProcess.errorOutput = "";
            operationReadProcess.running = true;
            return;
        }

        commandProcess.errorOutput = "";
        commandProcess.command = commandQueue.shift();
        commandProcess.running = true;
    }

    function receiveOperationOutputs(payload) {
        if (layoutBeforeResize.length) {
            const moved = OutputLayout.positionsAfterResize(
                layoutBeforeResize, normalizedOutputs(payload),
                pendingPersistentOutput);
            layoutBeforeResize = [];
            if (moved.length) {
                pendingPositionOutputs = moved.map(output =>
                    outputRecord(output, undefined, undefined, undefined,
                        undefined, false));
                commandQueue = moved.map(output => positionCommand(output));
                runNextCommand();
                return;
            }
        }

        persistOutputs([pendingPersistentOutput, ...pendingPositionOutputs]);
        updateOutputs(normalizedOutputs(payload));
        finishOperation("");
        ensureEnabledOutput();
    }

    function finishOperation(message) {
        commandQueue = [];
        layoutBeforeResize = [];
        pendingPositionOutputs = [];
        pendingPersistentOutput = null;
        errorMessage = message;
        applying = false;
        applyFinished(!message, message);
        operationOutput = "";
        if (message)
            refresh();
    }

    Component.onCompleted: {
        // This must survive a Qt/Wayland crash when the last output disappears.
        Quickshell.execDetached([
            "python3", stripFileProtocol(
                Qt.resolvedUrl("../scripts/output_guard.py"))
        ]);
        persistenceDirectoryProcess.running = true;
        refresh();
    }

    Timer {
        // Remains active when settings are closed and when all screens vanish.
        interval: 2000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Connections {
        target: Quickshell
        function onScreensChanged() { root.refresh(); }
    }

    Process {
        id: recoveryProcess
        onExited: recoveryRetryTimer.restart()
    }

    Timer {
        id: recoveryRetryTimer
        interval: 1000
        onTriggered: root.refresh()
    }

    Process {
        id: refreshProcess
        property string output: ""
        property string errorOutput: ""
        property bool discardResult: false
        command: ["niri", "msg", "-j", "outputs"]
        stdout: StdioCollector {
            onStreamFinished: refreshProcess.output = text
        }
        stderr: StdioCollector {
            onStreamFinished: refreshProcess.errorOutput = text.trim()
        }
        onExited: exitCode => {
            root.refreshing = false;
            if (!discardResult) {
                if (exitCode === 0) {
                    try {
                        root.updateOutputs(root.normalizedOutputs(JSON.parse(output)));
                    } catch (error) {
                        root.errorMessage = I18n.tr("displayReadFailed") + ": " + error;
                        console.warn("OutputService: cannot parse outputs:", error);
                    }
                } else if (!root.errorMessage) {
                    root.errorMessage = errorOutput || I18n.tr("displayReadFailed");
                }
            }
            discardResult = false;

            if (root.refreshAgain) {
                root.refreshAgain = false;
                Qt.callLater(() => root.refresh());
            }
        }
    }

    Process {
        id: operationReadProcess
        property string output: ""
        property string errorOutput: ""
        command: refreshProcess.command
        stdout: StdioCollector {
            onStreamFinished: operationReadProcess.output = text
        }
        stderr: StdioCollector {
            onStreamFinished: operationReadProcess.errorOutput = text.trim()
        }
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.finishOperation(errorOutput || I18n.tr("displayReadFailed"));
                return;
            }
            try {
                root.receiveOperationOutputs(JSON.parse(output));
            } catch (error) {
                root.finishOperation(I18n.tr("displayReadFailed") + ": " + error);
            }
        }
    }

    Process {
        id: commandProcess

        property string errorOutput: ""
        stderr: StdioCollector {
            onStreamFinished: commandProcess.errorOutput = text.trim()
        }
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.finishOperation(commandProcess.errorOutput
                    || I18n.tr("displayApplyFailed"));
                return;
            }
            root.runNextCommand();
        }
    }

    Process {
        id: persistenceDirectoryProcess

        command: [
            "mkdir", "-p",
            root.niriConfigDirectory,
            ShellSettings.stateDirectory
        ]
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.errorMessage =
                    I18n.tr("displayPersistenceFailed");
                return;
            }
            root.persistenceDirectoryReady = true;
            Qt.callLater(() =>
                persistentStateStorage.reload());
        }
    }

    FileView {
        id: persistentStateStorage

        path: root.persistentStateFile
        printErrors: false

        onLoaded: {
            if (root.persistenceDirectoryReady)
                root.loadPersistentState(text());
        }
        onLoadFailed: error => {
            if (!root.persistenceDirectoryReady)
                return;
            root.persistentOutputs = ({});
            root.persistenceStateReady = true;
            if (root.persistenceWritePending)
                root.writePersistentFiles();
        }
    }

    FileView {
        id: persistentConfigStorage

        path: root.persistentConfigFile
        printErrors: false
    }

    IpcHandler {
        target: "outputs"

        function saveCurrent(): void {
            root.seedPersistentOutputs();
            root.writePersistentFiles();
        }

        function configPath(): string {
            return root.persistentConfigFile;
        }

        function statePath(): string {
            return root.persistentStateFile;
        }

        function persistentCount(): int {
            return root.persistentRecords().length;
        }
    }
}
