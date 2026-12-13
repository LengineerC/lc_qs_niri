pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import "." as Widgets
import "../../common/Calendar.js" as Dates
import "../../common/ClockFormat.js" as ClockFormat

Item {
    id: root

    signal closeRequested
    signal weekRequested(date day)
    property date now: new Date()
    property date selected: new Date()
    property date pageDate: new Date()
    readonly property bool compact: height < Appearance.px(432)
    readonly property bool currentMonth: sameMonth(pageDate, now)

    function sameMonth(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth();
    }

    function pick(day) {
        selected = day;
        grid.showMonth(day);
    }

    Component.onCompleted: {
        pageDate = selected;
        forceActiveFocus();
    }
    Keys.onEscapePressed: closeRequested()
    Keys.onLeftPressed: grid.navigate(-1)
    Keys.onRightPressed: grid.navigate(1)

    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        onTriggered: {
            const next = new Date();
            if (next.getDate() !== root.now.getDate() && root.currentMonth
                    && Dates.dateKey(root.selected) === Dates.dateKey(root.now))
                root.pick(next);
            root.now = next;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.compact ? Appearance.spacingSmall : Appearance.panelPadding
        spacing: root.compact ? Appearance.spacingTiny : Appearance.spacingSmall

        PopupHeader {
            useBarPalette: true
            showDivider: false
            icon: "󰃭"
            title: I18n.tr("calendar")
            subtitle: I18n.locale.toString(root.now, I18n.language === "en_US"
                ? "dddd, MMMM dd" : "M月d日 dddd")
            Widgets.CalendarButton {
                label: I18n.tr("calendarWeek")
                foreground: Appearance.barPrimaryContainerText
                background: Appearance.barPrimaryContainer
                onClicked: root.weekRequested(root.sameMonth(root.selected, root.pageDate)
                    ? root.selected : root.pageDate)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Appearance.px(root.compact ? 54 : 74)
            radius: Appearance.normalRadius
            color: Appearance.barLayer3

            RowLayout {
                anchors.centerIn: parent
                spacing: Appearance.px(3)
                Repeater {
                    model: 5
                    AppText {
                        required property int index
                        readonly property bool separator: index % 2 === 1
                        text: separator ? ":" : index === 0 && ShellSettings.use12HourClock
                            ? ClockFormat.twelveHour(root.now, true)
                            : Qt.formatTime(root.now, index === 0 ? "HH" : index === 2 ? "mm" : "ss")
                        color: separator ? Appearance.barPrimary
                            : index === 4 ? Appearance.barTertiary : Appearance.barLayer0Text
                        font.pixelSize: Appearance.px(separator ? 32 : 34)
                        font.weight: Font.Bold
                        renderType: Text.NativeRendering
                    }
                }
                AppText {
                    visible: ShellSettings.use12HourClock
                    Layout.leftMargin: Appearance.spacingTiny
                    text: Qt.formatTime(root.now, "AP")
                    color: Appearance.barPrimary
                    font.pixelSize: Appearance.px(18)
                    font.weight: Font.Bold
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Widgets.CalendarButton { icon: "󰅁"; onClicked: grid.navigate(-1) }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Appearance.px(32)
                radius: Appearance.fullRadius
                color: monthMouse.containsMouse
                    ? Appearance.barLayer1Hover
                    : Appearance.withAlpha(Appearance.barLayer1Hover, 0)

                AppText {
                    opacity: grid.titleOpacity
                    font.pixelSize: Appearance.fontSize
                    renderType: Text.NativeRendering

                    anchors.centerIn: parent
                    text: I18n.locale.toString(
                        root.pageDate, I18n.language === "en_US" ? "MMMM yyyy" : "yyyy年M月")
                    color: root.currentMonth
                        ? Appearance.barPrimary : Appearance.barLayer0Text
                    font.weight: Font.DemiBold
                    transform: Translate { x: grid.titleOffset }
                }

                MouseArea {
                    id: monthMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pick(root.now)
                }

                StyledToolTip {
                    visible: monthMouse.containsMouse
                    text: I18n.tr("today")
                    useBarPalette: true
                    showBelow: false
                }

                Behavior on color {
                    ColorAnimation { duration: Appearance.fastDuration }
                }
            }
            Widgets.CalendarButton { icon: "󰅂"; onClicked: grid.navigate(1) }
        }

        Widgets.CalendarGrid {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            classic: true
            compact: root.compact
            wheelArea: root
            selected: root.selected
            pageDate: root.pageDate
            now: root.now
            onPicked: day => root.pick(day)
            onMoved: day => root.pageDate = day
        }
    }
}
