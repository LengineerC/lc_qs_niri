pragma ComponentBehavior: Bound

import QtQuick
import qs.common

Rectangle {
    id: root

    required property int count
    property color accent: Appearance.barPrimary

    implicitHeight: Math.max(Appearance.px(22), number.implicitHeight + Appearance.spacingTiny)
    implicitWidth: Math.max(implicitHeight, number.implicitWidth + Appearance.spacingMedium)
    radius: height / 2
    color: Appearance.withAlpha(accent, 0.12)

    AppText {
        id: number
        anchors.centerIn: parent
        text: root.count
        color: root.accent
        font.pixelSize: Appearance.smallFontSize
        font.weight: Font.Bold
    }
}
