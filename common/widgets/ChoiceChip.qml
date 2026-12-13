pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common

Rectangle {
    id: root

    required property string label
    required property bool selected
    property bool useBarPalette: false
    property int textWeight: selected ? Font.DemiBold : Font.Normal
    property int segmentIndex: -1
    property int segmentCount: 0
    readonly property bool segmented: segmentIndex >= 0 && segmentCount > 1
    readonly property real outerRadius: Math.min(width, height) / 2
    // Animate selection only. Layout assigns the final size after page creation.
    property real selectionProgress: selected ? 1 : 0
    readonly property real innerRadius: Appearance.detailRadius
        + (outerRadius - Appearance.detailRadius) * selectionProgress
    readonly property real startRadius: segmentIndex === 0 ? outerRadius : innerRadius
    readonly property real endRadius: segmentIndex === segmentCount - 1 ? outerRadius : innerRadius
    signal chosen

    Layout.fillWidth: true
    implicitHeight: Appearance.controlHeight
    radius: height / 2
    topLeftRadius: segmented ? startRadius : radius
    bottomLeftRadius: segmented ? startRadius : radius
    topRightRadius: segmented ? endRadius : radius
    bottomRightRadius: segmented ? endRadius : radius
    color: selected
        ? controlPalette.primary
        : choiceMouse.containsMouse
            ? controlPalette.layer1Active : controlPalette.layer1
    border.width: segmented || selected ? 0 : 1
    border.color: SettingsPalette.cardEdge
    scale: choiceMouse.pressed ? 0.97 : 1

    BarPalette {
        id: controlPalette
        enabled: root.useBarPalette
    }

    AppText {
        anchors {
            fill: parent
            leftMargin: Appearance.spacingSmall
            rightMargin: Appearance.spacingSmall
        }
        text: root.label
        color: root.selected
            ? SettingsPalette.primaryText : controlPalette.layer1Text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.smallFontSize
            weight: root.textWeight
        }
    }

    MouseArea {
        id: choiceMouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.chosen()
    }

    Behavior on color {
        ColorAnimation { duration: Appearance.fastDuration }
    }

    Behavior on selectionProgress {
        enabled: root.segmented
        NumberAnimation { duration: Appearance.fastDuration }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Appearance.fastDuration
            easing.type: Easing.OutCubic
        }
    }
}
