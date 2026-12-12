pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import "SpotlightCatalog.js" as SpotlightCatalog

Scope {
    id: root

    property bool shown: false
    property string spotlightMode: "search"
    property string spotlightCommand: ""
    property int spotlightSerial: 0
    property string targetOutputName: ""
    property string pendingAction: ""
    property int requestRevision: 0
    property int activeRequestRevision: -1

    function cancelFocusedOutputRequest() {
        ++requestRevision;
        pendingAction = "";
    }

    function showOnOutput(outputName, mode = "search", command = "") {
        if (!outputName)
            return;
        cancelFocusedOutputRequest();
        targetOutputName = outputName;
        spotlightMode = mode;
        spotlightCommand = command;
        ++spotlightSerial;
        shown = true;
    }

    function toggleOnOutput(outputName, opening) {
        if (!outputName)
            return;
        if (shown && targetOutputName === outputName) {
            if (!opening)
                close();
            return;
        }
        showOnOutput(outputName);
    }

    function requestFocusedOutput(action) {
        ++requestRevision;
        pendingAction = action;
        if (!focusedOutputProcess.running)
            startFocusedOutputRequest();
    }

    function startFocusedOutputRequest() {
        if (!pendingAction || focusedOutputProcess.running)
            return;
        activeRequestRevision = requestRevision;
        focusedOutputProcess.output = "";
        focusedOutputProcess.exec([
            "niri", "msg", "--json", "focused-output"
        ]);
    }

    function open() {
        requestFocusedOutput("spotlight:search");
    }

    function close() {
        cancelFocusedOutputRequest();
        shown = false;
    }

    function toggle() {
        // Capture the state before asking Niri. A second shortcut during the
        // reveal can finish its output lookup after the animation has ended.
        const opening = shown && windows.instances.some(window =>
            window.targetShown && window.revealProgress < 1);
        requestFocusedOutput(opening ? "ensureShown" : "toggle");
    }

    function handleFocusedOutputResult(outputText, completedRevision) {
        if (completedRevision !== requestRevision
                || completedRevision !== activeRequestRevision) {
            return;
        }

        const action = pendingAction;
        pendingAction = "";
        if (!action)
            return;

        try {
            const output = JSON.parse(String(outputText ?? "").trim());
            const outputName = String(output?.name ?? "");
            if (!outputName) {
                console.warn("Spotlight: focused output has no name");
                return;
            }
            if (action === "toggle" || action === "ensureShown")
                toggleOnOutput(outputName, action === "ensureShown");
            else if (action.startsWith("spotlight:"))
                showOnOutput(outputName, action.slice(10));
            else if (action.startsWith("command:"))
                showOnOutput(outputName, "search", action.slice(8));
        } catch (error) {
            console.warn("Spotlight: cannot parse focused output:",
                outputText, error);
        }
    }

    Process {
        id: focusedOutputProcess

        property string output: ""

        stdout: StdioCollector {
            onStreamFinished:
                focusedOutputProcess.output = text
        }

        stderr: StdioCollector {
            id: focusedOutputError
        }

        onExited: (exitCode, exitStatus) => {
            const completedRevision = root.activeRequestRevision;
            if (exitCode === 0) {
                root.handleFocusedOutputResult(
                    focusedOutputProcess.output, completedRevision);
            } else {
                if (completedRevision === root.requestRevision)
                    root.pendingAction = "";
                console.warn("Spotlight: focused-output failed:",
                    exitCode, exitStatus, focusedOutputError.text);
            }

            root.activeRequestRevision = -1;
            if (root.pendingAction)
                Qt.callLater(root.startFocusedOutputRequest);
        }
    }

    IpcHandler {
        target: "launcher"

        function open(): void {
            root.open();
        }

        function close(): void {
            root.close();
        }

        function toggle(): void {
            root.toggle();
        }

        function visible(): bool {
            return root.shown;
        }
    }

    IpcHandler {
        target: "spotlight"

        function open(): void { root.open(); }
        function close(): void { root.close(); }
        function toggle(): void {
            if (root.shown)
                root.close();
            else
                root.open();
        }
        function visible(): bool { return root.shown; }
        function search(): void { open(); }
        function apps(): void { openMode("apps"); }
        function files(): void { openMode("files"); }
        function clipboard(): void { openMode("clipboard"); }
        function commands(): void { openMode("commands"); }
        function web(): void { openMode("web"); }

        function openMode(mode: string): string {
            if (!["search", "apps", "clipboard", "files", "web", "commands",
                    "settings", "actions", "calc", "currency", "time", "map"].includes(mode))
                return "INVALID_MODE";
            root.requestFocusedOutput("spotlight:" + mode);
            return "OK";
        }

        function command(name: string): string {
            const entry = SpotlightCatalog.command(name.trim().replace(/^[/]/, "").toLowerCase());
            if (!entry || SpotlightCatalog.isPresentation(entry[3]))
                return "INVALID_COMMAND";
            root.requestFocusedOutput("command:" + entry[0]);
            return "OK";
        }
    }

    Variants {
        id: windows
        model: Quickshell.screens.filter(screen => screen && screen.name)

        // A centered layer-shell surface behaves like a frameless utility
        // window: Niri cannot tile or drag it, and no client-side title bar is
        // introduced. Its geometry remains local to the focused output.
        PanelWindow {
            id: spotlightWindow

            required property ShellScreen modelData
            property real revealProgress: 0
            readonly property bool targetShown: root.shown
                && root.targetOutputName === (modelData?.name ?? "")

            screen: modelData
            visible: !!modelData?.name
                && (targetShown || revealProgress > 0.001)
            color: "transparent"
            implicitWidth: Math.max(1, Math.min(Appearance.px(640),
                (modelData?.width ?? 0) - Appearance.px(48)))
            implicitHeight: Math.max(1, Math.min(Appearance.px(480),
                (modelData?.height ?? 0) - Appearance.px(100)))
            exclusiveZone: -1
            exclusionMode: ExclusionMode.Ignore

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:spotlight"
            WlrLayershell.keyboardFocus: targetShown
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            BackgroundEffect.blurRegion: ShellSettings.barFrostedGlass
                ? spotlightBlurRegion : null

            Region {
                id: spotlightBlurRegion

                Region {
                    item: spotlightLoader.item?.searchRegion ?? null
                    radius: Appearance.px(28)
                }
                Region {
                    item: spotlightLoader.item?.resultsPresented
                        ? spotlightLoader.item.resultRegion : null
                    radius: Appearance.px(22)
                }

                Region {
                    item: spotlightLoader.item?.modeButtons.itemAt(0) ?? null
                    shape: RegionShape.Ellipse
                }

                Region {
                    item: spotlightLoader.item?.modeButtons.itemAt(1) ?? null
                    shape: RegionShape.Ellipse
                }

                Region {
                    item: spotlightLoader.item?.modeButtons.itemAt(2) ?? null
                    shape: RegionShape.Ellipse
                }

                Region {
                    item: spotlightLoader.item?.modeButtons.itemAt(3) ?? null
                    shape: RegionShape.Ellipse
                }
            }

            mask: Region {
                Region {
                    item: spotlightLoader.item?.searchRegion ?? null
                    radius: Appearance.px(28)
                }
                Region {
                    item: spotlightLoader.item?.resultsPresented
                        ? spotlightLoader.item.resultRegion : null
                    radius: Appearance.px(22)
                }

                Region {
                    item: spotlightLoader.item?.modeButtons.itemAt(0) ?? null
                    shape: RegionShape.Ellipse
                }

                Region {
                    item: spotlightLoader.item?.modeButtons.itemAt(1) ?? null
                    shape: RegionShape.Ellipse
                }

                Region {
                    item: spotlightLoader.item?.modeButtons.itemAt(2) ?? null
                    shape: RegionShape.Ellipse
                }

                Region {
                    item: spotlightLoader.item?.modeButtons.itemAt(3) ?? null
                    shape: RegionShape.Ellipse
                }
            }

            onTargetShownChanged: {
                revealAnimation.stop();
                revealAnimation.from = revealProgress;
                revealAnimation.to = targetShown ? 1 : 0;
                revealAnimation.duration = targetShown
                    ? Math.max(150, Appearance.fastDuration)
                    : Math.max(110, Appearance.fastDuration);
                revealAnimation.easing.type = targetShown
                    ? Easing.OutCubic : Easing.InCubic;
                revealAnimation.start();
            }

            NumberAnimation {
                id: revealAnimation
                target: spotlightWindow
                property: "revealProgress"
            }

            Loader {
                id: spotlightLoader
                anchors.fill: parent
                active: spotlightWindow.visible

                sourceComponent: Component {
                    SpotlightContent {
                        active: spotlightWindow.targetShown
                        revealProgress: spotlightWindow.revealProgress
                        initialMode: root.spotlightMode
                        initialCommand: root.spotlightCommand
                        requestSerial: root.spotlightSerial
                        onCloseRequested: if (spotlightWindow.targetShown) root.close()
                    }
                }
            }
        }
    }
}
