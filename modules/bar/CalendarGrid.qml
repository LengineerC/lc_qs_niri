pragma ComponentBehavior: Bound

import QtQuick
import qs.common
import qs.services
import "../../common/Calendar.js" as Dates

Item {
    id: root

    required property date selected
    required property date now
    property date pageDate: selected
    property bool month: true
    property bool classic: false
    property bool compact: false
    property Item wheelArea: root
    signal picked(date day)
    signal moved(date day)

    readonly property int weekStart: ShellSettings.calendarWeekStart >= 0
        ? ShellSettings.calendarWeekStart : Number(I18n.locale.firstDayOfWeek) % 7
    readonly property date first: Dates.startOfWeek(month
        ? new Date(pageDate.getFullYear(), pageDate.getMonth(), 1, 12) : pageDate, weekStart)
    readonly property string today: Dates.dateKey(now)
    readonly property string selectedKey: Dates.dateKey(selected)
    readonly property var counts: Dates.dayCounts(CalendarService.tasks, first, month ? 42 : 7)
    readonly property real cellWidth: width / 7
    readonly property real header: month ? Appearance.px(24) : 0
    readonly property real cellHeight: month ? (height - header) / 6 : height
    clip: true

    property date pendingDisplayedDate
    property int monthTransitionDirection: 1
    property real titleOffset: 0
    readonly property alias titleOpacity: dateGrid.opacity

    function showMonth(day) {
        const currentKey = pageDate.getFullYear() * 12 + pageDate.getMonth();
        const targetKey = day.getFullYear() * 12 + day.getMonth();
        if (targetKey === currentKey || monthTransition.running)
            return;
        pendingDisplayedDate = day;
        monthTransitionDirection = targetKey > currentKey ? 1 : -1;
        monthTransition.start();
    }

    function navigate(delta) {
        if (month) {
            showMonth(Dates.shiftMonth(pageDate, delta));
            return;
        }
        moved(Dates.addDays(pageDate, delta * 7));
        slide.from = delta * Appearance.px(18);
        slide.restart();
    }

    function resetTransition() {
        monthTransition.stop();
        slide.stop();
        titleOffset = 0;
        dateGridTranslate.x = 0;
        dateGrid.opacity = 1;
    }

    onVisibleChanged: resetTransition()
    onMonthChanged: resetTransition()

    SequentialAnimation {
        id: monthTransition

        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "titleOffset"
                to: -root.monthTransitionDirection * Appearance.px(24)
                duration: Appearance.fastDuration
                easing.type: Easing.InCubic
            }
            NumberAnimation {
                target: dateGridTranslate
                property: "x"
                to: -root.monthTransitionDirection * Appearance.px(34)
                duration: Appearance.fastDuration
                easing.type: Easing.InCubic
            }
            NumberAnimation {
                target: dateGrid
                property: "opacity"
                to: 0
                duration: Appearance.fastDuration
            }
        }
        ScriptAction {
            script: {
                root.moved(root.pendingDisplayedDate);
                root.titleOffset = root.monthTransitionDirection
                    * Appearance.px(24);
                dateGridTranslate.x = root.monthTransitionDirection
                    * Appearance.px(34);
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: root
                property: "titleOffset"
                to: 0
                duration: Appearance.fastDuration
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: dateGridTranslate
                property: "x"
                to: 0
                duration: Appearance.fastDuration
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: dateGrid
                property: "opacity"
                to: 1
                duration: Appearance.fastDuration
            }
        }
    }

    WheelHandler {
        parent: root.wheelArea
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real distance: 0
        onWheel: event => {
            const pixels = event.pixelDelta.y;
            const delta = pixels || event.angleDelta.y;
            if (!delta)
                return;
            const step = pixels ? 70 : 120;
            if (distance * delta < 0)
                distance = 0;
            distance += delta;
            const ticks = Math.trunc(distance / step);
            if (ticks) {
                root.navigate(-ticks);
                distance -= ticks * step;
            }
            event.accepted = true;
        }
    }

    component PanelText: AppText {
        font.pixelSize: Appearance.fontSize
        renderType: Text.NativeRendering
    }

    Repeater {
        model: root.month ? 7 : 0
        PanelText {
            required property int index
            x: Math.round(index * root.cellWidth)
            width: Math.round(root.cellWidth)
            horizontalAlignment: Text.AlignHCenter
            readonly property date day: Dates.addDays(root.first, index)
            text: I18n.locale.toString(day, "ddd")
            font.pixelSize: Appearance.smallFontSize
            color: day.getDay() === 0 || day.getDay() === 6
                ? Appearance.barTertiary : Appearance.barSubtext
            font.weight: Font.DemiBold
        }
    }

    Item {
        id: dateGrid
        anchors.fill: parent
        transform: Translate { id: dateGridTranslate }
        NumberAnimation {
            id: slide
            target: dateGridTranslate
            property: "x"
            to: 0
            duration: Appearance.fastDuration
            easing.type: Easing.OutCubic
        }

        Repeater {
            model: root.month ? 42 : 7
            Rectangle {
                id: cell
                required property int index
                readonly property date day: Dates.addDays(root.first, index)
                readonly property string key: Dates.dateKey(day)
                readonly property bool selected: key === root.selectedKey
                readonly property bool today: key === root.today
                readonly property var count: root.counts[index]
                readonly property bool primary: root.classic ? today : selected
                readonly property color ink: primary ? Appearance.barOnPrimary
                    : selected ? Appearance.barSecondaryContainerText
                    : today ? Appearance.barPrimary
                    : root.classic && (day.getDay() === 0 || day.getDay() === 6)
                        ? Appearance.barTertiary : Appearance.barLayer1Text
                x: Math.round(index % 7 * root.cellWidth + Appearance.px(2))
                y: Math.round(root.header + Math.floor(index / 7) * root.cellHeight)
                width: Math.round(root.cellWidth) - Appearance.px(4)
                height: Math.round(root.cellHeight) - Appearance.px(2)
                radius: root.classic ? Appearance.controlRadius : Math.min(Appearance.panelRadius, height / 2)
                color: primary ? Appearance.barPrimary
                    : selected ? Appearance.barSecondaryContainer
                    : hit.containsMouse ? Appearance.barLayer1Hover : "transparent"
                border.width: today && !primary ? 1 : 0
                border.color: Appearance.barPrimary
                opacity: root.month && day.getMonth() !== root.pageDate.getMonth() ? 0.46 : 1

                Column {
                    id: dateLabels
                    anchors.centerIn: parent
                    spacing: root.compact ? 0 : Appearance.spacingTiny
                    PanelText {
                        visible: !root.month
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: I18n.locale.toString(cell.day, "ddd")
                        color: cell.ink
                        opacity: 0.8
                        font.pixelSize: Appearance.smallFontSize
                    }
                    PanelText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cell.day.getDate()
                        color: cell.ink
                        font.pixelSize: root.month ? Appearance.fontSize : Appearance.px(19)
                        font.weight: cell.selected || cell.today ? Font.Bold : Font.Medium
                    }
                }
                // Keep the date centered independently of its event markers.
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: dateLabels.bottom
                    anchors.topMargin: root.compact ? 0 : Appearance.px(2)
                    spacing: Appearance.px(2)
                    opacity: cell.count?.pending ? 1 : 0.32
                    Repeater {
                        model: Math.min(3, cell.count?.total ?? 0)
                        Rectangle {
                            width: Appearance.px(4)
                            height: width
                            radius: width / 2
                            color: cell.primary ? cell.ink : Appearance.barPrimary
                        }
                    }
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(cell.day)
                }
            }
        }
    }
}
