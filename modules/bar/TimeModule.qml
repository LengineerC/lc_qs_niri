pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services
import "../../common/Calendar.js" as Dates
import "../../common/ClockFormat.js" as ClockFormat
import "BarDateTime.js" as BarDateTime

MouseArea {
    id: root

    signal activated

    property bool panelOpen: false
    property bool vertical: false
    property bool showDate: true

    readonly property real horizontalClockWidth: horizontalClock.implicitWidth + Appearance.px(18)
    readonly property real horizontalDateWidth: dateSeparator.implicitWidth + dateLabel.implicitWidth
        + 2 * (Appearance.px(4) + timeRow.spacing)
    readonly property string timeText: Qt.formatDateTime(now, ShellSettings.timeFormat)
    readonly property string dateText:
        I18n.locale.toString(now, ShellSettings.dateFormat)

    property date now: new Date()

    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    implicitWidth: vertical ? Appearance.barHeight : timeRow.implicitWidth + Appearance.px(18)
    implicitHeight: vertical ? verticalTime.implicitHeight + Appearance.px(12) : Appearance.barHeight
    onClicked: activated()

    StyledToolTip {
        id: preview
        useBarPalette: true
        visible: root.containsMouse && !root.panelOpen && !!summary
        readonly property string summary: {
            if (!root.containsMouse || root.panelOpen)
                return "";
            const pair = Dates.upcoming(CalendarService.tasks, root.now);
            const format = ShellSettings.use12HourClock ? "h:mm AP" : "HH:mm";
            const line = (label, event) => I18n.tr(label) + " · " + event.task.text + "\n"
                + Qt.formatTime(event.start, format) + " – " + Qt.formatTime(event.end, format);
            const lines = [];
            if (pair.current)
                lines.push(line("calendarNow", pair.current));
            if (pair.next)
                lines.push(line("calendarUpcoming", pair.next));
            if (!lines.length && pair.ended)
                return I18n.tr("calendarFinished");
            return lines.join("\n\n");
        }
        x: root.vertical ? (ShellSettings.barPosition === "left" ? root.width + gap : -width - gap)
            : Math.round((root.width - width) / 2)
        y: root.vertical ? Math.round((root.height - height) / 2)
            : ShellSettings.barPosition === "top" ? root.height + gap : -height - gap
        contentItem: AppText {
            text: preview.summary
            width: Math.min(implicitWidth, Appearance.px(320))
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: Appearance.barLayer0Text
            font.pixelSize: Appearance.smallFontSize
            horizontalAlignment: Text.AlignHCenter
        }
    }

    BarControlSurface {
        control: root
        vertical: root.vertical
    }

    RowLayout {
        id: timeRow
        visible: !root.vertical

        anchors.centerIn: parent
        spacing: Appearance.px(1)

        ClockRun {
            id: horizontalClock
            text: root.vertical ? "" : root.timeText
        }

        BarLabel {
            id: dateSeparator
            visible: root.showDate
            Layout.leftMargin: Appearance.px(4)
            Layout.rightMargin: Appearance.px(4)
            text: "|"
            color: Appearance.barSubtext
            verticalAlignment: Text.AlignVCenter
            font {
                family: Appearance.fontFamily
                pixelSize: Appearance.fontSize
            }
        }

        BarLabel {
            id: dateLabel
            visible: root.showDate
            text: root.dateText
            color: Appearance.barLayer1Text
            verticalAlignment: Text.AlignVCenter
            font {
                family: Appearance.fontFamily
                pixelSize: Appearance.fontSize
            }
        }
    }

    Column {
        id: verticalTime
        visible: root.vertical
        anchors.centerIn: parent
        spacing: Appearance.px(2)
        Repeater {
            model: root.vertical ? BarDateTime.fieldFormats(ShellSettings.timeFormat, false) : []
            delegate: ClockRun {
                required property string modelData
                text: Qt.formatTime(root.now, ShellSettings.use12HourClock
                    ? ClockFormat.verticalField(modelData, root.now) : modelData)
                scale: Math.min(1, (root.width - Appearance.px(8)) / Math.max(1, implicitWidth))
                anchors.horizontalCenter: verticalTime.horizontalCenter
            }
        }
        Repeater {
            model: root.vertical && root.showDate ? BarDateTime.fieldFormats(ShellSettings.dateFormat, true) : []
            delegate: BarLabel {
                required property string modelData
                anchors.horizontalCenter: verticalTime.horizontalCenter
                text: I18n.locale.toString(root.now, modelData)
                scale: Math.min(1, (root.width - Appearance.px(6)) / Math.max(1, implicitWidth))
                color: Appearance.barLayer1Text
                font.pixelSize: Appearance.px(10)
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }
}
