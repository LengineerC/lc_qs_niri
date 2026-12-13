pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.common.widgets
import qs.services
import "BarGeometry.js" as BarGeometry

Item {
    id: root

    readonly property bool vertical: ShellSettings.barVertical
    readonly property string edge: ShellSettings.barPosition
    readonly property real surfaceWidth: vertical ? height : width
    readonly property real surfaceHeight: vertical ? width : height
    readonly property real surfaceRotation: edge === "bottom" ? 180 : edge === "left" ? -90 : edge === "right" ? 90 : 0
    readonly property real surfaceX: edge === "bottom" || edge === "right" ? width : 0
    readonly property real surfaceY: edge === "bottom" || edge === "left" ? height : 0
    readonly property real barX: edge === "right" ? width - Appearance.barHeight : 0
    readonly property real barY: edge === "bottom" ? height - Appearance.barHeight : 0
    implicitHeight: Appearance.barHeight
    readonly property Item barMask: barInputRegion
    readonly property Item leftCornerBlurBounds: leftConnectorBlurBounds
    readonly property Item leftCornerBlurCutout: leftConnectorBlurCutout
    readonly property Item rightCornerBlurBounds: rightConnectorBlurBounds
    readonly property Item rightCornerBlurCutout: rightConnectorBlurCutout
    readonly property Item popupMask: popup.popupMaskItem
    readonly property int popupRadius: popup.surfaceRadius
    readonly property bool barContainsMouse: barHover.hovered && (vertical ? barHover.point.position.x >= barX && barHover.point.position.x < barX + Appearance.barHeight : barHover.point.position.y >= barY && barHover.point.position.y < barY + Appearance.barHeight)
    readonly property bool popupShown: popup.shown
    readonly property bool popupContainsMouse: popup.pointerInside
    readonly property bool calendarPanelShown: popup.shown && popup.page === "calendar"
    readonly property bool clipboardPanelShown: popup.shown && popup.page === "clipboard"
    readonly property bool notificationPanelShown: popup.shown && popup.page === "notifications"
    readonly property bool sidebarShown: LeftSidebarService.shown && LeftSidebarService.targetOutputName === root.outputName
    readonly property bool hostWindowActive: Window.active
    readonly property var outputActiveWindow:
        NiriService.activeWindowForOutput(outputName)
    readonly property int edgeMargin: Appearance.cornerSize
    readonly property int connectorTop: Appearance.barHeight - Appearance.px(1)
    readonly property real groupSpacing: Appearance.spacingSmall
    readonly property real middleStart: edgeMargin + launcherControl.width + groupSpacing
    readonly property real middleEnd: rightArea.x - groupSpacing
    readonly property real middleCoreWidth: workspaceSwitcher.width + weatherModule.width
        + timeModule.width + 2 * groupSpacing
    readonly property real mediaCapacity: {
        const coreStart = ShellSettings.barCenterAlignment === "clock"
            ? BarGeometry.fitMiddleSection(width, middleStart, middleEnd,
                middleCoreWidth, middleSection.clockCenterInRow).position
            : middleStart;
        return Math.max(0, middleEnd - coreStart - middleCoreWidth - groupSpacing);
    }

    property real effectsOpacity: 1
    readonly property bool compactControls: vertical
        ? height <= Appearance.px(720) : width <= Appearance.px(1200)
    property string outputName: ""

    function closePopup() {
        popup.close();
    }

    function closeSidebar() {
        LeftSidebarService.close();
    }

    function closeOverlays() {
        popup.close();
        trayModule.closeContextMenu();
        verticalContent.closeContextMenu();
        LeftSidebarService.close();
    }

    function showPopup(target, pageName, weekly = false) {
        trayModule.closeContextMenu();
        verticalContent.closeContextMenu();
        LeftSidebarService.close();
        popup.showFor(target, pageName, weekly);
    }

    function openCalendarPanel() {
        if (!calendarPanelShown)
            showPopup(vertical ? verticalContent.calendarAnchor : timeModule, "calendar", true);
    }

    function openClipboardPanel() {
        if (clipboardPanelShown)
            return;
        showPopup(vertical ? verticalContent.clipboardAnchor : clipboardModule, "clipboard");
    }

    function handleNotificationPanelAction(action, targetOutputName) {
        const targetsThisBar = targetOutputName === root.outputName;

        if (action === "close" || !targetsThisBar) {
            if (root.notificationPanelShown)
                popup.close();
            return;
        }

        if (action === "toggle" && root.notificationPanelShown) {
            popup.close();
        } else {
            NotificationService.requestPanelFocusProxy(root.outputName, root.hostWindowActive);
            if (!root.notificationPanelShown)
                root.showPopup(root.vertical ? verticalContent.notificationAnchor : notificationModule, "notifications");
        }
    }

    function syncNotificationPanelVisibility() {
        NotificationService.updatePanelVisibility(root.outputName, root.notificationPanelShown);
    }

    function requestHostWindowFocus() {
        // A fast reopen can reuse the still-visible clipboard search field.
        if (!clipboardPanelShown && !calendarPanelShown)
            root.forceActiveFocus(Qt.MouseFocusReason);
        Window.window?.requestActivate();
    }

    onHostWindowActiveChanged: NotificationService.updatePanelHostFocus(root.outputName, root.notificationPanelShown && root.hostWindowActive)

    onNotificationPanelShownChanged: NotificationService.updatePanelHostFocus(root.outputName, root.notificationPanelShown && root.hostWindowActive)

    component BarText: AppText {
        color: Appearance.barLayer1Text
        verticalAlignment: Text.AlignVCenter
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.fontSize
        }
    }

    component BarIcon: AppText {
        color: Appearance.barSecondaryContainerText
        verticalAlignment: Text.AlignVCenter
        font {
            family: Appearance.iconFontFamily
            weight: Font.Normal
            pixelSize: Appearance.fontSize + Appearance.px(3)
        }
    }

    // A full-height root is required for pointer delivery to the popup, while
    // this smaller item keeps the layer-shell input region limited to the bar.
    Item {
        id: barInputRegion

        x: root.barX
        y: root.barY
        width: root.vertical ? Appearance.barHeight : root.width
        height: root.vertical ? root.height : Appearance.barHeight
    }

    Item {
        x: root.surfaceX
        y: root.surfaceY
        width: root.surfaceWidth
        height: root.surfaceHeight
        rotation: root.surfaceRotation
        transformOrigin: Item.TopLeft

        // Geometry used to construct the two concave connector blur regions.
        // These items never receive input or draw pixels.
        Item {
            id: leftConnectorBlurBounds

            x: 0
            y: root.connectorTop
            width: Appearance.cornerSize
            height: Appearance.cornerSize
        }

        Item {
            id: leftConnectorBlurCutout

            x: 0
            y: root.connectorTop
            width: Appearance.cornerSize * 2
            height: Appearance.cornerSize * 2
        }

        Item {
            id: rightConnectorBlurBounds

            x: root.surfaceWidth - Appearance.cornerSize
            y: root.connectorTop
            width: Appearance.cornerSize
            height: Appearance.cornerSize
        }

        Item {
            id: rightConnectorBlurCutout

            x: root.surfaceWidth - Appearance.cornerSize * 2
            y: root.connectorTop
            width: Appearance.cornerSize * 2
            height: Appearance.cornerSize * 2
        }

    }

    // This handler belongs to the common ancestor of every bar control, so
    // child MouseAreas cannot hide hover events from it. Limit the result to
    // the visual bar because this root also contains the popup area.
    HoverHandler {
        id: barHover
    }

    // 手动添加底色层，修复离屏纹理边缘采样导致bar未贴合屏幕
    Rectangle {
        id: solidBarBackground

        z: -3

        x: root.barX
        y: root.barY
        width: root.vertical ? Appearance.barHeight : root.width
        height: root.vertical ? root.height : Appearance.barHeight

        // The Blob surface below is sufficient in glass mode. Keeping this
        // fallback visible would stack two tints and make the bar opaque.
        color: Appearance.barSurfaceBaseColor
        opacity: !ShellSettings.barFrostedGlass ? 1
            : blobSurface.status === Loader.Ready ? 0 : Appearance.barGlassTintOpacity

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.fastDuration
            }
        }
    }

    Item {
        id: shadowSurface

        z: -2
        // Reuse one shadow texture during the large monitor reveal. The blob
        // itself still follows the animated bounds. Release the space on close.
        readonly property real surfaceDepth: Math.max(
            popup.shadowDepth,
            ShellSettings.barCornersEnabled ? Appearance.cornerSize : 0)
        readonly property int shadowPadding: ShellSettings.shadowEnabled
            ? Math.ceil((ShellSettings.shadowBlurRadius
                + Math.abs(ShellSettings.shadowOffsetY) + 4) * Appearance.scale) : 0
        readonly property real normalExtent: Math.min(root.vertical ? root.width : root.height,
            Appearance.barHeight + surfaceDepth + shadowPadding)
        x: root.edge === "right" ? root.width - normalExtent : 0
        y: root.edge === "bottom" ? root.height - normalExtent : 0
        width: root.vertical ? normalExtent : root.width
        height: root.vertical ? root.height : normalExtent
        // Apply opacity to the rendered Blob layer itself. The native Blob
        // material does not otherwise give us a separate tint-opacity stage.
        opacity: ShellSettings.barFrostedGlass ? Appearance.barGlassTintOpacity : 1
        // Cast one shadow from the union of the bar, connectors and popup.
        layer.enabled: ShellSettings.shadowEnabled && root.effectsOpacity > 0.001
        layer.effect: MultiEffect {
            shadowEnabled: ShellSettings.shadowEnabled
            shadowBlur: 1
            blurMax: Math.max(1, Math.round(ShellSettings.shadowBlurRadius * Appearance.scale))
            shadowColor: Appearance.withAlpha(Appearance.barShadow, ShellSettings.shadowOpacity * Math.max(0, Math.min(1, root.effectsOpacity)))
            shadowHorizontalOffset: root.vertical
                ? Math.round(ShellSettings.shadowOffsetY * Appearance.scale) * (root.edge === "left" ? 1 : -1) : 0
            shadowVerticalOffset: root.vertical ? 0
                : Math.round(ShellSettings.shadowOffsetY * Appearance.scale) * (root.edge === "bottom" ? -1 : 1)
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Appearance.fastDuration
            }
        }

        Loader {
            id: blobSurface

            anchors.fill: parent
            // Native plugins need a real file URL, not Quickshell's qs: VFS.
            // Encode each segment so spaces, # and non-ASCII paths also work.
            source: "file://" + Quickshell.shellPath(
                "native/caelestia-blobs/BarBlobSurface.qml")
                .split("/").map(encodeURIComponent).join("/")
            asynchronous: false

            readonly property color surfaceColor: Appearance.barSurfaceBaseColor
            readonly property real smoothing: Appearance.px(20)
            readonly property string edge: root.edge
            readonly property real barX: root.barX - shadowSurface.x
            readonly property real barY: root.barY - shadowSurface.y
            readonly property real barWidth: root.vertical ? Appearance.barHeight : root.width
            readonly property real barHeight: root.vertical ? root.height : Appearance.barHeight
            readonly property bool popupVisible: popup.revealProgress > 0
            readonly property real popupX: popup.x - shadowSurface.x
            readonly property real popupY: popup.y - shadowSurface.y
            readonly property real popupWidth: popup.width
            readonly property real popupHeight: popup.height
            readonly property real popupRadius: popup.surfaceRadius
            readonly property real overlapHeight: popup.centered ? 0 : ShellSettings.barFrostedGlass
                ? Appearance.px(2) : (root.vertical ? popup.width : popup.height) * 0.2

            Connections {
                target: blobSurface.item
                function onBackgroundClicked() { root.closeOverlays(); }
            }
        }

        Item {
            visible: ShellSettings.barCornersEnabled
            x: root.surfaceX - shadowSurface.x
            y: root.surfaceY - shadowSurface.y
            width: root.surfaceWidth
            height: root.surfaceHeight
            rotation: root.surfaceRotation
            transformOrigin: Item.TopLeft

            RoundCorner {
                x: 0
                y: root.connectorTop
                implicitSize: Appearance.cornerSize
                layerEnabled: false
                color: Appearance.barSurfaceBaseColor
                corner: RoundCorner.CornerEnum.TopLeft
            }

            RoundCorner {
                x: parent.width - width
                y: root.connectorTop
                implicitSize: Appearance.cornerSize
                layerEnabled: false
                color: Appearance.barSurfaceBaseColor
                corner: RoundCorner.CornerEnum.TopRight
            }
        }
    }

    Item {
        id: leftArea
        visible: !root.vertical
        y: root.barY
        anchors {
            left: parent.left
            right: middleViewport.left
        }
        height: Appearance.barHeight

        LauncherButton {
            id: launcherControl
            x: root.edgeMargin
            width: Appearance.px(30)
            height: parent.height
            active: popup.shown && popup.anchorItem === launcherControl || root.sidebarShown
            onActivated: root.showPopup(launcherControl, "launcher")
            onSidebarRequested: {
                popup.close();
                LeftSidebarService.toggleOnOutput(root.outputName);
            }
        }

        Row {
            id: focusedWindowInfo

            visible: width >= Appearance.px(110)
            height: parent.height
            spacing: Appearance.spacingSmall
            anchors {
                left: launcherControl.right
                leftMargin: Appearance.px(10)
                right: parent.right
                rightMargin: Appearance.px(10)
            }

            Image {
                id: focusedWindowIcon

                width: visible ? Appearance.px(20) : 0
                height: Appearance.px(20)
                anchors.verticalCenter: parent.verticalCenter
                source: root.outputActiveWindow?.iconSource ?? ""
                sourceSize.width: Appearance.px(20)
                sourceSize.height: Appearance.px(20)
                smooth: true
                visible: ShellSettings.showActiveWindowIcon && source !== ""
                opacity: ShellSettings.barFrostedGlass ? Appearance.monochromeAppIconOpacity : 1
                layer.enabled: ShellSettings.barFrostedGlass
                layer.effect: MultiEffect {
                    saturation: -1
                    brightness: 0.12
                    contrast: 0.08
                }
            }

            Column {
                width: Math.min(400, Math.max(0, focusedWindowInfo.width - (focusedWindowIcon.visible ? focusedWindowIcon.width + focusedWindowInfo.spacing : 0)))
                anchors {
                    verticalCenter: parent.verticalCenter
                }
                spacing: -Appearance.px(2)

                BarLabel {
                    width: parent.width
                    text: root.outputActiveWindow?.appId
                        || I18n.tr("desktop")
                    color: Appearance.barSubtext
                    elide: Text.ElideRight
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                    }
                }

                BarLabel {
                    width: parent.width
                    text: root.outputActiveWindow?.title
                        || I18n.tr("noFocusedWindow")
                    color: Appearance.barLayer0Text
                    elide: Text.ElideRight
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.fontSize
                    }
                }
            }
        }
    }

    Flickable {
        id: middleViewport
        visible: !root.vertical
        y: root.barY
        readonly property var placement: BarGeometry.fitMiddleSection(root.width,
            root.middleStart, root.middleEnd, middleSection.implicitWidth,
            ShellSettings.barCenterAlignment === "clock" ? middleSection.clockCenterInRow
                : middleSection.implicitWidth / 2)
        x: placement.position
        width: placement.extent
        height: Appearance.barHeight
        contentWidth: middleSection.implicitWidth
        contentHeight: height
        clip: true
        interactive: contentWidth > width
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick
        property ScrollWheelHandler scrollWheel: ScrollWheelHandler {
            flickable: middleViewport
            horizontal: true
        }

        Row {
            id: middleSection
            readonly property real clockCenterInRow: workspaceSwitcher.width
                + weatherModule.width + 2 * spacing + timeModule.width / 2
            height: Appearance.barHeight
            spacing: root.groupSpacing

            WorkspaceSwitcher {
                id: workspaceSwitcher

                anchors.verticalCenter: parent.verticalCenter
                outputName: root.outputName
            }

            WeatherModule {
                id: weatherModule

                anchors.verticalCenter: parent.verticalCenter
                onActivated: root.showPopup(weatherModule, "weather")
            }

            TimeModule {
                id: timeModule
                panelOpen: root.popupShown

                showDate: root.middleEnd - root.middleStart >= workspaceSwitcher.width
                    + weatherModule.width + horizontalClockWidth + horizontalDateWidth
                    + 2 * root.groupSpacing
                anchors.verticalCenter: parent.verticalCenter
                onActivated: root.showPopup(timeModule, "calendar")
            }

            MediaModule {
                id: mediaModule

                width: Math.max(minimumHorizontalWidth, Math.min(implicitWidth, root.mediaCapacity))
                compact: root.compactControls
                visible: MediaService.available || root.mediaCapacity >= minimumHorizontalWidth
                showTrackText: root.mediaCapacity >= minimumHorizontalWidth + Appearance.px(40)
                anchors.verticalCenter: parent.verticalCenter
                onActivated: root.showPopup(mediaModule, "media")
            }
        }
    }

    Item {
        id: rightArea

        visible: !root.vertical
        x: root.width - root.edgeMargin - width
        y: root.barY
        width: BarGeometry.endSectionLength(
            root.width - 2 * root.edgeMargin,
            rightControls.implicitWidth + powerModule.width + root.groupSpacing,
            powerModule.width, launcherControl.width,
            workspaceSwitcher.width + weatherModule.width
                + timeModule.horizontalClockWidth + 2 * root.groupSpacing,
            root.groupSpacing)
        height: Appearance.barHeight

        Flickable {
            id: rightViewport

            anchors {
                left: parent.left
                right: powerModule.left
                rightMargin: Math.min(root.groupSpacing, Math.max(0, rightArea.width - powerModule.width))
            }
            height: parent.height
            contentWidth: rightControls.implicitWidth
            contentHeight: height
            clip: true
            interactive: contentWidth > width
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.HorizontalFlick
            property ScrollWheelHandler scrollWheel: ScrollWheelHandler {
                flickable: rightViewport
                horizontal: true
            }

            Row {
                id: rightControls

                height: rightViewport.height
                spacing: root.groupSpacing

                TrayModule {
                    id: trayModule

                    expanded: popup.shown && popup.anchorItem === trayModule && popup.page === "tray"
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: root.showPopup(trayModule, "tray")
                    onCloseRequested: popup.close()
                }

                NotificationModule {
                    id: notificationModule

                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: root.showPopup(notificationModule, "notifications")
                }

                ClipboardModule {
                    id: clipboardModule

                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: root.showPopup(clipboardModule, "clipboard")
                }

                MouseArea {
                    id: settingsControl

                    anchors.verticalCenter: parent.verticalCenter
                    width: Appearance.px(30)
                    height: parent.height
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        trayModule.closeContextMenu();
                        verticalContent.closeContextMenu();
                        SettingsLauncher.open();
                    }

                    Rectangle {
                        width: Appearance.px(30)
                        height: Appearance.px(30)
                        anchors.verticalCenter: parent.verticalCenter
                        radius: Appearance.fullRadius
                        color: settingsControl.containsMouse ? Appearance.barLayer1Hover : Appearance.withAlpha(Appearance.barLayer1Hover, 0)
                        scale: settingsControl.pressed ? 0.88 : 1

                        AppText {
                            anchors.centerIn: parent
                            text: "󰒓"
                            color: Appearance.barLayer0Text
                            font {
                                family: Appearance.iconFontFamily
                                weight: Font.Normal
                                pixelSize: Appearance.px(17)
                            }
                        }

                        Behavior on color {
                            enabled: !Theme.paletteTransitionRunning
                            ColorAnimation {
                                duration: Appearance.fastDuration
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: Appearance.fastDuration
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                PerformanceModule {
                    id: performanceModule

                    compact: root.compactControls
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: root.showPopup(performanceModule, "resources")
                }

                BatteryModule {
                    id: batteryModule

                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: root.showPopup(batteryModule, "battery")
                }

                SystemModule {
                    id: systemModule

                    compact: root.compactControls
                    anchors.verticalCenter: parent.verticalCenter
                    onActivated: root.showPopup(systemModule, "system")
                }
            }
        }

        PowerModule {
            id: powerModule

            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            onActivated: root.showPopup(powerModule, "power")
        }
    }

    Connections {
        target: NotificationService

        function onPanelActionRequested(action, outputName) {
            root.handleNotificationPanelAction(action, outputName);
        }
    }

    VerticalBarContent {
        id: verticalContent
        visible: root.vertical
        x: root.barX
        width: Appearance.barHeight
        height: root.height
        outputName: root.outputName
        compactControls: root.compactControls
        panelOpen: root.popupShown
        launcherExpanded: popup.shown && popup.anchorItem === verticalContent.launcherAnchor
        trayExpanded: popup.shown && popup.page === "tray"
        onPopupRequested: (target, page) => root.showPopup(target, page)
        onSidebarRequested: {
            popup.close();
            LeftSidebarService.toggleOnOutput(root.outputName);
        }
    }

    Connections {
        target: ShellSettings
        function onBarPositionChanged() { root.closeOverlays(); }
    }

    StyledPopup {
        id: popup
        z: 10
        outputName: root.outputName
        blobAvailable: blobSurface.status === Loader.Ready
        deformMatrix: blobSurface.item?.deformMatrix ?? Qt.matrix4x4()
    }

    Connections {
        target: popup

        function onShownChanged() {
            root.syncNotificationPanelVisibility();
        }

        function onPageChanged() {
            root.syncNotificationPanelVisibility();
        }
    }
}
