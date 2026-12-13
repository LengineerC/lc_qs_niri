pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.common
import qs.common.widgets
import qs.services
import "BarGeometry.js" as BarGeometry

Item {
    id: root

    property string outputName: ""
    property bool compactControls: false
    readonly property real groupSpacing: Appearance.spacingSmall
    readonly property real edgeMargin: Appearance.cornerSize
    readonly property real middleStart: edgeMargin + launcher.height + groupSpacing
    readonly property real middleEnd: bottomGroup.y - groupSpacing
    readonly property var middlePlacement: BarGeometry.fitMiddleSection(height,
        middleStart, middleEnd,
        middleContents.implicitHeight, ShellSettings.barCenterAlignment === "clock"
            ? verticalClock.y + verticalClock.height / 2 : middleContents.implicitHeight / 2)
    readonly property real textLineHeight: Appearance.px(14)
    readonly property real topMaximumHeight: middlePlacement.position - edgeMargin - groupSpacing
    readonly property int windowTextCapacity: Math.max(0, Math.floor(
        (topMaximumHeight - launcher.height - groupSpacing
            - (focusedWindowIcon.visible ? focusedWindowIcon.height + groupSpacing : 0)) / textLineHeight))
    property bool launcherExpanded: false
    readonly property Item launcherAnchor: launcher
    signal sidebarRequested
    property bool trayExpanded: false
    readonly property Item notificationAnchor: notificationModule
    property bool panelOpen: false
    readonly property Item calendarAnchor: verticalClock
    readonly property Item clipboardAnchor: clipboardModule
    readonly property var activeWindow: NiriService.activeWindowForOutput(outputName)
    signal popupRequested(Item target, string page)

    function closeContextMenu() { trayModule.closeContextMenu(); }
    function verticalText(value, limit) {
        const text = Array.from(String(value || ""));
        return text.length > limit
            ? text.slice(0, limit - 1).join("\n") + "\n…"
            : text.join("\n");
    }

    // Left/middle/right become top/middle/bottom. Each group scrolls only
    // when it cannot fit, so many pinned tray icons cannot displace the clock.
    Flickable {
        id: topGroup
        property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: topGroup; }
        y: root.edgeMargin
        width: parent.width
        height: Math.min(topContents.implicitHeight, root.topMaximumHeight)
        contentWidth: width
        contentHeight: topContents.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        Column {
            id: topContents
            width: parent.width
            spacing: root.groupSpacing
            LauncherButton {
                id: launcher
                anchors.horizontalCenter: parent.horizontalCenter
                width: Appearance.px(30)
                height: Appearance.px(30)
                active: root.launcherExpanded
                    || LeftSidebarService.shown && LeftSidebarService.targetOutputName === root.outputName
                onActivated: root.popupRequested(launcher, "launcher")
                onSidebarRequested: root.sidebarRequested()
            }

            Image {
                id: focusedWindowIcon
                anchors.horizontalCenter: parent.horizontalCenter
                width: Appearance.px(20)
                height: visible ? width : 0
                visible: ShellSettings.showActiveWindowIcon && source !== ""
                    && root.topMaximumHeight >= launcher.height + root.groupSpacing + width
                source: root.activeWindow?.iconSource ?? ""
                sourceSize.width: width
                sourceSize.height: height
                smooth: true
                opacity: ShellSettings.barFrostedGlass ? Appearance.monochromeAppIconOpacity : 1
                layer.enabled: ShellSettings.barFrostedGlass
                layer.effect: MultiEffect { saturation: -1; brightness: 0.12; contrast: 0.08 }
            }

            Row {
                visible: root.windowTextCapacity >= 2
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Appearance.px(2)
                BarLabel {
                    text: root.verticalText(root.activeWindow?.appId || I18n.tr("desktop"), root.windowTextCapacity)
                    color: Appearance.barSubtext
                    horizontalAlignment: Text.AlignHCenter
                    lineHeightMode: Text.FixedHeight
                    lineHeight: root.textLineHeight
                    font.pixelSize: Appearance.px(10)
                }
                BarLabel {
                    text: root.verticalText(root.activeWindow?.title || I18n.tr("noFocusedWindow"), root.windowTextCapacity)
                    color: Appearance.barLayer0Text
                    horizontalAlignment: Text.AlignHCenter
                    lineHeightMode: Text.FixedHeight
                    lineHeight: root.textLineHeight
                    font.pixelSize: Appearance.px(11)
                }
            }

        }
    }

    Flickable {
        id: middleGroup
        property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: middleGroup; }
        y: root.middlePlacement.position
        width: parent.width
        height: root.middlePlacement.extent
        contentWidth: width
        contentHeight: middleContents.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        Column {
            id: middleContents
            width: parent.width
            spacing: root.groupSpacing
            Item {
                width: parent.width
                height: workspaces.implicitWidth
                WorkspaceSwitcher {
                    id: workspaces
                    outputName: root.outputName
                    verticalPresentation: true
                    anchors.centerIn: parent
                    rotation: 90
                    width: implicitWidth
                    height: Appearance.barHeight
                }
            }
            WeatherModule {
                id: verticalWeather

                vertical: true
                onActivated: root.popupRequested(this, "weather")
            }
            TimeModule {
                id: verticalClock
                panelOpen: root.panelOpen
                vertical: true
                onActivated: root.popupRequested(this, "calendar")
            }
            MediaModule {
                vertical: true
                verticalTextLimit: {
                    const space = root.middleEnd - root.middleStart - workspaces.implicitWidth
                        - verticalWeather.height - verticalClock.height - 3 * root.groupSpacing;
                    return Math.max(0, Math.min(6,
                        Math.floor((space - Appearance.px(44)) / Appearance.px(16))));
                }
                visible: MediaService.available
                onActivated: root.popupRequested(this, "media")
            }
        }
    }

    Item {
        id: bottomGroup
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.edgeMargin
        width: parent.width
        height: BarGeometry.endSectionLength(root.height - 2 * root.edgeMargin,
            Math.min(bottomContents.implicitHeight + powerModule.height + root.groupSpacing,
                Math.max(powerModule.height, root.height * 0.45)),
            powerModule.height, launcher.height,
            workspaces.implicitWidth + verticalWeather.height
                + verticalClock.height + 2 * root.groupSpacing, root.groupSpacing)
        Flickable {
            id: bottomScroll
            property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: bottomScroll; }
            width: parent.width
            height: Math.max(0, parent.height - powerModule.height - root.groupSpacing)
            contentWidth: width
            contentHeight: bottomContents.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            Column {
                id: bottomContents
                width: parent.width
                spacing: root.groupSpacing
                TrayModule {
                    id: trayModule
                    vertical: true
                    anchors.horizontalCenter: parent.horizontalCenter
                    expanded: root.trayExpanded
                    onActivated: root.popupRequested(this, "tray")
                    onCloseRequested: root.popupRequested(this, "tray")
                }
                NotificationModule {
                    id: notificationModule
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: Appearance.px(30)
                    onActivated: root.popupRequested(this, "notifications")
                }
                ClipboardModule {
                    id: clipboardModule
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: Appearance.px(30)
                    onActivated: root.popupRequested(this, "clipboard")
                }
                MouseArea {
                    width: parent.width
                    height: Appearance.px(30)
                    hoverEnabled: true
                    onClicked: {
                        root.closeContextMenu();
                        SettingsLauncher.open();
                    }
                    AppText {
                        anchors.centerIn: parent
                        text: "󰒓"
                        color: Appearance.barLayer0Text
                        font.family: Appearance.iconFontFamily
                        font.pixelSize: Appearance.px(17)
                    }
                }
                PerformanceModule {
                    vertical: true
                    compact: root.compactControls
                    onActivated: root.popupRequested(this, "resources")
                }
                BatteryModule {
                    vertical: true
                    onActivated: root.popupRequested(this, "battery")
                }
                SystemModule {
                    vertical: true
                    onActivated: root.popupRequested(this, "system")
                }
            }
        }
        PowerModule {
            id: powerModule

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 0
            height: Appearance.px(30)
            onActivated: root.popupRequested(this, "power")
        }
    }
}
