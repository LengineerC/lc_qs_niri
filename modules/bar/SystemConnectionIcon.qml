pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.common

Item {
    id: root

    required property string icon
    required property color color
    required property bool busy

    implicitWidth: Appearance.px(22)
    implicitHeight: implicitWidth

    AppText {
        anchors.centerIn: parent
        visible: !root.busy
        text: root.icon
        color: root.color
        font.family: Appearance.iconFontFamily
        font.weight: Font.Normal
        font.pixelSize: Appearance.px(18)
    }

    Shape {
        visible: root.busy
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: Appearance.px(2.5)
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: root.width / 2
                centerY: root.height / 2
                radiusX: Appearance.px(8)
                radiusY: radiusX
                sweepAngle: 255
            }
        }

        RotationAnimator on rotation {
            running: root.busy && root.visible
            from: 0
            to: 360
            loops: Animation.Infinite
            duration: 850
        }
    }
}
