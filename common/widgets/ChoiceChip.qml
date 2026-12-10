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
    property real startRadius: selected || segmentIndex === 0
        ? outerRadius : Appearance.detailRadius
    property real endRadius: selected || segmentIndex === segmentCount - 1
        ? outerRadius : Appearance.detailRadius
    signal chosen

    Layout.fillWidth: true
    implicitHeight: Appearance.controlHeight
    radius: Appearance.fieldRadius
    topLeftRadius: segmented ? startRadius : radius
    bottomLeftRadius: segmented ? startRadius : radius
    topRightRadius: segmented ? endRadius : radius
    bottomRightRadius: segmented ? endRadius : radius
    color: selected
        ? palette.primaryContainer
        : choiceMouse.containsMouse
            ? palette.layer1Active : palette.layer1
    border.width: segmented ? 0 : 1
    border.color: selected ? palette.primary : palette.outline
    scale: choiceMouse.pressed ? 0.97 : 1

    BarPalette {
        id: palette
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
            ? palette.primaryContainerText : palette.layer1Text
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

    Behavior on startRadius {
        enabled: root.segmented
        NumberAnimation { duration: Appearance.fastDuration }
    }

    Behavior on endRadius {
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
