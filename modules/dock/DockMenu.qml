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

    readonly property bool pinned: dockItem?.pinned ?? false
    readonly property int contentWidth: Math.max(1, Math.min(Appearance.px(232),
        (targetScreen?.width ?? Appearance.px(248)) - 2 * screenMargin))
    readonly property int edgeGap: Appearance.px(8)
    readonly property int screenMargin: Appearance.px(8)
    readonly property int padding: Appearance.px(6)
    readonly property int menuHeight: Math.max(1, Math.min(menuColumn.implicitHeight + 2 * padding,
        (targetScreen?.height ?? menuColumn.implicitHeight + 2 * padding) - 2 * screenMargin))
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
    visible: presented && !!targetScreen?.name && !!dockItem
    color: "transparent"
    exclusiveZone: -1
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:dock-menu"
    WlrLayershell.keyboardFocus: visible
        ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: ShellSettings.glassEnabled && visible
        ? menuBlur : null

    Region {
        id: menuBlur
        item: menuCard
        radius: Appearance.normalRadius
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function openFor(x, y, width, height) {
        anchorScreenX = x;
        anchorScreenY = y;
        anchorScreenWidth = width;
        anchorScreenHeight = height;
        presented = true;
        menuFocus.forceActiveFocus();
    }

    function closeMenu() {
        if (!presented)
            return;
        presented = false;
        root.dismissed();
    }

    function activate(action) {
        const item = dockItem;
        closeMenu();
        if (item)
            action(item);
    }

    onDockItemChanged: if (!dockItem) closeMenu()

    component MenuButton: Rectangle {
        id: button

        required property string glyph
        required property string label
        signal activated

        Layout.fillWidth: true
        implicitHeight: Appearance.px(38)
        radius: Appearance.px(9)
        color: buttonHover.hovered
            ? Appearance.barLayer1Hover : "transparent"

        RowLayout {
            anchors {
                fill: parent
                leftMargin: Appearance.px(10)
                rightMargin: Appearance.px(10)
            }
            spacing: Appearance.spacingSmall

            AppText {
                text: button.glyph
                color: Appearance.barPrimary
                font {
                    family: Appearance.iconFontFamily
                    weight: Font.Normal
                    pixelSize: Appearance.px(16)
                }
            }

            AppText {
                Layout.fillWidth: true
                text: button.label
                color: Appearance.barLayer0Text
                elide: Text.ElideRight
                font {
                    family: Appearance.fontFamily
                    pixelSize: Appearance.fontSize
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: button.activated()
        }

        HoverHandler {
            id: buttonHover
            cursorShape: Qt.PointingHandCursor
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

        Item {
            id: menuCard

            x: root.cardX
            y: root.cardY
            width: root.contentWidth
            height: root.menuHeight

            // Keep hover redraws out of the shadow's offscreen texture.
            LiquidSurface {
                anchors.fill: parent
                radius: Appearance.normalRadius
                surfaceColor: ShellSettings.glassEnabled
                    ? Appearance.withAlpha(Appearance.barGlassBaseColor, 0.76)
                    : Appearance.layer2
                sampleWallpaper: true
                border.width: 1
                border.color: Appearance.barOutline

                layer.enabled: ShellSettings.shadowEnabled
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowBlur: 1.1
                    blurMax: Math.max(8, Math.round(
                        ShellSettings.shadowBlurRadius * Appearance.scale * 0.5))
                    shadowColor: Appearance.withAlpha(Appearance.barShadow,
                        Math.min(0.42, ShellSettings.shadowOpacity * 0.8))
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 0
                }
            }

            // Consume clicks on the card so they do not reach the dismiss
            // surface behind it.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                    | Qt.MiddleButton
            }

            Flickable {
                id: menuScroll

                anchors.fill: parent
                contentWidth: width
                contentHeight: menuColumn.implicitHeight + 2 * root.padding
                interactive: contentHeight > height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                property ScrollWheelHandler scrollWheel: ScrollWheelHandler {
                    flickable: menuScroll
                }

                ColumnLayout {
                    id: menuColumn

                    x: root.padding
                    y: root.padding
                    width: parent.width - 2 * root.padding
                    spacing: Appearance.px(1)

                    MenuButton {
                        glyph: "󰖲"
                        label: I18n.tr("dockNewWindow")
                        visible: typeof root.dockItem?.entry.execute === "function"
                        onActivated: root.activate(item => DockService.openNew(item))
                    }

                    MenuButton {
                        glyph: root.pinned ? "󰌌" : "󰐃"
                        label: I18n.tr(root.pinned ? "dockUnpin" : "dockPin")
                        visible: root.pinned || typeof root.dockItem?.entry.execute === "function"
                        onActivated: root.activate(item => DockService.togglePinned(item))
                    }

                    MenuButton {
                        glyph: "󰅖"
                        label: I18n.tr("dockCloseWindow")
                        visible: !!root.dockItem
                            && root.dockItem.windows?.length > 0
                        onActivated: root.activate(item => DockService.close(item))
                    }

                    MenuButton {
                        glyph: "󰅚"
                        label: I18n.tr("dockCloseAll")
                        visible: !!root.dockItem
                            && root.dockItem.windows?.length > 1
                        onActivated: root.activate(item => DockService.closeAll(item))
                    }
                }
            }
        }
    }
}
