pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import "." as Widgets
import "../../common/Calendar.js" as Dates

AppTextInput {
    id: root

    property bool twelve: false
    Component.onCompleted: twelve = ShellSettings.use12HourClock
    property bool pm: false
    readonly property string value: acceptableInput ? Dates.clockTime(text, twelve, pm) : ""
    readonly property int periodWidth: twelve ? Appearance.px(38) : 0

    function setTime(time) {
        pm = !!time && Number(time.slice(0, 2)) >= 12;
        text = Dates.editorTime(time, twelve);
        cursorPosition = 0;
    }

    Connections {
        target: ShellSettings
        function onUse12HourClockChanged() {
            const time = root.value;
            root.twelve = ShellSettings.use12HourClock;
            root.setTime(time);
        }
    }

    Layout.preferredWidth: Appearance.px(65) + periodWidth
    Layout.preferredHeight: Appearance.controlHeight
    horizontalAlignment: TextInput.AlignHCenter
    verticalAlignment: TextInput.AlignVCenter
    selectByMouse: true
    activeFocusOnTab: true
    clip: true
    inputMethodHints: Qt.ImhDigitsOnly
    inputMask: "99:99;_"
    rightPadding: periodWidth
    font.pixelSize: Appearance.fontSize
    renderType: Text.NativeRendering
    color: Appearance.barLayer0Text
    selectionColor: Appearance.barPrimary
    selectedTextColor: Appearance.barOnPrimary

    onTextEdited: {
        // A single leading digit above 2 (1 in 12-hour mode) is a full hour.
        if (cursorPosition === 1 && text.length === 2 && Number(text[0]) > (twelve ? 1 : 2)) {
            text = "0" + text;
            cursorPosition = 3;
        }
    }

    Rectangle {
        anchors.fill: parent
        z: -1
        radius: Appearance.controlRadius
        color: Appearance.barLayer1
        border.width: root.activeFocus ? 1 : 0
        border.color: Appearance.barPrimary
    }

    Widgets.CalendarButton {
        visible: root.twelve
        anchors.right: parent.right
        anchors.rightMargin: Appearance.px(3)
        anchors.verticalCenter: parent.verticalCenter
        width: Appearance.px(34)
        height: Appearance.px(28)
        label: root.pm ? "PM" : "AM"
        background: Appearance.barPrimaryContainer
        foreground: Appearance.barPrimaryContainerText
        onClicked: root.pm = !root.pm
    }
}
