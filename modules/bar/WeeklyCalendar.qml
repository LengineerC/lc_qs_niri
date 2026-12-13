pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services
import "." as Widgets
import "../../common/Calendar.js" as Dates

// Local planner with the week layout of Noctalia's weekly-calendar by dodaars.
FocusScope {
    id: root

    signal closeRequested
    signal monthRequested(date day)
    property date now: new Date()
    property date anchorDay: new Date()
    readonly property date first: Dates.startOfWeek(anchorDay, ShellSettings.calendarWeekStart < 0
        ? Number(I18n.locale.firstDayOfWeek) % 7 : ShellSettings.calendarWeekStart)
    readonly property int today: Dates.dayDistance(first, now)
    readonly property var schedule: Dates.weekLayout(CalendarService.tasks, first)
    readonly property int hourHeight: Appearance.px(50)
    readonly property int gutter: Appearance.px(ShellSettings.use12HourClock ? 73 : 65)
    readonly property real columnWidth: (board.width - gutter) / 7
    readonly property color ink: ShellSettings.calendarStrongGrid
        ? Appearance.barLayer1Text : Appearance.barOutline
    readonly property color dayLine: Appearance.withAlpha(ink, ShellSettings.calendarDayOpacity / 100)
    readonly property color hourLine: Appearance.withAlpha(ink, ShellSettings.calendarHourOpacity / 100)
    readonly property string timeFormat: ShellSettings.use12HourClock ? "h:mm AP" : "HH:mm"
    readonly property string period: {
        const last = Dates.addDays(first, 6);
        const en = I18n.language === "en_US";
        const full = en ? "MMM yyyy" : "yyyy年M月";
        const short = en ? "MMM" : "M月";
        if (first.getMonth() === last.getMonth())
            return I18n.locale.toString(first, full);
        const split = first.getFullYear() !== last.getFullYear();
        return I18n.locale.toString(first, split || !en ? full : short) + " – "
            + I18n.locale.toString(last, split || en ? full : short);
    }

    function open(day, time, task) {
        dialog.active = true;
        dialog.item.open(day, time, task);
    }

    function dismiss() {
        dialog.active = false;
        root.forceActiveFocus();
    }

    function scrollTo(y) {
        movement.stop();
        movement.to = Math.max(0, Math.min(y, hours.contentHeight - hours.height));
        movement.start();
    }

    function centerNow() {
        scrollTo(Dates.minutes(now) * hourHeight / 60 - hours.height / 2);
    }

    Connections {
        target: CalendarService
        function onInitializedChanged() { Qt.callLater(root.centerNow); }
    }

    function changeWeek(step) {
        anchorDay = Dates.addDays(anchorDay, 7 * step);
        allDay.contentY = 0;
    }

    function tick() {
        const next = new Date();
        if (Dates.dateKey(anchorDay) === Dates.dateKey(now) && Dates.dateKey(next) !== Dates.dateKey(now))
            anchorDay = next;
        now = next;
    }

    Component.onCompleted: {
        forceActiveFocus();
        Qt.callLater(centerNow);
    }
    Timer {
        interval: 15000
        repeat: true
        running: root.visible
        onTriggered: root.tick()
    }

    Keys.onPressed: event => {
        if (dialog.active)
            return;
        switch (event.key) {
        case Qt.Key_Left: changeWeek(-1); break;
        case Qt.Key_Right: changeWeek(1); break;
        case Qt.Key_Down: scrollTo(hours.contentY + hourHeight); break;
        case Qt.Key_Up: scrollTo(hours.contentY - hourHeight); break;
        case Qt.Key_Escape: closeRequested(); break;
        default: return;
        }
        event.accepted = true;
    }

    component Caption: AppText {
        color: Appearance.barLayer0Text
        font.pixelSize: Appearance.smallFontSize
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
        elide: Text.ElideRight
    }

    component Action: Widgets.CalendarButton {
        implicitHeight: Appearance.px(33)
        radius: Appearance.px(7)
        border.color: Appearance.withAlpha(root.ink, 0.45)
        foreground: Appearance.barPrimary
        iconSize: Appearance.px(17)
    }

    component DayRules: Item {
        Repeater {
            model: 6
            Rectangle {
                required property int index
                x: Math.round((index + 1) * root.columnWidth)
                width: 1
                height: parent.height
                color: root.dayLine
            }
        }
    }

    component EventBlock: Rectangle {
        id: block
        required property var modelData
        readonly property var task: modelData.task
        readonly property var range: Dates.bounds(task)
        required property bool isAllDay
        readonly property string times: Qt.formatTime(range.start, root.timeFormat)
            + " – " + Qt.formatTime(range.end, root.timeFormat)
        readonly property color foreground: block.isAllDay && !ShellSettings.barFrostedGlass
            ? Theme.palette.m3onTertiary : Appearance.barOnPrimary
        readonly property real laneWidth: root.columnWidth / (modelData.lanes || 1)
        x: Math.round(modelData.day * root.columnWidth + (block.isAllDay ? 0 : laneWidth * modelData.lane))
        y: Math.round(block.isAllDay ? modelData.lane * Appearance.px(25) : modelData.from * root.hourHeight / 60)
        width: Math.max(1, Math.round(block.isAllDay ? (modelData.day + modelData.span) * root.columnWidth
            : modelData.day * root.columnWidth + laneWidth * (modelData.lane + 1)) - x - 1)
        height: block.isAllDay ? Appearance.px(24)
            : Math.max(2, Math.round(modelData.to * root.hourHeight / 60) - y - 1)
        color: block.isAllDay ? Appearance.barTertiary : Appearance.barPrimary
        opacity: hit.containsMouse ? 1 : task.completed ? 0.46 : block.isAllDay ? 1 : 0.9
        radius: Appearance.px(5)
        clip: true

        Column {
            x: Appearance.px(block.isAllDay ? 4 : 7)
            y: block.isAllDay || block.height < Appearance.px(40)
                ? Math.round((block.height - height) / 2) : Appearance.px(5)
            width: Math.max(0, parent.width - x - Appearance.px(3))
            spacing: Appearance.px(2)
            Caption {
                visible: block.height >= implicitHeight
                width: parent.width
                text: block.task.text
                color: block.foreground
                font.weight: Font.DemiBold
                font.strikeout: block.task.completed
            }
            Caption {
                visible: !block.isAllDay && block.height >= Appearance.px(41)
                width: parent.width
                color: block.foreground
                opacity: 0.9
                font.pixelSize: Appearance.px(11)
                text: block.times
            }
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.open(block.range.start, undefined, block.task)
        }
        StyledToolTip {
            visible: hit.containsMouse && !dialog.active
            useBarPalette: true
            showBelow: false
            contentItem: Caption {
                width: Math.min(implicitWidth, Appearance.px(350))
                wrapMode: Text.Wrap
                text: block.task.text + "\n" + block.task.date
                    + (block.isAllDay ? "  " + I18n.tr("calendarAllDay") : "  " + Qt.formatTime(block.range.start, root.timeFormat))
                    + " – " + (block.task.endDate || (block.isAllDay ? block.task.date : Dates.dateKey(block.range.end)))
                    + (block.isAllDay ? "" : "  " + Qt.formatTime(block.range.end, root.timeFormat))
                    + (block.task.location ? "\n" + block.task.location : "")
                    + (block.task.note ? "\n" + block.task.note : "")
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.px(9)
        enabled: !dialog.active

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Appearance.px(60)
            radius: Appearance.px(8)
            color: Appearance.barLayer1

            RowLayout {
                anchors.fill: parent
                anchors.margins: Appearance.spacingSmall
                spacing: Appearance.px(7)
                Caption {
                    text: "󰃭"
                    font.family: Appearance.iconFontFamily
                    font.pixelSize: Appearance.px(22)
                    color: Appearance.barPrimary
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Caption {
                        Layout.fillWidth: true
                        text: I18n.tr("calendarWeekly")
                        font.pixelSize: Appearance.largeFontSize
                        font.weight: Font.Bold
                    }
                    Caption {
                        Layout.fillWidth: true
                        text: root.period + "  ●  " + (CalendarService.storageError
                            ? I18n.tr("calendarStorageError")
                            : I18n.tr("calendarSummary").arg(root.schedule.count - root.schedule.allDay.length)
                                .arg(root.schedule.allDay.length))
                        color: CalendarService.storageError ? Appearance.barError : Appearance.barSubtext
                    }
                }
                Widgets.CalendarButton {
                    visible: !!CalendarService.runningTask
                    label: I18n.tr("calendarFocus")
                    background: Appearance.barPrimaryContainer
                    foreground: Appearance.barPrimaryContainerText
                    onClicked: root.open(new Date(), undefined, CalendarService.runningTask)
                }
                Widgets.CalendarButton {
                    label: I18n.tr("calendarMonth")
                    foreground: Appearance.barPrimaryContainerText
                    background: Appearance.barPrimaryContainer
                    onClicked: root.monthRequested(root.anchorDay)
                }
                Action { icon: "󰐕"; hint: I18n.tr("calendarNew"); onClicked: root.open(root.anchorDay, "") }
                Action { icon: "󰅁"; hint: I18n.tr("calendarPrev"); onClicked: root.changeWeek(-1) }
                Action {
                    icon: "󰃭"
                    hint: I18n.tr("today")
                    onClicked: {
                        root.tick();
                        root.anchorDay = root.now;
                        root.centerNow();
                    }
                }
                Action { icon: "󰅂"; hint: I18n.tr("calendarNext"); onClicked: root.changeWeek(1) }
                Action {
                    icon: "󰑓"
                    hint: I18n.tr("refresh")
                    onClicked: {
                        CalendarService.refresh();
                        root.tick();
                        if (root.today >= 0 && root.today < 7)
                            root.centerNow();
                    }
                }
                Action { icon: "󰅖"; hint: I18n.tr("close"); onClicked: root.closeRequested() }
            }
        }

        Rectangle {
            id: board
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Appearance.barLayer1
            radius: Appearance.px(8)

            Item {
                id: headers
                width: parent.width
                height: Appearance.px(56)
                Widgets.CalendarButton {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: (root.gutter - headers.width) / 2
                    icon: "󰸘"
                    foreground: Appearance.barSubtext
                    hint: I18n.tr("calendarMonth")
                    onClicked: {
                        root.open(root.anchorDay);
                        dialog.item.month = true;
                    }
                }
                Repeater {
                    model: 7
                    Rectangle {
                        id: heading
                        required property int index
                        readonly property date day: Dates.addDays(root.first, index)
                        readonly property bool today: root.today === index
                        x: root.gutter + Math.round(index * root.columnWidth) + Appearance.px(4)
                        y: Appearance.px(4)
                        width: Math.round(root.columnWidth) - Appearance.px(8)
                        height: parent.height - 2 * y
                        color: headerHit.containsMouse ? Appearance.barLayer1Hover : "transparent"
                        radius: Appearance.px(6)
                        border.color: Appearance.barPrimary
                        border.width: today ? Appearance.px(2) : 0
                        Column {
                            anchors.centerIn: parent
                            spacing: Appearance.px(2)
                            Caption {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: I18n.locale.toString(heading.day, "ddd").toUpperCase()
                                color: heading.today ? Appearance.barPrimary : Appearance.barLayer0Text
                            }
                            Caption {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatDate(heading.day, "dd")
                                font.pixelSize: Appearance.fontSize
                                font.weight: Font.Bold
                                color: heading.today ? Appearance.barPrimary : Appearance.barLayer0Text
                            }
                        }
                        MouseArea {
                            id: headerHit
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.open(heading.day)
                        }
                    }
                }
            }

            Flickable {
                id: allDay
                anchors.top: headers.bottom
                width: parent.width
                height: Math.min(contentHeight, Math.floor(board.height / 4))
                contentHeight: root.schedule.rows * Appearance.px(25)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                Item {
                    x: root.gutter
                    width: parent.width - x
                    height: allDay.contentHeight
                    DayRules { anchors.fill: parent }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: mouse => root.open(Dates.addDays(root.first,
                            Math.floor(mouse.x / root.columnWidth)), "")
                    }
                    Repeater {
                        model: root.schedule.allDay
                        EventBlock { isAllDay: true }
                    }
                }
            }

            Flickable {
                id: hours
                anchors.top: allDay.bottom
                anchors.bottom: parent.bottom
                width: parent.width
                clip: true
                contentHeight: 24 * root.hourHeight
                boundsBehavior: Flickable.StopAtBounds
                pixelAligned: true
                property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: hours }
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                NumberAnimation {
                    id: movement
                    target: hours
                    property: "contentY"
                    duration: 120
                    easing.type: Easing.OutCubic
                }

                Repeater {
                    model: 23
                    Caption {
                        required property int index
                        y: Math.round((index + 1) * root.hourHeight - height / 2)
                        width: root.gutter - Appearance.px(6)
                        horizontalAlignment: Text.AlignRight
                        text: Qt.formatTime(new Date(2024, 0, 1, index + 1), root.timeFormat)
                        color: Appearance.barLayer1Text
                    }
                }
                Item {
                    x: root.gutter
                    width: board.width - x
                    height: hours.contentHeight
                    Repeater {
                        model: 24
                        Rectangle {
                            required property int index
                            width: parent.width
                            height: 1
                            color: root.hourLine
                            y: index * root.hourHeight
                        }
                    }
                    DayRules { anchors.fill: parent }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            const day = Dates.addDays(root.first, Math.floor(mouse.x / root.columnWidth));
                            const minute = Math.floor(mouse.y * 4 / root.hourHeight) * 15;
                            root.open(day, String(Math.floor(minute / 60)).padStart(2, "0")
                                + ":" + String(minute % 60).padStart(2, "0"));
                        }
                    }
                    Repeater {
                        model: root.schedule.timed
                        EventBlock { isAllDay: false }
                    }
                    Rectangle {
                        visible: root.today >= 0 && root.today < 7
                        x: Math.round(root.today * root.columnWidth)
                        y: Math.round(Dates.minutes(root.now) * root.hourHeight / 60)
                        width: Math.round(root.columnWidth)
                        height: Appearance.px(2)
                        color: Appearance.barError
                        Rectangle {
                            width: Appearance.px(8)
                            height: width
                            radius: width / 2
                            x: -radius
                            anchors.verticalCenter: parent.verticalCenter
                            color: parent.color
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: dialog.active
        color: "#58000000"
        radius: Appearance.panelRadius
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
            onWheel: event => event.accepted = true
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width, Appearance.px(478))
            height: Math.min(parent.height, Appearance.px(556))
            color: ShellSettings.barFrostedGlass ? "#222326" : Appearance.barLayer0
            radius: Appearance.panelRadius
            border.color: Appearance.barOutline
            MouseArea { anchors.fill: parent }
            Loader {
                id: dialog
                active: false
                focus: active
                anchors.fill: parent
                anchors.margins: Appearance.spacingSmall
                sourceComponent: Widgets.CalendarPanel {
                    onCloseRequested: root.dismiss()
                    onSaved: (day, time) => {
                        root.anchorDay = day;
                        root.dismiss();
                        if (time) {
                            const start = Dates.minutes(Dates.localDate(Dates.dateKey(day), time));
                            root.scrollTo(start * root.hourHeight / 60 - hours.height / 3);
                        }
                    }
                }
            }
        }
    }
}
