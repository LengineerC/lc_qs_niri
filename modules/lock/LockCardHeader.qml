pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common

RowLayout {
    id: root

    required property string icon
    required property string title

    spacing: Appearance.px(8)

    Rectangle {
        Layout.preferredWidth: Appearance.px(28)
        Layout.preferredHeight: Appearance.px(28)
        radius: Appearance.px(10)
        color: Appearance.barPrimaryContainer

        AppText {
            anchors.centerIn: parent
            text: root.icon
            color: Appearance.barPrimaryContainerText
            font.family: Appearance.iconFontFamily
            font.pixelSize: Appearance.px(16)
            font.weight: Font.Normal
        }
    }

    AppText {
        Layout.fillWidth: true
        text: root.title
        color: Appearance.barLayer0Text
        elide: Text.ElideRight
        font.pixelSize: Appearance.px(18)
        font.weight: Font.DemiBold
    }
}
