pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets

Rectangle {
    id: root

    required property var notificationEntry
    property bool historical: false

    signal activated
    signal secondaryAction

    implicitHeight: contentLayout.implicitHeight + Appearance.spacingMedium * 2
    radius: Appearance.panelRadius
    color: cardArea.containsMouse ? Appearance.barLayer1Hover
        : historical ? Appearance.barLayer1
        : Appearance.mix(Appearance.barLayer1, Appearance.barPrimaryContainer, 0.32)

    function timeText() {
        const date = new Date(notificationEntry.timestamp);
        const minutes = Math.floor(Math.max(0, Date.now() - date.getTime()) / 60000);
        if (minutes < 1)
            return I18n.tr("justNow");
        if (minutes < 60)
            return I18n.tr("minutesAgo").arg(minutes);
        if (minutes < 1440)
            return I18n.tr("hoursAgo").arg(Math.floor(minutes / 60));
        return I18n.locale.toString(date, "MM-dd HH:mm");
    }

    MouseArea {
        id: cardArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }

    RowLayout {
        id: contentLayout
        anchors.fill: parent
        anchors.margins: Appearance.spacingMedium
        spacing: Appearance.spacingMedium

        NotificationAvatar {
            Layout.alignment: Qt.AlignTop
            implicitSize: Appearance.px(42)
            notificationEntry: root.notificationEntry
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.px(3)

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.px(6)

                Rectangle {
                    visible: !root.historical
                    implicitWidth: Appearance.px(7)
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: Appearance.barPrimary
                }

                AppText {
                    Layout.fillWidth: true
                    text: root.notificationEntry.appName || I18n.tr("unknownApplication")
                    textFormat: Text.PlainText
                    color: root.historical ? Appearance.barLayer1Text : Appearance.barPrimary
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.smallFontSize
                    font.weight: Font.DemiBold
                }

                AppText {
                    text: root.timeText()
                    color: Appearance.barLayer1Text
                    font.pixelSize: Appearance.smallFontSize
                }
            }

            AppText {
                Layout.fillWidth: true
                text: root.notificationEntry.summary || I18n.tr("notification")
                textFormat: Text.PlainText
                color: Appearance.barLayer0Text
                elide: Text.ElideRight
                maximumLineCount: 1
                font.pixelSize: Appearance.fontSize
                font.weight: Font.DemiBold
            }

            AppText {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.notificationEntry.body
                textFormat: Text.PlainText
                color: Appearance.barLayer1Text
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: 2
                font.pixelSize: Appearance.smallFontSize
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: Appearance.compactControlHeight
            implicitHeight: implicitWidth
            radius: width / 2
            color: actionArea.containsMouse
                ? (root.historical ? Appearance.barErrorContainer : Appearance.barPrimary)
                : (root.historical ? "transparent" : Appearance.barLayer1)

            AppText {
                anchors.centerIn: parent
                text: root.historical ? "󰆴" : "󰄬"
                color: root.historical
                    ? (actionArea.containsMouse ? Appearance.barOnErrorContainer : Appearance.barSubtext)
                    : (actionArea.containsMouse ? Appearance.barOnPrimary : Appearance.barPrimary)
                font.family: Appearance.iconFontFamily
                font.weight: Font.Normal
                font.pixelSize: Appearance.px(15)
            }

            MouseArea {
                id: actionArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.secondaryAction()
            }
        }
    }
}
