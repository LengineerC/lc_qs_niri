pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common

ColumnLayout {
    id: root

    required property string title
    required property string hint

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    spacing: Appearance.px(2)

    AppText {
        Layout.fillWidth: true
        text: root.title
        color: SettingsPalette.layer0Text
        font.pixelSize: Appearance.fontSize
        wrapMode: Text.Wrap
    }

    AppText {
        Layout.fillWidth: true
        text: root.hint
        color: SettingsPalette.subtext
        font.pixelSize: Appearance.smallFontSize
        wrapMode: Text.Wrap
    }
}
