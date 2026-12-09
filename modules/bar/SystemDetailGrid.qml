pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common

GridLayout {
    id: root

    required property var rows
    required property color labelColor
    required property color valueColor

    columns: 2
    uniformCellWidths: true
    columnSpacing: Appearance.px(16)
    rowSpacing: Appearance.px(9)

    Repeater {
        model: root.rows

        delegate: ColumnLayout {
            id: field
            required property var modelData

            Layout.fillWidth: true
            spacing: Appearance.px(1)

            AppText {
                Layout.fillWidth: true
                text: field.modelData.label
                color: root.labelColor
                font.pixelSize: Appearance.smallFontSize
            }

            AppText {
                Layout.fillWidth: true
                text: field.modelData.value
                textFormat: Text.PlainText
                color: root.valueColor
                font.pixelSize: Appearance.fontSize
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }
    }
}
