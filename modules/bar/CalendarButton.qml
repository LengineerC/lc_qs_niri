pragma ComponentBehavior: Bound

import QtQuick
import qs.common
import qs.common.widgets

Rectangle {
    id: root

    property string label: ""
    property string icon: ""
    property string hint: ""
    property bool choice: false
    property bool chosen: false
    property color background: chosen ? Appearance.barPrimaryContainer
        : choice ? Appearance.barLayer1 : "transparent"
    property color foreground: chosen ? Appearance.barPrimaryContainerText : Appearance.barLayer1Text
    property int padding: Appearance.px(choice ? 14 : 22)
    property int labelSize: Appearance.smallFontSize
    property int iconSize: Appearance.px(15)
    signal clicked

    implicitHeight: Appearance.compactControlHeight
    implicitWidth: label ? content.implicitWidth + padding : implicitHeight
    radius: height / 2
    color: background
    opacity: enabled ? 1 : 0.45

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: root.foreground
        opacity: mouse.pressed ? 0.16 : mouse.containsMouse ? 0.09 : 0
        Behavior on opacity { NumberAnimation { duration: Appearance.fastDuration } }
    }

    AppText {
        id: content
        anchors.centerIn: parent
        text: root.icon || root.label
        color: root.foreground
        font.family: root.icon ? Appearance.iconFontFamily : Appearance.fontFamily
        font.pixelSize: root.icon ? root.iconSize : root.labelSize
        font.weight: root.icon ? Font.Normal : Font.DemiBold
        renderType: Text.NativeRendering
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
    StyledToolTip {
        visible: !!root.hint && mouse.containsMouse
        text: root.hint
        useBarPalette: true
        showBelow: false
    }
}
