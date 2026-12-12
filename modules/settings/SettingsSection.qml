pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common

RowLayout {
    id: root

    required property string icon
    required property string title
    property bool highlighted: false

    Layout.fillWidth: true
    Layout.topMargin: Appearance.spacingSmall
    Layout.leftMargin: Appearance.spacingTiny
    spacing: Appearance.spacingSmall

    Rectangle {
        implicitWidth: Appearance.px(27)
        implicitHeight: implicitWidth
        radius: height / 2
        color: root.highlighted ? SettingsPalette.primary : SettingsPalette.accentWash
        AppText {
            anchors.centerIn: parent
            text: root.icon
            color: root.highlighted ? SettingsPalette.primaryText : SettingsPalette.primary
            font.family: Appearance.iconFontFamily
            font.weight: Font.Normal
            font.pixelSize: Appearance.px(15)
        }
    }

    AppText {
        Layout.fillWidth: true
        text: root.title
        color: root.highlighted ? SettingsPalette.primary : SettingsPalette.layer0Text
        font.pixelSize: Appearance.fontSize + Appearance.px(1)
        font.weight: Font.DemiBold
        elide: Text.ElideRight
    }
}
