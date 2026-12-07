pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common
import qs.common.widgets
import qs.services
import "DockMath.js" as DockMath

Scope {
    id: root

    readonly property bool vertical: ShellSettings.dockPosition === "left"
        || ShellSettings.dockPosition === "right"
    readonly property int iconSize: Appearance.px(ShellSettings.dockIconSize)
    readonly property int crossPadding: Appearance.px(9)
    readonly property int mainPadding: Appearance.px(11)
    readonly property int itemSpacing: Appearance.px(10)
    // Niri already stacks exclusive zones for same-edge layer surfaces, so
    // the capsule must not add a second bar-height offset of its own.
    readonly property int capsuleThickness: iconSize + crossPadding * 2
    // Keep the layer surface larger than the capsule so hover scaling and
    // tooltips are not clipped. Only the capsule is interactive/blurred.
    readonly property int magnificationBleed:
        ShellSettings.dockMagnificationEnabled
            ? Math.max(Appearance.px(2), Math.ceil(
                ((iconSize + crossPadding)
                    * ShellSettings.dockMagnification
                    - capsuleThickness) / 2) + Appearance.px(1))
            : Appearance.px(2)
    readonly property int innerMargin: vertical
        ? Appearance.px(104) : Appearance.px(38)
    readonly property int contentLength: Math.max(
        iconSize + mainPadding * 2,
        DockService.itemCount * iconSize
            + Math.max(0, DockService.itemCount - 1) * itemSpacing
            + mainPadding * 2)
    readonly property int windowThickness: capsuleThickness + innerMargin
        + magnificationBleed
    property var activeMenu: null

    component DockIcon: Item {
        id: icon

        required property var item
        required property int index
        required property int hoveredIndex

        readonly property int windowCount: item.windows.length
        readonly property bool running: windowCount > 0
        readonly property bool active: DockMath.isActive(item,
            DockService.focusedWindowId)
        readonly property bool pinned: DockService.isPinned(item)
        readonly property string iconSource: {
            const source = item.entry.icon || "";
            return source.startsWith("/") ? "file://" + source
                : Quickshell.iconPath(source || "application-x-executable",
                    "application-x-executable");
        }
        readonly property real screenX: dockWindow.windowX
            + icon.mapToItem(dockWindow.contentItem, 0, 0).x
        readonly property real screenY: dockWindow.windowY
            + icon.mapToItem(dockWindow.contentItem, 0, 0).y
        readonly property real iconScale:
            ShellSettings.dockMagnificationEnabled
                ? DockMath.scaleFor(index, hoveredIndex, 1,
                    ShellSettings.dockMagnification) : 1

        width: root.iconSize
        height: root.iconSize
        z: contextMenu.visible ? 1000 + index : index
        scale: active ? 1.04 : 1
        opacity: running || pinned ? 1 : 0.9

        Item {
            id: visual

            width: root.iconSize
            height: root.iconSize
            anchors.centerIn: parent
            scale: icon.iconScale

            Behavior on scale {
                NumberAnimation {
                    duration: Appearance.fastDuration
                    easing.type: Easing.OutCubic
                }
            }

            Rectangle {
                id: hoverPlate

                anchors.centerIn: parent
                width: root.iconSize + root.crossPadding
                height: width
                radius: Appearance.px(13)
                color: mouse.containsMouse
                    ? Appearance.withAlpha(Appearance.primary, 0.16)
                    : active ? Appearance.withAlpha(Appearance.primary, 0.09)
                    : "transparent"
                border.width: active ? 1 : 0
                border.color: Appearance.withAlpha(Appearance.primary, 0.42)
            }

            IconImage {
                id: appIcon

                anchors.centerIn: parent
                implicitWidth: root.iconSize
                implicitHeight: root.iconSize
                source: icon.iconSource
                asynchronous: true
                smooth: true
                opacity: ShellSettings.monochromeAppIconsActive
                    ? Appearance.monochromeAppIconOpacity : 1
                layer.enabled: ShellSettings.shadowEnabled
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowBlur: 0.65
                    blurMax: Appearance.px(14)
                    shadowColor: Appearance.withAlpha(Appearance.shadow,
                        Math.min(0.42, ShellSettings.shadowOpacity * 0.55))
                    shadowVerticalOffset: Appearance.px(3)
                    saturation: ShellSettings.monochromeAppIconsActive
                        ? -1 : 0
                }
            }

            Rectangle {
                visible: icon.running
                width: icon.active ? Appearance.px(13) : Appearance.px(5)
                height: Appearance.px(3)
                radius: height / 2
                color: icon.active ? Appearance.primary : Appearance.subtext
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: -root.crossPadding * 0.35
                }

                Behavior on width {
                    NumberAnimation {
                        duration: Appearance.fastDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Rectangle {
                id: windowBadge

                readonly property int count: icon.windowCount
                readonly property int badgeSize: Appearance.px(18)

                visible: count > 1
                width: badgeSize
                height: badgeSize
                radius: width / 2
                color: Appearance.primaryContainer
                border.width: 1
                border.color: ShellSettings.barFrostedGlass
                    ? Appearance.barGlassBaseColor : Appearance.layer2
                anchors {
                    top: parent.top
                    right: parent.right
                    topMargin: -Appearance.px(5)
                    rightMargin: -Appearance.px(5)
                }

                AppText {
                    anchors.centerIn: parent
                    text: windowBadge.count > 9 ? "9+"
                        : String(windowBadge.count)
                    color: Appearance.primaryContainerText
                    font {
                        family: Appearance.monospaceFontFamily
                        weight: Font.DemiBold
                        pixelSize: Math.max(Appearance.px(9),
                            Math.round(root.iconSize * 0.22))
                    }
                }
            }
        }

        MouseArea {
            id: mouse

            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            hoverEnabled: true
            cursorShape: dragging ? Qt.ClosedHandCursor
                : Qt.PointingHandCursor

            property bool dragging: false
            property bool suppressClick: false
            property bool holdReady: false
            property real pressX: 0
            property real pressY: 0

            onClicked: event => {
                if (suppressClick) {
                    suppressClick = false;
                    return;
                }
                if (event.button === Qt.RightButton) {
                    if (contextMenu.visible) {
                        contextMenu.closeMenu();
                    } else {
                        if (root.activeMenu && root.activeMenu !== contextMenu)
                            root.activeMenu.closeMenu();
                        root.activeMenu = contextMenu;
                        contextMenu.openFor(dockWindow.modelData,
                            icon.screenX, icon.screenY,
                            icon.width, icon.height);
                    }
                    return;
                }
                if (event.button === Qt.MiddleButton) {
                    DockService.close(icon.item);
                    return;
                }
                if (!dragging)
                    DockService.launch(icon.item);
            }
            onPressed: event => {
                pressX = event.x;
                pressY = event.y;
                dragging = false;
                suppressClick = false;
                holdReady = false;
                if (event.button === Qt.LeftButton)
                    holdTimer.restart();
            }
            onPositionChanged: event => {
                if (pressed && icon.pinned && holdReady
                        && (Math.abs(event.x - pressX) > Appearance.px(6)
                            || Math.abs(event.y - pressY) > Appearance.px(6))) {
                    dragging = true;
                }
                if (dragging) {
                    const position = root.vertical
                        ? icon.y + event.y : icon.x + event.x;
                    dockWindow.dragIndex = DockMath.itemIndexAt(position,
                        root.iconSize, root.itemSpacing,
                        DockService.pinnedItemCount);
                }
            }
            onReleased: {
                holdTimer.stop();
                if (dragging) {
                    suppressClick = true;
                    if (dockWindow.dragIndex >= 0)
                        DockService.reorder(icon.index, dockWindow.dragIndex);
                }
                dragging = false;
                holdReady = false;
                dockWindow.dragIndex = -1;
            }
            onCanceled: {
                holdTimer.stop();
                dragging = false;
                suppressClick = false;
                holdReady = false;
                dockWindow.dragIndex = -1;
            }

            Timer {
                id: holdTimer
                interval: 300
                onTriggered: {
                    if (mouse.pressed && icon.pinned)
                        mouse.holdReady = true;
                }
            }

            StyledToolTip {
                visible: mouse.containsMouse && !mouse.pressed
                    && !contextMenu.visible
                text: icon.item.entry.name || icon.item.entry.id
                showBelow: ShellSettings.dockPosition === "top"
                x: root.vertical
                    ? (ShellSettings.dockPosition === "left"
                        ? mouse.width + Appearance.px(6)
                        : -width - Appearance.px(6))
                    : Math.round((mouse.width - width) / 2)
                y: root.vertical
                    ? Math.round((mouse.height - height) / 2)
                    : (ShellSettings.dockPosition === "top"
                        ? mouse.height + Appearance.px(5)
                        : -height - Appearance.px(5))
            }
        }

        DockMenu {
            id: contextMenu
            dockItem: icon.item
            onDismissed: {
                if (root.activeMenu === contextMenu)
                    root.activeMenu = null;
            }
        }
    }

    Variants {
        model: Quickshell.screens.filter(screen => screen && screen.name)

        PanelWindow {
            id: dockWindow

            required property ShellScreen modelData
            property int hoveredIndex: -1
            property int dragIndex: -1
            readonly property bool shown: ShellSettings.dockEnabled
            readonly property int barTop: ShellSettings.barPosition === "top"
                ? Appearance.barHeight : 0
            readonly property int barBottom:
                ShellSettings.barPosition === "bottom"
                    ? Appearance.barHeight : 0
            readonly property int barLeft: ShellSettings.barPosition === "left"
                ? Appearance.barHeight : 0
            readonly property int barRight:
                ShellSettings.barPosition === "right"
                    ? Appearance.barHeight : 0
            readonly property real screenWidth: modelData?.width ?? 0
            readonly property real screenHeight: modelData?.height ?? 0
            readonly property int usableWidth: Math.max(1,
                screenWidth - barLeft - barRight)
            readonly property int usableHeight: Math.max(1,
                screenHeight - barTop - barBottom)
            // Layer-local -> screen coordinates for the context menu.
            readonly property real windowX: root.vertical
                ? (ShellSettings.dockPosition === "left"
                    ? barLeft : screenWidth - barRight - width)
                : barLeft + (usableWidth - width) / 2
            readonly property real windowY: root.vertical
                ? barTop + (usableHeight - height) / 2
                : (ShellSettings.dockPosition === "top"
                    ? barTop : screenHeight - barBottom - height)
            // The layer surface spans the available edge so the capsule can
            // sit at the true center of the display.
            readonly property int capsuleX: root.vertical
                ? (ShellSettings.dockPosition === "left"
                    ? root.magnificationBleed : root.innerMargin)
                : Math.round((width - root.contentLength) / 2)
            readonly property int capsuleY: root.vertical
                ? Math.round((height - root.contentLength) / 2)
                : (ShellSettings.dockPosition === "top"
                    ? root.magnificationBleed : root.innerMargin)

            screen: modelData
            visible: ShellSettings.dockEnabled && !!modelData?.name
            color: "transparent"
            implicitWidth: Math.max(1, root.vertical
                ? root.windowThickness : usableWidth)
            implicitHeight: Math.max(1, root.vertical
                ? usableHeight : root.windowThickness)
            // The reserved zone follows the visible capsule, not the extra
            // tooltip/zoom margin inside the layer surface.
            exclusiveZone: shown ? root.capsuleThickness : 0
            exclusionMode: ExclusionMode.Normal

            anchors {
                top: ShellSettings.dockPosition !== "bottom"
                bottom: ShellSettings.dockPosition !== "top"
                left: ShellSettings.dockPosition !== "right"
                right: ShellSettings.dockPosition !== "left"
            }

            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "quickshell:dock"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            BackgroundEffect.blurRegion: Region {
                Region {
                    x: dockWindow.capsuleX
                    y: dockWindow.capsuleY
                    width: root.vertical
                        ? root.capsuleThickness : root.contentLength
                    height: root.vertical
                        ? root.contentLength : root.capsuleThickness
                    radius: Appearance.px(17)
                }
            }

            mask: Region {
                Region {
                    x: dockWindow.capsuleX
                    y: dockWindow.capsuleY
                    width: root.vertical
                        ? root.capsuleThickness : root.contentLength
                    height: root.vertical
                        ? root.contentLength : root.capsuleThickness
                    radius: Appearance.px(17)
                }
            }

            Item {
                id: surface

                anchors.fill: parent

                Rectangle {
                    id: capsule

                    x: dockWindow.capsuleX
                    y: dockWindow.capsuleY
                    width: root.vertical
                        ? root.capsuleThickness : root.contentLength
                    height: root.vertical
                        ? root.contentLength : root.capsuleThickness
                    radius: Appearance.px(17)
                    color: Appearance.withAlpha(
                        ShellSettings.barFrostedGlass
                            ? Appearance.barGlassBaseColor
                            : Appearance.layer2,
                        ShellSettings.barFrostedGlass ? 0.62 : 0.94)
                    border.width: 1
                    border.color: Appearance.withAlpha(Appearance.outline, 0.7)
                    layer.enabled: ShellSettings.shadowEnabled
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowBlur: 0.8
                        blurMax: Math.max(8, Math.round(
                            ShellSettings.shadowBlurRadius * Appearance.scale))
                        shadowColor: Appearance.withAlpha(Appearance.shadow,
                            Math.min(0.45, ShellSettings.shadowOpacity))
                        shadowVerticalOffset: Math.round(
                            ShellSettings.shadowOffsetY * Appearance.scale)
                    }
                }

                Item {
                    id: itemArea

                    x: dockWindow.capsuleX
                        + (root.vertical ? 0 : root.mainPadding)
                    y: dockWindow.capsuleY
                        + (root.vertical ? root.mainPadding : 0)
                    width: root.vertical ? root.capsuleThickness
                        : root.contentLength - root.mainPadding * 2
                    height: root.vertical
                        ? root.contentLength - root.mainPadding * 2
                        : root.capsuleThickness

                    Row {
                        anchors.centerIn: parent
                        visible: !root.vertical
                        spacing: root.itemSpacing

                        Repeater {
                            model: DockService.items

                            delegate: DockIcon {
                                required property var modelData

                                item: modelData
                                hoveredIndex: dockWindow.hoveredIndex
                            }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        visible: root.vertical
                        spacing: root.itemSpacing

                        Repeater {
                            model: DockService.items

                            delegate: DockIcon {
                                required property var modelData

                                item: modelData
                                hoveredIndex: dockWindow.hoveredIndex
                            }
                        }
                    }

                    HoverHandler {
                        onPointChanged: {
                            const position = root.vertical
                                ? point.position.y : point.position.x;
                            dockWindow.hoveredIndex = DockMath.itemIndexAt(
                                position, root.iconSize, root.itemSpacing,
                                DockService.itemCount);
                        }
                        onHoveredChanged: {
                            if (!hovered)
                                dockWindow.hoveredIndex = -1;
                        }
                    }
                }
            }
        }
    }
}
