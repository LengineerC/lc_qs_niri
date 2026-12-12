pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets

RowLayout {
    id: root

    required property var options
    required property string currentValue
    signal chosen(string value)

    Layout.fillWidth: false
    Layout.preferredWidth: Appearance.px(310)
    Layout.minimumWidth: Appearance.px(230)
    uniformCellSizes: true
    spacing: Appearance.px(3)

    Repeater {
        model: root.options

        delegate: ChoiceChip {
            required property var modelData
            required property int index
            useBarPalette: SettingsPalette.glassMode
            segmentIndex: index
            segmentCount: root.options.length
            label: modelData.label
            selected: root.currentValue === modelData.value
            onChosen: root.chosen(modelData.value)
        }
    }
}
