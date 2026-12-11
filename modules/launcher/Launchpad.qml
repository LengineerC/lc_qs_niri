pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.services
import "SpotlightCatalog.js" as SpotlightCatalog

Scope {
    id: root

    property bool shown: false
    property bool forceSpotlight: false
    property string spotlightMode: "search"
    property string spotlightCommand: ""
    property int spotlightSerial: 0
    readonly property bool useSpotlight: forceSpotlight || ShellSettings.launcherUseSpotlight
    property string targetOutputName: ""
    property string pendingAction: ""
    property int requestRevision: 0
    property int activeRequestRevision: -1

    Component.onDestruction: NiriService.launchpadProgress = 0

    onTargetOutputNameChanged: {
        // A launchpad moved to another output starts a fresh reveal there.
        NiriService.launchpadProgress = 0;
    }

    function cancelFocusedOutputRequest() {
        ++requestRevision;
        pendingAction = "";
    }

    function showOnOutput(outputName, force = false, mode = "search", command = "") {
        if (!outputName)
            return;
        cancelFocusedOutputRequest();
        targetOutputName = outputName;
        forceSpotlight = force;
        spotlightMode = mode;
        spotlightCommand = command;
        ++spotlightSerial;
        shown = true;
    }

    function toggleOnOutput(outputName) {
        if (!outputName)
            return;
        cancelFocusedOutputRequest();
        if (shown && targetOutputName === outputName) {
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
        requestFocusedOutput("open");
    }

    function close() {
        cancelFocusedOutputRequest();
        shown = false;
    }

    function toggle() {
        requestFocusedOutput("toggle");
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
                console.warn("Launchpad: focused output has no name");
                return;
            }
            if (action === "open")
                showOnOutput(outputName);
            else if (action === "toggle")
                toggleOnOutput(outputName);
            else if (action === "spotlight-toggle") {
                if (shown && useSpotlight)
                    close();
                else
                    showOnOutput(outputName, true);
            } else if (action.startsWith("spotlight:")) {
                showOnOutput(outputName, true, action.slice(10));
            } else if (action.startsWith("command:")) {
                showOnOutput(outputName, true, "search", action.slice(8));
            }
        } catch (error) {
            console.warn("Launchpad: cannot parse focused output:",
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
                console.warn("Launchpad: focused-output failed:",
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

        function open(): void { root.requestFocusedOutput("spotlight:search"); }
        function close(): void { if (root.useSpotlight) root.close(); }
        function toggle(): void { root.requestFocusedOutput("spotlight-toggle"); }
        function visible(): bool { return root.shown && root.useSpotlight; }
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
        model: Quickshell.screens.filter(screen => screen && screen.name)

        PanelWindow {
            id: launchpadWindow

            required property ShellScreen modelData
            property real revealProgress: 0
            readonly property bool targetShown: root.shown
                && root.targetOutputName === (modelData?.name ?? "")
                && !root.useSpotlight

            screen: modelData
            visible: !!modelData?.name
                && (targetShown || revealProgress > 0.001)
            color: "transparent"
            exclusiveZone: -1
            exclusionMode: ExclusionMode.Ignore

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace:
                ShellSettings.launchpadBackgroundMode === "window"
                    ? "quickshell:launchpad-window-blur"
                    : "quickshell:launchpad-wallpaper"
            WlrLayershell.keyboardFocus: targetShown
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            onTargetShownChanged: {
                revealAnimation.stop();
                revealAnimation.from = revealProgress;
                revealAnimation.to = targetShown ? 1 : 0;
                revealAnimation.duration = targetShown
                    ? Math.max(180, Appearance.spatialDuration)
                    : Math.max(130, Appearance.fastDuration);
                revealAnimation.easing.type = targetShown
                    ? Easing.OutCubic : Easing.InCubic;
                revealAnimation.start();
            }

            onRevealProgressChanged: {
                if (root.targetOutputName === (modelData?.name ?? ""))
                    NiriService.launchpadProgress = revealProgress;
            }

            NumberAnimation {
                id: revealAnimation

                target: launchpadWindow
                property: "revealProgress"
            }

            Loader {
                anchors.fill: parent
                active: launchpadWindow.visible
                    && ShellSettings.launchpadBackgroundMode === "wallpaper"

                sourceComponent: Component {
                    Item {
                        opacity: launchpadWindow.revealProgress
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            autoPaddingEnabled: false
                            blurEnabled: true
                            blur: 1
                            blurMax: Appearance.px(48)
                            blurMultiplier: 1
                        }

                        Image {
                            anchors.fill: parent
                            source: WallpaperService.fileUrl(
                                WallpaperService.currentPath)
                            sourceSize {
                                width: launchpadWindow.width
                                height: launchpadWindow.height
                            }
                            fillMode: WallpaperService.imageFillMode
                            asynchronous: true
                            cache: false
                            smooth: true
                        }
                    }
                }
            }

            Rectangle {
                id: launchpadTint

                anchors.fill: parent
                opacity: launchpadWindow.revealProgress
                // A quiet center keeps icons clear; stronger edge tint gives
                // the search and footer contrast without another opaque panel.
                readonly property color tint: ShellSettings.barFrostedGlass
                    ? Appearance.barGlassBaseColor : Theme.palette.m3background
                readonly property bool dark: ShellSettings.barFrostedGlass
                    || Theme.darkMode
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: Appearance.withAlpha(launchpadTint.tint,
                            launchpadTint.dark ? 0.64 : 0.56)
                    }
                    GradientStop {
                        position: 0.42
                        color: Appearance.withAlpha(launchpadTint.tint,
                            launchpadTint.dark ? 0.46 : 0.38)
                    }
                    GradientStop {
                        position: 1
                        color: Appearance.withAlpha(launchpadTint.tint,
                            launchpadTint.dark ? 0.7 : 0.6)
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: launchpadWindow.targetShown
                onClicked: root.close()
            }

            Loader {
                anchors.fill: parent
                active: launchpadWindow.visible

                sourceComponent: Component {
                    LaunchpadContent {
                        active: launchpadWindow.targetShown
                        revealProgress: launchpadWindow.revealProgress
                        onCloseRequested: root.close()
                    }
                }
            }
        }
    }

    Variants {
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
                && root.useSpotlight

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
                        onCloseRequested: root.close()
                    }
                }
            }
        }
    }
}
