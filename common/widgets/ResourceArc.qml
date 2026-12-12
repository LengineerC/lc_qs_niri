pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.common

Shape {
    id: root

    required property real value
    required property color accent
    property bool available: true
    property bool animate: visible

    readonly property real diameter: Math.min(width, height)
    readonly property real thickness: Math.max(Appearance.px(5), diameter * 0.082)
    // Match the label precision so invisible changes don't restart the animation.
    property real progress: available ? Math.round(Math.max(0, Math.min(1, value)) * 100) / 100 : 0

    Behavior on progress {
        enabled: root.visible && root.animate && root.available
        NumberAnimation {
            duration: Appearance.spatialDuration
            easing.type: Easing.OutCubic
        }
    }

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: root.thickness
        strokeColor: Appearance.withAlpha(root.accent, 0.15)
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: root.diameter / 2
            centerY: centerX
            radiusX: Math.max(0, (root.diameter - root.thickness) / 2)
            radiusY: radiusX
            startAngle: 135
            sweepAngle: 270
        }
    }

    ShapePath {
        strokeWidth: root.thickness
        strokeColor: root.available && root.progress > 0 ? root.accent : "transparent"
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: root.diameter / 2
            centerY: centerX
            radiusX: Math.max(0, (root.diameter - root.thickness) / 2)
            radiusY: radiusX
            startAngle: 135
            sweepAngle: 270 * root.progress
        }
    }
}
