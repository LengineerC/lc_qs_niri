pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Item {
    id: root

    required property real markerWidth
    required property real markerHeight
    required property color fill
    required property bool dragging

    property bool positioned: false
    property bool animateMove: false
    property real destination: -1
    property real head: 0
    property real tail: 0

    // Keep both ends in flight when the next workspace arrives mid-transition.
    // Limit the stretch on large jumps so the entire row never lights up.
    readonly property real stretch: Math.min(Math.abs(head - tail), markerWidth)
    readonly property real leftEdge: (head + tail - stretch - markerWidth) / 2
    readonly property real rightEdge: leftEdge + markerWidth + stretch
    readonly property real margin: 2
    readonly property bool useShader: GraphicsInfo.api !== GraphicsInfo.Software
        && GraphicsInfo.api !== GraphicsInfo.Null && GraphicsInfo.api !== GraphicsInfo.Unknown

    width: markerWidth + stretch + 2 * margin
    height: markerHeight + 2 * margin

    function moveTo(center: real, animate: bool): void {
        destination = center;
        animateMove = animate;
        head = center;
        tail = center;
        positioned = true;
    }

    Behavior on head {
        enabled: root.positioned && root.animateMove
        NumberAnimation {
            duration: root.dragging ? Appearance.fastDuration
                : Math.round(Appearance.spatialDuration * 0.72)
            easing.type: root.dragging ? Easing.OutCubic : Easing.BezierSpline
            easing.bezierCurve: [0.20, 0.08, 0.17, 1, 1, 1]
        }
    }

    Behavior on tail {
        enabled: root.positioned && root.animateMove
        NumberAnimation {
            duration: root.dragging ? Appearance.fastDuration : Appearance.spatialDuration
            easing.type: root.dragging ? Easing.OutCubic : Easing.InOutQuad
        }
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: root.margin
        visible: !effect.item || (effect.item as ShaderEffect).status === ShaderEffect.Error
        color: root.fill
        radius: height / 2
    }

    Loader {
        id: effect
        anchors.fill: parent
        active: root.useShader
        sourceComponent: ShaderEffect {
            // Split the resting capsule at its centre. As the ends separate,
            // extend both lobes inward to keep the liquid bridge connected.
            readonly property real gap: Math.min(root.stretch, root.markerHeight * 0.9)
            readonly property real lobe: (root.markerWidth + root.stretch + root.markerHeight - gap) / 2
            property vector2d bounds: Qt.vector2d(width, height)
            property vector2d padding: Qt.vector2d(0, 0)
            property color tint: root.fill
            property color outlineTint: "transparent"
            property color shadowTint: "transparent"
            property real shadowRadius: 1
            property vector4d pill: Qt.vector4d(root.margin + lobe / 2, height / 2, lobe, root.markerHeight)
            property vector4d dotA: Qt.vector4d(width - root.margin - lobe / 2, height / 2, lobe, root.markerHeight)
            property vector4d dotB: Qt.vector4d(0, 0, 0, 0)
            property vector4d dotC: dotB
            property vector4d dotD: dotB
            property vector4d neck: Qt.vector4d(gap * 0.55, 0, 0, 0)
            fragmentShader: Qt.resolvedUrl("../../shaders/spotlight_morph.frag.qsb")
        }
    }
}
