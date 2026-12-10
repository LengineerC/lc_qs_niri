pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Rectangle {
    id: root

    required property MouseArea control
    property bool vertical: false
    property bool filled: true

    anchors {
        fill: parent
        topMargin: root.vertical ? 0 : Appearance.spacingTiny
        bottomMargin: root.anchors.topMargin
        leftMargin: root.vertical ? Appearance.spacingTiny : 0
        rightMargin: root.anchors.leftMargin
    }
    radius: Math.min(width, height) / 2
    color: control.containsMouse ? Appearance.barLayer1Hover
        : filled ? Appearance.barLayer1
        : Appearance.withAlpha(Appearance.barLayer1Hover, 0)
    scale: control.pressed ? 0.94 : 1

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
