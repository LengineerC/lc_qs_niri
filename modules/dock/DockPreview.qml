pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.common.widgets

PanelWindow {
    id: root

    property ShellScreen targetScreen: null
    property var item: null
    property real anchorX: 0
    property real anchorY: 0
    property real crossEdge: 0
    readonly property bool pointerInside: cardHover.hovered
    readonly property var windows: item?.windows ?? []
    readonly property string edge: ShellSettings.dockPosition
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property int margin: Appearance.px(8)
    readonly property int padding: Appearance.px(7)
    readonly property int gap: Appearance.px(6)
    readonly property real screenWidth: targetScreen?.width ?? 1
    readonly property real screenHeight: targetScreen?.height ?? 1
    readonly property real availableWidth: Math.max(1, vertical
        ? (edge === "left" ? screenWidth - crossEdge : crossEdge) - margin - gap
        : screenWidth - 2 * margin)
    readonly property real thumbnailWidth: Math.max(1, Math.min(Appearance.px(184),
        availableWidth - 2 * padding))
    readonly property real cardWidth: Math.min(availableWidth, 2 * padding
        + windows.length * thumbnailWidth + Math.max(0, windows.length - 1) * gap)
    readonly property real cardHeight: Math.max(1, Math.min(screenHeight - 2 * margin,
        Appearance.px(145)))
    signal activated(int windowId)
    signal emptied()

    function boundedPosition(value, extent, size) {
        return Math.max(margin, Math.min(Math.max(margin, extent - size - margin), Math.round(value)));
    }

    onWindowsChanged: if (!windows.length) emptied()

    screen: targetScreen
    visible: !!targetScreen?.name && windows.length > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    anchors { left: true; right: true; top: true; bottom: true }
    WlrLayershell.namespace: "quickshell:dock-preview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: cardRegion
    BackgroundEffect.blurRegion: ShellSettings.barFrostedGlass && visible ? cardRegion : null

    Region {
        id: cardRegion
        item: card
        radius: card.radius
    }

    Rectangle {
        id: card

        x: root.boundedPosition(root.edge === "left" ? root.crossEdge + root.gap
            : root.edge === "right" ? root.crossEdge - width - root.gap
            : root.anchorX - width / 2, root.screenWidth, width)
        y: root.boundedPosition(root.edge === "top" ? root.crossEdge + root.gap
            : root.edge === "bottom" ? root.crossEdge - height - root.gap
            : root.anchorY - height / 2, root.screenHeight, height)
        width: root.cardWidth
        height: root.cardHeight
        radius: Appearance.normalRadius
        color: ShellSettings.barFrostedGlass ? Appearance.barSurfaceColor : Appearance.layer2
        border.width: 1
        border.color: Appearance.barOutline
        layer.enabled: ShellSettings.shadowEnabled
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
            blurMax: Math.max(1, Math.round(ShellSettings.shadowBlurRadius * Appearance.scale))
            shadowColor: Appearance.withAlpha(Appearance.barShadow, ShellSettings.shadowOpacity)
        }

        HoverHandler { id: cardHover }

        ListView {
            id: thumbnails

            anchors.fill: parent
            anchors.margins: root.padding
            orientation: ListView.Horizontal
            spacing: root.gap
            clip: true
            interactive: contentWidth > width
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: root.windows.map(window => String(window.id)) }

            property ScrollWheelHandler scrollWheel: ScrollWheelHandler {
                flickable: thumbnails
                horizontal: true
            }

            delegate: MouseArea {
                id: tile

                required property string modelData
                readonly property var windowInfo: root.windows.find(window => String(window.id) === modelData)
                // Keep the one-shot capture independent of title and focus updates.
                readonly property bool captureActive: root.visible && !!windowInfo
                width: root.thumbnailWidth
                height: thumbnails.height
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.activated(Number(modelData))

                Rectangle {
                    anchors.fill: parent
                    radius: Appearance.smallRadius
                    color: tile.containsMouse ? Appearance.barLayer1Hover : Appearance.barLayer1
                    border.width: tile.containsMouse ? 1 : 0
                    border.color: Appearance.barOutline
                }

                AppText {
                    id: title

                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: root.padding
                    }
                    text: tile.windowInfo?.title || root.item?.entry.name || I18n.tr("unknownApplication")
                    color: Appearance.barLayer0Text
                    elide: Text.ElideRight
                    font.family: Appearance.fontFamily
                    font.pixelSize: Appearance.smallFontSize
                }

                Item {
                    anchors {
                        top: title.bottom
                        bottom: parent.bottom
                        left: parent.left
                        right: parent.right
                        margins: root.padding
                    }

                    AppText {
                        anchors.centerIn: parent
                        visible: screenshot.status !== Image.Ready
                        text: "󰖯"
                        color: Appearance.barSubtext
                        font.family: Appearance.iconFontFamily
                        font.pixelSize: Appearance.px(25)
                    }

                    Image {
                        id: screenshot
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        retainWhileLoading: true
                        cache: false
                    }
                }

                Process {
                    command: ["bash", Quickshell.shellPath("scripts/dock-preview.sh"), tile.modelData,
                        String(Math.min(640, Math.round(root.thumbnailWidth * 2))),
                        String(Math.min(480, Math.round(root.cardHeight * 2)))]
                    running: tile.captureActive
                    stdout: StdioCollector {
                        id: thumbnailOutput
                    }
                    stderr: StdioCollector {}
                    onExited: exitCode => {
                        const png = thumbnailOutput.text.trim();
                        if (exitCode === 0 && root.visible && png.length)
                            screenshot.source = "data:image/png;base64," + png;
                    }
                }
            }
        }
    }
}
