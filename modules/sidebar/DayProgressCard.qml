pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.common

ClippingRectangle {
    id: root

    property bool active: true
    property date now: new Date()

    readonly property real secondsOfDay:
        now.getHours() * 3600
            + now.getMinutes() * 60
            + now.getSeconds()
            + now.getMilliseconds() / 1000
    readonly property real dayProgress:
        Math.max(0, Math.min(1, secondsOfDay / 86400))
    readonly property int firstDayOfWeek:
        ShellSettings.calendarWeekStart >= 0
            ? ShellSettings.calendarWeekStart
            : Number(I18n.locale.firstDayOfWeek)
    readonly property real weekProgress: {
        // JavaScript 和 Locale 都使用周日 = 0 的星期编号。
        const elapsedDays = (now.getDay()
            - firstDayOfWeek + 7) % 7;
        return (elapsedDays + dayProgress) / 7;
    }
    readonly property real decimalHour: secondsOfDay / 3600
    readonly property string periodLabel: {
        if (decimalHour >= 5 && decimalHour < 8)
            return I18n.tr("dawn");
        if (decimalHour >= 8 && decimalHour < 17.5)
            return I18n.tr("daytime");
        if (decimalHour >= 17.5 && decimalHour < 20)
            return I18n.tr("dusk");
        return I18n.tr("night");
    }
    readonly property string periodIcon:
        scene.sunUp ? "󰖙" : "󰖔"

    readonly property color sceneText: "#fcfdff"
    readonly property color sceneSubtext: "#e2ffffff"

    function percentText(value): string {
        return Math.floor(Math.max(0, Math.min(1, value)) * 100) + "%";
    }

    Layout.fillWidth: true
    implicitHeight: Appearance.px(184)
    radius: Appearance.featureRadius
    color: scene.zenith

    DayProgressBackdrop {
        id: scene
        anchors.fill: parent
        active: root.active
        hour: root.now.getHours() + root.now.getMinutes() / 60
    }

    Timer {
        interval: 1000
        running: root.active && root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: forceActiveFocus()
    }

    ColumnLayout {
        // Keep text and controls outside the rounded background texture.
        parent: root
        z: 1
        anchors {
            fill: parent
            margins: Appearance.px(17)
            topMargin: Appearance.px(11)
        }
        spacing: 0

        Item {
            Layout.fillWidth: true
            implicitHeight: clockLabel.height + dateLabel.height

            SidebarText {
                id: clockLabel
                width: Math.min(implicitWidth, parent.width * 0.62,
                    periodBadge.x - Appearance.px(8))
                text: Qt.formatDateTime(root.now, ShellSettings.timeFormat)
                color: root.sceneText
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: Appearance.px(14)
                elide: Text.ElideRight
                font {
                    family: Appearance.monospaceFontFamily
                    pixelSize: Appearance.px(34)
                    weight: Font.Bold
                }
            }

            Rectangle {
                id: periodBadge
                anchors.top: parent.top
                anchors.right: parent.right
                // Leave room for the sidebar edit button when this card is first.
                anchors.rightMargin: Appearance.px(6)
                implicitWidth: periodRow.implicitWidth + Appearance.px(16)
                implicitHeight: Appearance.px(23)
                radius: height / 2
                color: Appearance.withAlpha(scene.forest, 0.50)

                RowLayout {
                    id: periodRow
                    anchors.centerIn: parent
                    spacing: Appearance.px(5)

                    SidebarText {
                        text: root.periodIcon
                        color: scene.glow
                        font {
                            family: Appearance.iconFontFamily
                            weight: Font.Normal
                            pixelSize: Appearance.px(13)
                        }
                    }

                    SidebarText {
                        text: root.periodLabel
                        color: root.sceneText
                        font.pixelSize: Appearance.px(11)
                        font.weight: Font.Medium
                    }
                }
            }

            SidebarText {
                id: dateLabel
                x: Appearance.px(2)
                y: clockLabel.height
                width: Math.min(implicitWidth, parent.width * 0.60)
                text: I18n.locale.toString(root.now, ShellSettings.dateFormat)
                color: root.sceneSubtext
                elide: Text.ElideRight
                font.pixelSize: Appearance.px(12)
                font.weight: Font.Medium
            }
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.px(20)

            ProgressStat {
                Layout.fillWidth: true
                label: I18n.tr("dayProgress")
                value: root.dayProgress
            }

            ProgressStat {
                Layout.fillWidth: true
                label: I18n.tr("weekProgress")
                value: root.weekProgress
            }
        }
    }

    component ProgressStat: ColumnLayout {
        id: progressStat

        required property string label
        required property real value

        spacing: Appearance.spacingTiny

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.px(5)

            SidebarText {
                Layout.fillWidth: true
                text: progressStat.label
                color: root.sceneSubtext
                elide: Text.ElideRight
                font {
                    family: Appearance.fontFamily
                    pixelSize: Appearance.px(11)
                    weight: Font.Medium
                }
            }

            SidebarText {
                text: root.percentText(progressStat.value)
                color: root.sceneText
                font {
                    family: Appearance.monospaceFontFamily
                    pixelSize: Appearance.px(11)
                    weight: Font.DemiBold
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Appearance.px(5)
            radius: Appearance.fullRadius
            color: Appearance.withAlpha(root.sceneText, 0.2)

            Rectangle {
                width: parent.width * Math.max(0,
                    Math.min(1, progressStat.value))
                height: parent.height
                radius: parent.radius
                color: scene.glow

                Behavior on width {
                    NumberAnimation {
                        duration: Appearance.spatialDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }
}
