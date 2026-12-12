pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common

Rectangle {
    id: root

    required property string text

    Layout.preferredWidth: Appearance.px(76)
    implicitHeight: Appearance.compactControlHeight
    radius: height / 2
    color: SettingsPalette.accentWash

    AppText {
        anchors.centerIn: parent
        text: root.text
        color: SettingsPalette.primary
        font.pixelSize: Appearance.smallFontSize
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }
}
