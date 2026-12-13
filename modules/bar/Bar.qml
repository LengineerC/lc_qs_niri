pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.modules.sidebar
import qs.services

Scope {
    id: root

    function showKeyboardPanel(page, toggle) {
        const calendar = page === "calendar";
        const shown = bar => calendar ? bar.panelHost.calendarPanelShown : bar.panelHost.clipboardPanelShown;
        const focused = Object.values(NiriService.workspaceStates).find(ws => ws.is_focused);
        const target = bars.instances.find(bar => bar.modelData?.name === focused?.output)
            ?? bars.instances[0];
        if (!target || NiriService.overviewOpen)
            return;
        for (const bar of bars.instances) {
            if (bar !== target && shown(bar))
                bar.panelHost.closePopup();
        }
        if (toggle && shown(target)) {
            target.panelHost.closePopup();
        } else {
            target.keyboardPopup = true;
            if (calendar)
                target.panelHost.openCalendarPanel();
            else
                target.panelHost.openClipboardPanel();
        }
    }

    IpcHandler {
        target: "plugin:weekly-calendar"
        function togglePanel(): void { root.showKeyboardPanel("calendar", true); }
    }

    IpcHandler {
        target: "clipboard"

        function open(): void { root.showKeyboardPanel("clipboard", false); }
        function toggle(): void { root.showKeyboardPanel("clipboard", true); }
        function close(): void {
            for (const bar of bars.instances) {
                if (bar.panelHost.clipboardPanelShown)
                    bar.panelHost.closePopup();
            }
        }
        function visible(): bool {
            return bars.instances.some(bar => bar.panelHost.clipboardPanelShown);
        }
    }

    Variants {
        id: bars
        model: Quickshell.screens.filter(screen => screen && screen.name)

        PanelWindow {
            id: barWindow

            readonly property alias panelHost: barContent
            // Keep focus through a switch to another page of the same popup.
            // Dropping it mid-switch would trigger the focus dismissal timer.
            property bool keyboardPopup: false

            required property ShellScreen modelData
            // Translate the Bar body out of view without changing the stable
            // layer-shell geometry or exclusive zone.
            // Retract the complete silhouette. The connector corners extend
            // below the Bar, so moving only by barHeight would leave them
            // visible at the top edge after the animation finishes.
            readonly property real hiddenOffset:
                -(Appearance.barHeight
                    + (ShellSettings.barCornersEnabled
                        ? Appearance.cornerSize : 0))
            // Keep every part of the glass silhouette active while it slides.
            // The blur is disabled only after the complete shape is offscreen.
            readonly property bool glassEffectActive:
                ShellSettings.barFrostedGlass
                    && NiriService.overviewProgress < 0.999
            readonly property bool connectorGlassEffectActive:
                ShellSettings.barFrostedGlass
                    && ShellSettings.barCornersEnabled
                    && NiriService.overviewProgress < 0.999

            screen: modelData
            visible: !!modelData?.name

            anchors {
                top: ShellSettings.barPosition !== "bottom"
                bottom: ShellSettings.barPosition !== "top"
                left: ShellSettings.barPosition !== "right"
                right: ShellSettings.barPosition !== "left"
            }

            // A removed output may clear modelData before Variants destroys us.
            // Layer-shell surfaces without opposite anchors need a nonzero size.
            implicitWidth: Math.max(1, modelData?.width ?? 1)
            implicitHeight: Math.max(1, modelData?.height ?? 1)
            // Keep the layer-shell geometry stable while overview animates.
            // Resizing the exclusive zone mid-animation can expose an
            // unpainted compositor frame.
            exclusiveZone: Appearance.barHeight
            exclusionMode: ExclusionMode.Normal
            color: "transparent"

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell:bar"
            // Niri only grants OnDemand focus on a click or a newly mapped
            // surface. An IPC-opened clipboard needs the existing bar to
            // receive typing immediately, including input method events.
            WlrLayershell.keyboardFocus: NiriService.overviewProgress > 0
                ? WlrKeyboardFocus.None
                : keyboardPopup ? WlrKeyboardFocus.Exclusive
                : barContent.popupShown || barContent.barContainsMouse
                    ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            // QuickShell 0.3's ext-background-effect support lets the
            // compositor blur only these visible shapes even though this
            // merged Bar/Panel surface is screen-height. Glass mode adds a
            // fixed neutral tint rather than an opaque Material background.
            BackgroundEffect.blurRegion: Region {
                Region {
                    item: barWindow.glassEffectActive
                        ? barContent.barMask : null
                }

                Region {
                    item: barWindow.connectorGlassEffectActive
                        ? barContent.leftCornerBlurBounds : null

                    Region {
                        item: barWindow.connectorGlassEffectActive
                            ? barContent.leftCornerBlurCutout : null
                        shape: RegionShape.Ellipse
                        intersection: Intersection.Subtract
                    }
                }

                Region {
                    item: barWindow.connectorGlassEffectActive
                        ? barContent.rightCornerBlurBounds : null

                    Region {
                        item: barWindow.connectorGlassEffectActive
                            ? barContent.rightCornerBlurCutout : null
                        shape: RegionShape.Ellipse
                        intersection: Intersection.Subtract
                    }
                }

                Region {
                    // Panels close when overview starts; do not let their
                    // exit animation keep a blurred patch at the top edge.
                    item: barWindow.glassEffectActive
                        ? barContent.popupMask : null
                    radius: barContent.popupRadius
                }
            }

            Region {
                id: normalMask

                Region {
                    // Keep the bar hit region in window coordinates. Using an
                    // item below the animated barSurface can leave the
                    // layer-shell input region at its overview offset.
                    x: barContent.barX
                    y: barContent.barY
                    width: ShellSettings.barVertical ? Appearance.barHeight : barWindow.width
                    height: ShellSettings.barVertical ? barWindow.height : Appearance.barHeight
                }
                Region {
                    item: barContent.popupMask
                    radius: barContent.popupRadius
                }
            }

            Region {
                id: overviewMask
            }

            Shortcut {
                sequence: "Escape"
                enabled: barContent.clipboardPanelShown || (barWindow.keyboardPopup && !barContent.calendarPanelShown)
                onActivated: barContent.closePopup()
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: barWindow.keyboardPopup ? Qt.AllButtons : Qt.LeftButton
                onPressed: mouse => {
                    if (!barWindow.keyboardPopup)
                        return;
                    const panel = barContent.popupMask;
                    const bar = barContent.barMask;
                    if (!panel.contains(mapToItem(panel, mouse.x, mouse.y))
                            && !bar.contains(mapToItem(bar, mouse.x, mouse.y)))
                        barContent.closePopup();
                }
                onClicked: if (!barWindow.keyboardPopup) forceActiveFocus()
            }

            // Do not disable the whole Qt Quick subtree during overview.
            // Swap the Wayland input region instead, then restore a fresh,
            // fixed-coordinate mask after the slide-in animation completes.
            // Exclusive focus cannot detect an outside click via focus loss.
            // Only capture that click while the shortcut panel is active.
            mask: NiriService.overviewProgress > 0
                ? overviewMask : keyboardPopup ? null : normalMask

            Timer {
                id: focusDismissTimer

                interval: 120
                onTriggered: {
                    if (barContent.popupShown
                            && !barContent.hostWindowActive
                            && !barContent.popupContainsMouse
                            && NotificationService
                                .panelFocusProxyOutputName
                                !== (barWindow.modelData?.name ?? "")) {
                        barContent.closePopup();
                    }
                }
            }

            Connections {
                target: SettingsLauncher
                enabled: barWindow.keyboardPopup
                function onOpenRequested() { barContent.closePopup(); }
            }

            Connections {
                target: barContent

                function onPopupShownChanged() {
                    if (!barContent.popupShown) {
                        barWindow.keyboardPopup = false;
                        focusDismissTimer.stop();
                        return;
                    }

                    // The hover binding above lets Niri focus this surface
                    // on the opening click. Also request activation after
                    // bindings have settled for keyboard/touch activation.
                    focusDismissTimer.stop();
                    if (NotificationService.panelFocusProxyOutputName
                            === (barWindow.modelData?.name ?? "")) {
                        return;
                    }
                    barContent.requestHostWindowFocus();
                    Qt.callLater(
                        () => barContent.requestHostWindowFocus());
                }

                function onHostWindowActiveChanged() {
                    if (barContent.hostWindowActive) {
                        focusDismissTimer.stop();
                    } else if (barContent.popupShown
                            && NotificationService
                                .panelFocusProxyOutputName
                                !== (barWindow.modelData?.name ?? "")) {
                        focusDismissTimer.restart();
                    }
                }

                function onPopupContainsMouseChanged() {
                    if (barContent.popupContainsMouse) {
                        focusDismissTimer.stop();
                    } else if (barContent.popupShown
                            && !barContent.hostWindowActive
                            && NotificationService
                                .panelFocusProxyOutputName
                                !== (barWindow.modelData?.name ?? "")) {
                        focusDismissTimer.restart();
                    }
                }
            }

            Item {
                id: barSurface

                width: parent.width
                // The popup is a descendant of this item. Keep its whole
                // ancestor chain large enough for Qt Quick to route pointer
                // events to content drawn below the bar.
                height: parent.height
                x: ShellSettings.barPosition === "left"
                    ? barWindow.hiddenOffset * NiriService.overviewProgress
                    : ShellSettings.barPosition === "right"
                    ? -barWindow.hiddenOffset * NiriService.overviewProgress : 0
                y: ShellSettings.barPosition === "top"
                    ? barWindow.hiddenOffset * NiriService.overviewProgress
                    : ShellSettings.barPosition === "bottom"
                    ? -barWindow.hiddenOffset * NiriService.overviewProgress : 0

                BarContent {
                    id: barContent

                    outputName: (modelData?.name ?? "")
                    effectsOpacity:
                        1 - NiriService.overviewProgress
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                        left: parent.left
                        right: parent.right
                    }
                }
            }

            Connections {
                target: NiriService

                function onOverviewOpenChanged() {
                    if (NiriService.overviewOpen)
                        barContent.closeOverlays();
                }
            }
        }
    }

    // A permanently mapped bar cannot acquire Niri's OnDemand focus from an
    // IPC request. Map only this tiny, non-interactive surface so the bar and
    // its popup keep their existing geometry and animation state.
    Variants {
        model: Quickshell.screens.filter(screen => screen && screen.name)

        PanelWindow {
            id: notificationFocusWindow

            required property ShellScreen modelData
            property bool acquiredFocus: false

            screen: modelData
            visible: !!modelData?.name && NotificationService.panelVisible
                && NotificationService.panelFocusProxyOutputName
                    === (modelData?.name ?? "")
            implicitWidth: 2
            implicitHeight: 2

            anchors {
                top: true
                left: true
            }

            exclusionMode: ExclusionMode.Ignore
            color: Appearance.barSurfaceColor

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace:
                "quickshell:notification-ipc-focus"
            WlrLayershell.keyboardFocus: visible
                ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            Region {
                id: notificationFocusMask
            }

            mask: notificationFocusMask

            onVisibleChanged: {
                if (!visible) {
                    focusWindowDismissTimer.stop();
                    acquiredFocus = false;
                }
            }

            Item {
                readonly property bool hostWindowActive: Window.active

                onHostWindowActiveChanged: {
                    if (hostWindowActive) {
                        notificationFocusWindow.acquiredFocus = true;
                        focusWindowDismissTimer.stop();
                    } else if (notificationFocusWindow.visible
                            && notificationFocusWindow.acquiredFocus) {
                        focusWindowDismissTimer.restart();
                    }
                }
            }

            Timer {
                id: focusWindowDismissTimer

                interval: 120
                onTriggered: {
                    if (!notificationFocusWindow.visible
                            || !notificationFocusWindow.acquiredFocus) {
                        return;
                    }

                    if (NotificationService.panelHostFocusOutputName
                            === (notificationFocusWindow.modelData?.name ?? "")) {
                        NotificationService.releasePanelFocusProxy(
                            (notificationFocusWindow.modelData?.name ?? ""));
                    } else {
                        NotificationService.closePanel();
                    }
                }
            }
        }
    }

    // Keep the sidebar on its own layer-shell surface. Niri automatically
    // focuses a newly mapped OnDemand surface, including when it was opened
    // through Quickshell IPC. The always-mapped bar surface cannot trigger
    // that compositor behaviour by changing an Item's visibility alone.
    Variants {
        model: Quickshell.screens.filter(screen => screen && screen.name)

        PanelWindow {
            id: sidebarWindow

            required property ShellScreen modelData
            readonly property real sidebarWidth:
                Math.min(Appearance.px(390),
                    Math.max(Appearance.px(320),
                        (modelData?.width ?? 0) * 0.32))
            property bool mappingEnabled: true
            property bool acquiredFocus: false

            screen: modelData
            visible: !!modelData?.name
                && mappingEnabled && leftSidebar.surfaceVisible
            implicitWidth: sidebarWidth + Appearance.px(24)

            anchors {
                top: true
                bottom: true
                left: true
            }

            margins.top: ShellSettings.barPosition === "top" ? Appearance.barHeight : 0
            margins.bottom: ShellSettings.barPosition === "bottom" ? Appearance.barHeight : 0
            margins.left: ShellSettings.barPosition === "left" ? Appearance.barHeight : 0
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell:left-sidebar"
            WlrLayershell.keyboardFocus: leftSidebar.shown
                ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            BackgroundEffect.blurRegion: ShellSettings.barFrostedGlass
                ? leftSidebar.cardRegion : null
            mask: leftSidebar.cardRegion

            Timer {
                id: sidebarFocusDismissTimer

                interval: 120
                onTriggered: {
                    if (leftSidebar.shown
                            && sidebarWindow.acquiredFocus
                            && !leftSidebar.hostWindowActive
                            && !leftSidebar.pointerInside) {
                        leftSidebar.close();
                    }
                }
            }

            Connections {
                target: leftSidebar

                function onShownChanged() {
                    sidebarFocusDismissTimer.stop();

                    if (!leftSidebar.shown) {
                        sidebarWindow.acquiredFocus = false;
                        return;
                    }

                    sidebarWindow.acquiredFocus = false;
                    sidebarWindow.mappingEnabled = false;
                    Qt.callLater(() => {
                        if (leftSidebar.shown)
                            sidebarWindow.mappingEnabled = true;
                    });
                }

                function onPointerInsideChanged() {
                    if (leftSidebar.pointerInside) {
                        sidebarFocusDismissTimer.stop();
                    } else if (leftSidebar.shown
                            && sidebarWindow.acquiredFocus
                            && !leftSidebar.hostWindowActive) {
                        sidebarFocusDismissTimer.restart();
                    }
                }

                function onHostWindowActiveChanged() {
                    if (leftSidebar.hostWindowActive
                            && leftSidebar.shown) {
                        sidebarWindow.acquiredFocus = true;
                        sidebarFocusDismissTimer.stop();
                    } else if (leftSidebar.shown
                            && sidebarWindow.acquiredFocus
                            && !leftSidebar.pointerInside) {
                        sidebarFocusDismissTimer.restart();
                    }
                }
            }

            LeftSidebar {
                id: leftSidebar

                outputName: (modelData?.name ?? "")
                width: sidebarWindow.sidebarWidth
                y: Appearance.px(5)
                height: Math.max(0,
                    parent.height - Appearance.px(10))
            }
        }
    }
}
