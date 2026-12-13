pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import "." as CalendarWidgets
import "../../common/Calendar.js" as Dates

Item {
    id: root

    signal closeRequested
    signal saved(date day, string time)

    function open(day, time, task) {
        pick(day);
        if (task)
            planner.edit(task);
        else if (time !== undefined)
            planner.create(time);
        else
            forceActiveFocus();
    }

    property date now: new Date()
    property date selected: new Date()
    property bool month: false
    readonly property bool compact: height < Appearance.px(450)
    readonly property bool english: I18n.language === "en_US"
    readonly property string today: Dates.dateKey(now)
    readonly property string selectedKey: Dates.dateKey(selected)
    readonly property date first: grid.first
    readonly property string period: {
        if (month)
            return I18n.locale.toString(selected, english ? "MMMM yyyy" : "yyyy年M月");
        const last = Dates.addDays(first, 6);
        const sameMonth = first.getMonth() === last.getMonth();
        const start = I18n.locale.toString(first, english ? "MMM d" : "M月d日");
        const end = I18n.locale.toString(last, sameMonth
            ? (english ? "d" : "d日") : (english ? "MMM d" : "M月d日"));
        return english ? start + " – " + end + ", " + last.getFullYear()
            : first.getFullYear() + "年" + start + " – " + end;
    }

    function pick(day) {
        selected = day;
        month = false;
        planner.wholeWeek = false;
    }

    Keys.onEscapePressed: {
        if (month)
            month = false;
        else if (planner.editing)
            planner.clear();
        else
            closeRequested();
    }

    Timer {
        running: root.visible
        interval: 1000
        repeat: true
        onTriggered: {
            const next = new Date();
            if (Dates.dateKey(next) !== root.today && root.selectedKey === root.today && !planner.editing)
                root.selected = next;
            root.now = next;
        }
    }

    component PanelText: AppText {
        color: Appearance.barLayer0Text
        font.pixelSize: Appearance.fontSize
        renderType: Text.NativeRendering
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.compact ? Appearance.spacingTiny : Appearance.spacingSmall
        spacing: root.compact ? Appearance.spacingTiny : Appearance.spacingMedium

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Appearance.spacingSmall
            spacing: Appearance.spacingSmall

            Column {
                Layout.fillWidth: true
                spacing: Appearance.px(2)
                PanelText {
                    text: Qt.formatTime(root.now, ShellSettings.use12HourClock ? "hh:mm:ss AP" : "HH:mm:ss")
                    font.pixelSize: Appearance.px(root.compact ? 22 : 29)
                    font.weight: Font.Bold
                }
                PanelText {
                    visible: !root.compact
                    text: I18n.locale.toString(root.now, root.english ? "dddd, MMMM d" : "M月d日  dddd")
                    color: Appearance.barSubtext
                    font.pixelSize: Appearance.smallFontSize
                }
            }

            Rectangle {
                implicitWidth: modes.implicitWidth + Appearance.px(8)
                implicitHeight: modes.implicitHeight + Appearance.px(8)
                radius: height / 2
                color: Appearance.barLayer1
                Row {
                    id: modes
                    anchors.centerIn: parent
                    Repeater {
                        model: 2
                        CalendarWidgets.CalendarButton {
                            required property int index
                            readonly property bool active: root.month === (index === 1)
                            width: Appearance.px(66)
                            label: I18n.tr(index ? "calendarMonth" : "calendarWeek")
                            background: active ? Appearance.barPrimaryContainer : "transparent"
                            foreground: active ? Appearance.barPrimaryContainerText : Appearance.barSubtext
                            onClicked: root.month = index === 1
                        }
                    }
                }
            }
            CalendarWidgets.CalendarButton {
                icon: "󰅖"
                foreground: Appearance.barSubtext
                onClicked: root.closeRequested()
            }
        }

        Rectangle {
            id: dates
            Layout.fillWidth: true
            Layout.fillHeight: root.month
            Layout.preferredHeight: Appearance.px(root.compact ? 108 : 138)
            radius: Appearance.panelRadius
            color: Appearance.barLayer1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.compact ? Appearance.spacingTiny : Appearance.spacingSmall
                spacing: root.compact ? Appearance.spacingTiny : Appearance.spacingSmall

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Appearance.spacingSmall
                    spacing: Appearance.spacingTiny
                    PanelText {
                        Layout.fillWidth: true
                        text: root.period
                        opacity: grid.titleOpacity
                        transform: Translate { x: grid.titleOffset }
                        elide: Text.ElideRight
                        font.weight: Font.DemiBold
                    }
                    CalendarWidgets.CalendarButton {
                        label: I18n.tr("today")
                        background: Appearance.barLayer2
                        foreground: Appearance.barPrimary
                        onClicked: root.pick(root.now)
                    }
                    CalendarWidgets.CalendarButton { icon: "󰅁"; onClicked: grid.navigate(-1) }
                    CalendarWidgets.CalendarButton { icon: "󰅂"; onClicked: grid.navigate(1) }
                }

                CalendarWidgets.CalendarGrid {
                    id: grid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    selected: root.selected
                    month: root.month
                    now: root.now
                    compact: root.compact
                    wheelArea: dates
                    onPicked: day => root.pick(day)
                    onMoved: day => root.selected = day
                }
            }
        }

        PanelText {
            Layout.alignment: Qt.AlignHCenter
            visible: root.month
            text: I18n.tr(planner.editing ? "calendarChangeDate" : "calendarPick")
            color: Appearance.barSubtext
            font.pixelSize: Appearance.smallFontSize
        }

        CalendarWidgets.CalendarAgenda {
            id: planner
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.month
            selected: root.selected
            week: root.first
            now: root.now
            onPickDate: day => root.pick(day)
            onSaved: time => root.saved(root.selected, time)
        }
    }
}
