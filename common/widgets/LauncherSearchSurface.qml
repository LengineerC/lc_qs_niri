import QtQuick
import qs.common

Rectangle {
    property bool highlighted: false

    implicitHeight: Appearance.px(44)
    radius: height / 2
    color: Appearance.barLayer2
    border.width: 1
    border.color: Appearance.withAlpha(Appearance.barPrimary, highlighted ? 0.44 : 0.10)

    Behavior on border.color {
        enabled: !Theme.paletteTransitionRunning
        ColorAnimation { duration: Appearance.fastDuration }
    }
}
