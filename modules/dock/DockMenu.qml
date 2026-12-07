pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.common.widgets
import qs.services

PanelWindow {
    id: root

    property var dockItem: null
    property ShellScreen targetScreen: null
    property real anchorScreenX: 0
    property real anchorScreenY: 0
    property real anchorScreenWidth: 0
    property real anchorScreenHeight: 0
    property bool presented: false

    readonly property bool vertical: ShellSettings.dockPosition === "left"
        || ShellSettings.dockPosition === "right"
    readonly property bool pinned: DockService.isPinned(dockItem)
    readonly property int contentWidth: Appearance.px(232)
    readonly property int edgeGap: Appearance.px(8)
    readonly property int screenMargin: Appearance.px(8)
    readonly property int menuHeight: menuColumn.implicitHeight
        + Appearance.px(12)
    readonly property real cardX: {
        if (!targetScreen)
            return screenMargin;
        const available = Math.max(screenMargin,
            targetScreen.width - contentWidth - screenMargin);
        let x = anchorScreenX + anchorScreenWidth / 2 - contentWidth / 2;
        if (ShellSettings.dockPosition === "left")
            x = anchorScreenX + anchorScreenWidth + edgeGap;
        else if (ShellSettings.dockPosition === "right")
            x = anchorScreenX - contentWidth - edgeGap;
        return Math.max(screenMargin, Math.min(available, x));
    }
    readonly property real cardY: {
        if (!targetScreen)
            return screenMargin;
        const available = Math.max(screenMargin,
            targetScreen.height - menuHeight - screenMargin);
        let y = anchorScreenY + anchorScreenHeight / 2 - menuHeight / 2;
        if (ShellSettings.dockPosition === "bottom")
            y = anchorScreenY - menuHeight - edgeGap;
        else if (ShellSettings.dockPosition === "top")
            y = anchorScreenY + anchorScreenHeight + edgeGap;
        return Math.max(screenMargin, Math.min(available, y));
    }

    signal dismissed

    screen: targetScreen
    visible: false
    color: "transparent"
    exclusiveZone: -1
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:dock-menu"
    WlrLayershell.keyboardFocus: visible
        ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function openFor(screen, x, y, width, height) {
        targetScreen = screen;
        anchorScreenX = x;
        anchorScreenY = y;
        anchorScreenWidth = width;
        anchorScreenHeight = height;
        presented = false;
        visible = true;
        Qt.callLater(() => {
            root.presented = true;
            menuFocus.forceActiveFocus();
        });
    }

    function closeMenu() {
        if (!visible)
            return;
        presented = false;
        visible = false;
        root.dismissed();
    }

    component MenuButton: Rectangle {
        id: button

        required property string glyph
        required property string label
        signal activated

        Layout.fillWidth: true
        implicitHeight: Appearance.px(38)
        radius: Appearance.px(9)
        color: buttonMouse.containsMouse
            ? Appearance.primaryContainer : "transparent"

        RowLayout {
            anchors {
                fill: parent
                leftMargin: Appearance.px(10)
                rightMargin: Appearance.px(10)
            }
            spacing: Appearance.spacingSmall

            AppText {
                text: button.glyph
                color: buttonMouse.containsMouse
                    ? Appearance.primaryContainerText : Appearance.primary
                font {
                    family: Appearance.iconFontFamily
                    weight: Font.Normal
                    pixelSize: Appearance.px(16)
                }
            }

            AppText {
                Layout.fillWidth: true
                text: button.label
                color: buttonMouse.containsMouse
                    ? Appearance.primaryContainerText : Appearance.layer0Text
                elide: Text.ElideRight
                font {
                    family: Appearance.fontFamily
                    pixelSize: Appearance.fontSize
                }
            }
        }

        MouseArea {
            id: buttonMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.activated()
        }

        Behavior on color {
            ColorAnimation { duration: Appearance.fastDuration }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closeMenu()
    }

    FocusScope {
        id: menuFocus

        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: event => {
            root.closeMenu();
            event.accepted = true;
        }

        Rectangle {
            id: menuCard

            x: root.cardX
            y: root.cardY + (root.presented ? 0 : -Appearance.px(5))
            width: root.contentWidth
            height: root.menuHeight
            radius: Appearance.px(14)
            color: ShellSettings.barFrostedGlass
                ? Appearance.withAlpha(Appearance.barGlassBaseColor, 0.76)
                : Appearance.layer2
            border.width: 1
            border.color: Appearance.outline
            opacity: root.presented ? 1 : 0
            scale: root.presented ? 1 : 0.96
            transformOrigin: Item.Top

            layer.enabled: ShellSettings.shadowEnabled
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowBlur: 1.1
                blurMax: Math.max(8, Math.round(
                    ShellSettings.shadowBlurRadius * Appearance.scale * 0.5))
                shadowColor: Appearance.withAlpha(Appearance.shadow,
                    Math.min(0.42, ShellSettings.shadowOpacity * 0.8))
                shadowVerticalOffset: Math.round(
                    ShellSettings.shadowOffsetY * Appearance.scale * 0.5)
            }

            // Consume clicks on the card so they do not reach the dismiss
            // surface behind it.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                    | Qt.MiddleButton
            }

            ColumnLayout {
                id: menuColumn

                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: Appearance.px(6)
                }
                spacing: Appearance.px(1)

                MenuButton {
                    glyph: root.pinned ? "󰌌" : "󰐃"
                    label: I18n.tr(root.pinned ? "dockUnpin" : "dockPin")
                    visible: !!root.dockItem && !root.dockItem.entry?.missing
                    height: visible ? implicitHeight : 0
                    onActivated: {
                        root.closeMenu();
                        DockService.togglePinned(root.dockItem);
                    }
                }

                MenuButton {
                    glyph: "󰅖"
                    label: I18n.tr("dockCloseWindow")
                    visible: !!root.dockItem
                        && root.dockItem.windows?.length > 0
                    height: visible ? implicitHeight : 0
                    onActivated: {
                        root.closeMenu();
                        DockService.close(root.dockItem);
                    }
                }

                MenuButton {
                    glyph: "󰅚"
                    label: I18n.tr("dockCloseAll")
                    visible: !!root.dockItem
                        && root.dockItem.windows?.length > 1
                    height: visible ? implicitHeight : 0
                    onActivated: {
                        root.closeMenu();
                        DockService.closeAll(root.dockItem);
                    }
                }
            }
        }
    }
}
