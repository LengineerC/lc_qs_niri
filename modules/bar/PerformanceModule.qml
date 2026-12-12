pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services
import "BarResourceMetrics.js" as BarResourceMetrics

MouseArea {
    id: root

    property bool vertical: false
    property bool compact: false

    signal activated

    readonly property int percentageTextWidth:
        Math.ceil(percentageWidthMeasure.implicitWidth)
    readonly property int temperatureTextWidth:
        Math.ceil(temperatureWidthMeasure.implicitWidth)

    // Only the visibility toggles may rebuild this model. Reading live
    // ResourceService values here would recreate every delegate on each sample
    // and restart their progress animation.
    readonly property var shownMetrics: BarResourceMetrics.resourceKeys(
        ShellSettings.showCpuUsage,
        ShellSettings.showMemoryUsage,
        ShellSettings.showCpuTemperature)

    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    implicitWidth: vertical ? Appearance.barHeight : performanceRow.implicitWidth + Appearance.px(18)
    implicitHeight: vertical ? performanceRow.implicitHeight + Appearance.px(12) : Appearance.barHeight
    onClicked: activated()

    function textWidthFor(resourceKey) {
        return BarResourceMetrics.reservedTextWidthFor(resourceKey,
            percentageTextWidth, temperatureTextWidth);
    }

    AppText {
        id: percentageWidthMeasure

        visible: false
        text: "888%"
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.smallFontSize
        }
    }

    AppText {
        id: temperatureWidthMeasure

        visible: false
        text: "888°C"
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.smallFontSize
        }
    }

    BarControlSurface {
        control: root
        vertical: root.vertical
        filled: !root.compact
    }

    GridLayout {
        id: performanceRow
        columns: root.vertical ? 1 : -1
        rows: root.vertical ? -1 : 1
        rowSpacing: Appearance.px(2)
        columnSpacing: Appearance.px(root.vertical ? 2 : 7)

        anchors.centerIn: parent

        AppText {
            visible: root.compact || root.shownMetrics.length === 0
            text: "󰍛"
            color: Appearance.barLayer0Text
            font {
                family: Appearance.iconFontFamily
                weight: Font.Normal
                pixelSize: Appearance.px(18)
            }
        }

        Repeater {
            model: root.compact ? [] : root.shownMetrics

            delegate: RowLayout {
                Layout.alignment: Qt.AlignHCenter
                required property string modelData
                spacing: Appearance.px(3)

                ProgressDisc {
                    id: meter
                    animated: visible
                    icon: BarResourceMetrics.iconFor(parent.modelData)
                    value: BarResourceMetrics.progressFor(
                        parent.modelData, ResourceService)
                    warning: BarResourceMetrics.warningFor(
                        parent.modelData, ResourceService)
                }

                AppText {
                    visible: !root.vertical
                    readonly property int reservedWidth:
                        root.textWidthFor(parent.modelData)

                    Layout.minimumWidth: reservedWidth
                    Layout.preferredWidth: reservedWidth
                    Layout.maximumWidth: reservedWidth
                    text: BarResourceMetrics.textFor(
                        parent.modelData, ResourceService)
                    color: meter.warning ? Appearance.barWarning : Appearance.barLayer0Text
                    horizontalAlignment: Text.AlignLeft
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                        weight: meter.warning && ShellSettings.barFrostedGlass ? Font.Bold : Appearance.fontWeight
                    }
                }
            }
        }
    }
}
