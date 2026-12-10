pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Item {
    id: root

    required property string text
    property alias color: label.color
    property bool vertical: false
    property real offset: 0
    readonly property real overflow: Math.max(0, Math.ceil(vertical
        ? label.implicitHeight - height : label.implicitWidth - width))
    readonly property bool scrolling: visible && width > 0 && height > 0 && overflow > 0
    readonly property int travelDuration: Math.max(650,
        Math.round(1000 * overflow / Appearance.px(36)))
    readonly property real fadeWidth: Math.max(1, Math.min(Appearance.px(12),
        (vertical ? height : width) / 3))

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight
    clip: true
    layer.enabled: scrolling && GraphicsInfo.api !== GraphicsInfo.Software
        && GraphicsInfo.api !== GraphicsInfo.Null && GraphicsInfo.api !== GraphicsInfo.Unknown
    layer.effect: ShaderEffect {
        property var source
        readonly property real vertical: root.vertical ? 1 : 0
        readonly property real fadeFraction: root.fadeWidth
            / Math.max(1, root.vertical ? root.height : root.width)
        readonly property vector2d clippedEdges: Qt.vector2d(
            Math.max(0, Math.min(1, root.offset / root.fadeWidth)),
            Math.max(0, Math.min(1, (root.overflow - root.offset) / root.fadeWidth)))
        fragmentShader: Qt.resolvedUrl("../../shaders/marquee_fade.frag.qsb")
    }

    function restartScroll() {
        if (!scroll)
            return;
        scroll.stop();
        offset = 0;
        if (scrolling)
            scroll.start();
    }

    onTextChanged: restartScroll()
    onOverflowChanged: restartScroll()
    onScrollingChanged: restartScroll()
    Component.onCompleted: restartScroll()

    AppText {
        id: label
        x: root.vertical ? (root.width - width) / 2 : -root.offset
        y: root.vertical ? -root.offset : (root.height - height) / 2
        text: root.vertical ? Array.from(root.text).join("\n") : root.text
        horizontalAlignment: root.vertical ? Text.AlignHCenter : Text.AlignLeft
        textFormat: Text.PlainText
        lineHeightMode: root.vertical ? Text.FixedHeight : Text.ProportionalHeight
        lineHeight: root.vertical ? Appearance.px(16) : 1
        font.pixelSize: root.vertical ? Appearance.px(11) : Appearance.smallFontSize
    }

    SequentialAnimation {
        id: scroll
        loops: Animation.Infinite
        PauseAnimation { duration: 3000 }
        NumberAnimation {
            target: root
            property: "offset"
            from: 0
            to: root.overflow
            duration: root.travelDuration
        }
        PauseAnimation { duration: 3000 }
        NumberAnimation {
            target: root
            property: "offset"
            from: root.overflow
            to: 0
            duration: root.travelDuration
        }
    }
}
