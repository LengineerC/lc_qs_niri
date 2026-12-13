pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.common
import qs.common.widgets
import qs.services
import "." as CalendarWidgets
import "../../common/Calendar.js" as Dates

ColumnLayout {
    id: root

    required property date selected
    required property date week
    required property date now
    signal pickDate(date day)

    property bool wholeWeek: false
    property string editingId: ""
    property bool editing: false
    readonly property string selectedLabel: I18n.locale.toString(selected,
        I18n.language === "en_US" ? "MMM d" : "M月d日")
    readonly property var entries: Dates.agenda(CalendarService.tasks,
        wholeWeek ? week : selected, wholeWeek ? 7 : 1)
    readonly property int completed: entries.filter(t => t.completed).length
    readonly property var activeTask: CalendarService.runningTask
    readonly property var original: CalendarService.tasks.find(task => task.id === editingId) ?? null
    property bool allDay: false
    property bool timedFocus: false
    property int offset: 0
    property int lead: 0
    readonly property date endDay: Dates.addDays(selected, offset)
    readonly property string startTime: timeField.value
    readonly property string endTime: endField.value
    readonly property bool customAlert: allDay && lead === 0
    readonly property string reminderClock: reminderField.value
    readonly property bool validAlert: !customAlert || !!reminderClock
    readonly property bool validTime: allDay || (!!startTime && !!endTime && (offset > 0 || endTime > startTime))
    readonly property bool canSave: !!titleField.text.trim() && validTime && validAlert
        && (!timedFocus || durationField.acceptableInput) && CalendarService.initialized
    signal saved(string time)

    spacing: Appearance.spacingSmall

    function create(time) {
        edit({ id: "", text: "", date: Dates.dateKey(selected), time, minutes: 0 });
    }

    function edit(task) {
        const span = Dates.bounds(task);
        pickDate(Dates.localDate(task.date));
        editingId = task.id;
        titleField.text = task.text;
        locationField.text = task.location ?? "";
        noteField.text = task.note ?? "";
        allDay = !task.time;
        timeField.setTime(task.time || "09:00");
        endField.setTime(allDay ? "10:00" : Qt.formatTime(span.end, "HH:mm"));
        offset = Dates.dayDistance(span.start, span.end) - (allDay ? 1 : 0);
        timedFocus = task.minutes > 0;
        durationField.text = String(task.minutes || 25);
        lead = task.reminder ?? (allDay ? -1 : 0);
        reminderField.setTime(allDay ? Dates.allDayReminderClock(task) : "");
        editing = true;
        titleField.forceActiveFocus();
    }

    function clear() {
        editingId = "";
        editing = false;
        forceActiveFocus();
    }

    function submit() {
        if (!canSave)
            return;
        const time = allDay ? "" : startTime;
        CalendarService.saveTask(editingId, {
            text: titleField.text.trim(), location: locationField.text.trim(), note: noteField.text.trim(),
            date: Dates.dateKey(selected), time, endDate: Dates.dateKey(endDay),
            endTime: allDay ? "" : endTime, minutes: timedFocus ? Number(durationField.text) : 0,
            reminder: lead, reminderClock: customAlert ? reminderClock : ""
        });
        clear();
        saved(time);
    }

    component TaskText: AppText {
        color: Appearance.barLayer1Text
        font.pixelSize: Appearance.fontSize
        renderType: Text.NativeRendering
        textFormat: Text.PlainText
    }

    component Field: AppTextInput {
        id: field
        property string placeholder: ""
        Layout.preferredHeight: Appearance.controlHeight
        clip: true
        enabled: CalendarService.initialized
        verticalAlignment: TextInput.AlignVCenter
        selectByMouse: true
        activeFocusOnTab: true
        font.pixelSize: Appearance.fontSize
        renderType: Text.NativeRendering
        color: Appearance.barLayer0Text
        selectionColor: Appearance.barPrimary
        selectedTextColor: Appearance.barOnPrimary
        horizontalAlignment: TextInput.AlignHCenter
        Rectangle {
            anchors.fill: parent
            z: -1
            radius: Appearance.controlRadius
            color: Appearance.barLayer1
            border.width: field.activeFocus ? 1 : 0
            border.color: Appearance.barPrimary
        }
        onAccepted: root.submit()
        TaskText {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            leftPadding: field.leftPadding
            horizontalAlignment: field.horizontalAlignment
            visible: !field.text && !field.preeditText
            text: field.placeholder
            color: Appearance.barSubtext
            font.pixelSize: Appearance.smallFontSize
            elide: Text.ElideRight
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !root.editing
        Layout.leftMargin: Appearance.spacingSmall
        spacing: Appearance.spacingSmall
        TaskText {
            text: root.wholeWeek ? I18n.tr("calendarWholeWeek") : root.selectedLabel
            font.weight: Font.DemiBold
        }
        TaskText {
            visible: root.entries.length > 0
            text: root.completed + " / " + root.entries.length
            font.pixelSize: Appearance.smallFontSize
            color: Appearance.barPrimary
        }
        Item { Layout.fillWidth: true }
        CalendarWidgets.CalendarButton {
            label: I18n.tr(root.wholeWeek ? "calendarDay" : "calendarWholeWeek")
            foreground: Appearance.barPrimary
            background: Appearance.barLayer1
            onClicked: root.wholeWeek = !root.wholeWeek
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Appearance.controlHeight
        radius: Appearance.cardRadius
        visible: !root.editing && !!root.activeTask
        color: Appearance.barPrimaryContainer
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Appearance.spacingMedium
            anchors.rightMargin: Appearance.spacingTiny
            spacing: Appearance.spacingTiny
            TaskText {
                Layout.fillWidth: true
                text: root.activeTask?.text ?? ""
                color: Appearance.barPrimaryContainerText
                elide: Text.ElideRight
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pickDate(Dates.localDate(root.activeTask.date))
                }
            }
            TaskText {
                color: Appearance.barPrimaryContainerText
                text: Dates.countdown((root.activeTask?.deadline ?? 0) - root.now.getTime())
                font.weight: Font.Bold
            }
            CalendarWidgets.CalendarButton {
                icon: "󰏤"
                foreground: Appearance.barPrimaryContainerText
                hint: I18n.tr("pause")
                onClicked: CalendarService.toggleFocus(root.activeTask.id)
            }
            CalendarWidgets.CalendarButton {
                icon: "󰑓"
                foreground: Appearance.barPrimaryContainerText
                hint: I18n.tr("reset")
                onClicked: CalendarService.resetFocus(root.activeTask.id)
            }
        }
    }

    ListView {
        id: list
        visible: !root.editing
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        model: root.entries
        spacing: Appearance.spacingTiny
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        pixelAligned: true
        property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: list }
        Controls.ScrollBar.vertical: Controls.ScrollBar {}

        Column {
            visible: !list.count && list.height > implicitHeight && CalendarService.initialized
            anchors.centerIn: parent
            spacing: Appearance.spacingSmall
            TaskText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "󰃭"
                font.family: Appearance.iconFontFamily
                font.pixelSize: Appearance.px(30)
                color: Appearance.barPrimary
            }
            TaskText {
                text: I18n.tr(root.wholeWeek ? "calendarEmptyWeek" : "calendarEmpty")
                color: Appearance.barSubtext
            }
        }

        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property var task: modelData
            readonly property date due: Dates.localDate(task.date, task.time)
            readonly property string status: {
                if (task.completed || !task.time)
                    return "";
                const minutes = Math.ceil((due.getTime() - root.now.getTime()) / 60000);
                if (minutes <= 0 && Dates.bounds(task).end > root.now)
                    return I18n.tr("calendarNow");
                if (minutes <= 0)
                    return I18n.tr("calendarOverdue");
                return minutes <= 60 ? I18n.tr("calendarInMinutes").arg(minutes) : "";
            }
            width: list.width
            height: details.implicitHeight + Appearance.spacingMedium
            radius: Appearance.cardRadius
            color: root.editingId === task.id ? Appearance.barLayer1Active
                : titleHit.hovered ? Appearance.barLayer1Hover : Appearance.barLayer1

            RowLayout {
                id: details
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Appearance.spacingSmall
                spacing: Appearance.spacingTiny

                CalendarWidgets.CalendarButton {
                    icon: row.task.completed ? "󰄬" : "󰄱"
                    iconSize: Appearance.px(19)
                    foreground: row.task.completed ? Appearance.barPrimary : Appearance.barSubtext
                    onClicked: CalendarService.toggleDone(row.task.id)
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.px(2)
                    opacity: row.task.completed ? 0.6 : 1
                    TaskText {
                        Layout.fillWidth: true
                        text: row.task.text
                        wrapMode: Text.Wrap
                        font.strikeout: row.task.completed
                        font.weight: Font.Medium
                    }
                    TaskText {
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.smallFontSize
                        color: Appearance.barSubtext
                        elide: Text.ElideRight
                        text: (root.wholeWeek ? I18n.locale.toString(row.due, "ddd  ") : "")
                            + (row.task.time ? Qt.formatTime(row.due,
                                ShellSettings.use12HourClock ? "h:mm AP" : "HH:mm") : I18n.tr("calendarAllDay"))
                            + (row.status ? "  ·  " + row.status : "")
                            + (row.task.remaining ? "  ·  " + Dates.countdown(row.task.remaining) : "")
                    }
                    HoverHandler {
                        id: titleHit
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler { onTapped: root.edit(row.task) }
                }
                CalendarWidgets.CalendarButton {
                    visible: !!row.task.remaining
                    icon: "󰑓"
                    hint: I18n.tr("reset")
                    onClicked: CalendarService.resetFocus(row.task.id)
                }
                CalendarWidgets.CalendarButton {
                    visible: row.task.minutes > 0 && !row.task.completed && !row.task.deadline
                    icon: "󰐊"
                    hint: I18n.tr("calendarFocus") + " · " + (row.task.remaining
                        ? Dates.countdown(row.task.remaining) : row.task.minutes + " " + I18n.tr("minutes"))
                    background: Appearance.barPrimaryContainer
                    foreground: Appearance.barPrimaryContainerText
                    onClicked: CalendarService.toggleFocus(row.task.id)
                }
                CalendarWidgets.CalendarButton {
                    icon: "󰏫"
                    foreground: Appearance.barSubtext
                    onClicked: root.edit(row.task)
                }
            }
        }
    }

    TaskText {
        visible: CalendarService.storageError
        text: I18n.tr("calendarStorageError")
        color: Appearance.barError
    }

    CalendarWidgets.CalendarButton {
        Layout.fillWidth: true
        visible: !root.editing
        label: "＋  " + I18n.tr("calendarAdd").arg(root.selectedLabel)
        enabled: CalendarService.initialized
        background: Appearance.barPrimaryContainer
        foreground: Appearance.barPrimaryContainerText
        onClicked: root.create("")
    }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 0
        visible: root.editing
        clip: true
        contentHeight: form.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}

        ColumnLayout {
            id: form
            width: parent.width
            spacing: Appearance.spacingSmall

            RowLayout {
                spacing: Appearance.spacingTiny
                CalendarWidgets.CalendarButton {
                    visible: !!root.original
                    icon: root.original?.completed ? "󰄬" : "󰄱"
                    foreground: Appearance.barPrimary
                    onClicked: CalendarService.toggleDone(root.editingId)
                }
                Field {
                    id: titleField
                    Layout.fillWidth: true
                    placeholder: I18n.tr("calendarAdd").arg(root.selectedLabel)
                    horizontalAlignment: TextInput.AlignLeft
                    leftPadding: Appearance.spacingMedium
                    KeyNavigation.tab: root.customAlert ? reminderField : timeField
                }
                CalendarWidgets.CalendarButton {
                    visible: root.timedFocus && !!root.original?.minutes && !root.original.completed
                    icon: root.original?.deadline ? "󰏤" : "󰐊"
                    hint: I18n.tr(root.original?.deadline ? "pause" : "calendarFocus")
                    background: Appearance.barPrimaryContainer
                    foreground: Appearance.barPrimaryContainerText
                    onClicked: CalendarService.toggleFocus(root.editingId)
                }
            }
            RowLayout {
                spacing: Appearance.spacingTiny
                CalendarWidgets.CalendarButton {
                    label: I18n.tr("calendarAllDay")
                    choice: true
                    chosen: root.allDay
                    onClicked: {
                        root.allDay = !root.allDay;
                        root.lead = root.allDay ? -1 : 0;
                    }
                }
                CalendarWidgets.CalendarTimeField {
                    id: timeField
                    visible: !root.allDay
                    onAccepted: root.submit()
                    KeyNavigation.tab: endField
                }
                TaskText { text: "–"; visible: !root.allDay }
                CalendarWidgets.CalendarTimeField {
                    id: endField
                    visible: !root.allDay
                    onAccepted: root.submit()
                }
                Item { Layout.fillWidth: true }
                CalendarWidgets.CalendarButton {
                    icon: "󰅁"
                    enabled: root.offset > 0
                    onClicked: root.offset--
                }
                TaskText {
                    text: I18n.tr("calendarUntil").arg(I18n.locale.toString(root.endDay, "M/d"))
                    font.pixelSize: Appearance.smallFontSize
                }
                CalendarWidgets.CalendarButton { icon: "󰅂"; onClicked: root.offset++ }
            }
            RowLayout {
                spacing: Appearance.spacingTiny
                TaskText {
                    text: I18n.tr("calendarAlert")
                    Layout.fillWidth: true
                }
                Repeater {
                    model: root.allDay ? [-1, 0] : [-1, 0, 5, 15, 60]
                    CalendarWidgets.CalendarButton {
                        required property int modelData
                        choice: true
                        chosen: root.lead === modelData
                        label: modelData < 0 ? I18n.tr("calendarSilent")
                            : !modelData ? I18n.tr(root.allDay ? "calendarCustomAlert" : "calendarAtStart")
                            : I18n.tr("calendarEarly").arg(modelData)
                        onClicked: {
                            root.lead = modelData;
                            if (root.customAlert) {
                                reminderField.forceActiveFocus();
                                reminderField.selectAll();
                            }
                        }
                    }
                }
                CalendarWidgets.CalendarTimeField {
                    id: reminderField
                    visible: root.customAlert
                    onAccepted: root.submit()
                }
            }
            RowLayout {
                spacing: Appearance.spacingSmall
                CalendarWidgets.CalendarButton {
                    label: I18n.tr("calendarEvent")
                    choice: true
                    chosen: !root.timedFocus
                    onClicked: root.timedFocus = false
                }
                CalendarWidgets.CalendarButton {
                    label: I18n.tr("calendarFocus")
                    choice: true
                    chosen: root.timedFocus
                    onClicked: root.timedFocus = true
                }
                Field {
                    id: durationField
                    visible: root.timedFocus
                    Layout.preferredWidth: Appearance.px(58)
                    maximumLength: 3
                    validator: IntValidator { bottom: 1; top: 180 }
                }
                TaskText {
                    visible: root.timedFocus
                    text: I18n.tr("minutes")
                    color: Appearance.barSubtext
                    font.pixelSize: Appearance.smallFontSize
                }
                TaskText {
                    visible: !!root.original?.deadline || !!root.original?.remaining
                    text: Dates.countdown(root.original?.remaining
                        || (root.original?.deadline ?? 0) - root.now.getTime())
                }
            }
            RowLayout {
                Field {
                    id: locationField
                    Layout.fillWidth: true
                    placeholder: I18n.tr("calendarLocation")
                    horizontalAlignment: TextInput.AlignLeft
                    leftPadding: Appearance.spacingMedium
                }
                Field {
                    id: noteField
                    Layout.fillWidth: true
                    placeholder: I18n.tr("calendarNote")
                    horizontalAlignment: TextInput.AlignLeft
                    leftPadding: Appearance.spacingMedium
                }
            }
            TaskText {
                visible: !root.validTime || !root.validAlert
                color: Appearance.barError
                text: !root.validAlert
                    ? I18n.tr(ShellSettings.use12HourClock ? "calendarInvalidAlert12" : "calendarInvalidAlert")
                    : I18n.tr("calendarInvalidTime")
                font.pixelSize: Appearance.smallFontSize
            }
            RowLayout {
                CalendarWidgets.CalendarButton {
                    visible: !!root.editingId
                    icon: "󰆴"
                    hint: I18n.tr("calendarRemove")
                    foreground: Appearance.barError
                    onClicked: {
                        CalendarService.removeTask(root.editingId);
                        root.clear();
                    }
                }
                Item { Layout.fillWidth: true }
                CalendarWidgets.CalendarButton {
                    label: I18n.tr("cancel")
                    onClicked: root.clear()
                }
                CalendarWidgets.CalendarButton {
                    label: I18n.tr("calendarSave")
                    enabled: root.canSave
                    background: Appearance.barPrimary
                    foreground: Appearance.barOnPrimary
                    onClicked: root.submit()
                }
            }
        }
    }
}
