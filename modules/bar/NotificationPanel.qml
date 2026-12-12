pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services

Item {
    id: root

    signal closeRequested
    property bool active: visible
    property bool contentReady: false

    // Wait for the popup to settle before creating avatars. Keep the list in
    // place during the exit animation until StyledPopup unloads the panel.
    onActiveChanged: if (active) contentReady = true
    Component.onCompleted: contentReady = active

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.panelPadding
        spacing: Appearance.px(10)

        PopupHeader {
            useBarPalette: true
            showDivider: false
            icon: "󰂚"
            title: I18n.tr("notifications")
            onCloseClicked: root.closeRequested()

            ActionButton {
                useBarPalette: true
                compact: true
                radius: height / 2
                selected: NotificationService.doNotDisturb
                outlined: false
                icon: selected ? "󰄬" : "󰂛"
                label: I18n.tr("doNotDisturb")
                onClicked: ShellSettings.doNotDisturb = !ShellSettings.doNotDisturb
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Appearance.featureRadius
            color: Appearance.barLayer2

            FadingViewport {
                anchors.fill: parent
                anchors.margins: Appearance.px(10)
                radius: Appearance.panelRadius
                fadeFlickable: notificationList

                ListView {
                    id: notificationList

                    property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: notificationList }
                    readonly property real rowWidth: width - (contentHeight > height ? Appearance.px(8) : 0)

                    anchors.fill: parent
                    clip: true
                    spacing: Appearance.px(5)
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: 0
                    reuseItems: true
                    model: root.contentReady ? NotificationService.centerEntries : []

                    Controls.ScrollBar.vertical: Controls.ScrollBar {
                        policy: Controls.ScrollBar.AsNeeded
                    }

                    delegate: Column {
                        id: groupRow
                        required property var modelData
                        required property int index

                        readonly property bool startsSection: index === 0
                            || (index > 0 && modelData.read && !notificationList.model[index - 1]?.read)
                        width: notificationList.rowWidth
                        spacing: Appearance.px(6)

                        Loader {
                            width: parent.width
                            active: groupRow.startsSection
                            visible: active
                            height: active ? Appearance.controlHeight : 0
                            sourceComponent: RowLayout {
                                id: header
                                readonly property bool history: groupRow.modelData.read

                                spacing: Appearance.spacingSmall
                                height: Appearance.controlHeight

                                AppText {
                                    Layout.leftMargin: Appearance.spacingSmall
                                    text: I18n.tr(header.history ? "notificationHistory" : "unreadNotifications")
                                    color: Appearance.barLayer0Text
                                    font.pixelSize: Appearance.fontSize
                                    font.weight: Font.DemiBold
                                }

                                CountBadge {
                                    count: header.history ? NotificationService.historyEntries.length : NotificationService.unreadCount
                                    accent: header.history ? Appearance.barLayer1Text : Appearance.barPrimary
                                }

                                Item { Layout.fillWidth: true }

                                ActionButton {
                                    useBarPalette: true
                                    compact: true
                                    radius: height / 2
                                    icon: header.history ? "󰆴" : "󰄬"
                                    label: I18n.tr(header.history ? "clearHistory" : "markAllRead")
                                    destructive: header.history
                                    onClicked: {
                                        if (header.history)
                                            NotificationService.clearHistory();
                                        else
                                            NotificationService.markAllRead();
                                    }
                                }
                            }
                        }

                        NotificationCenterCard {
                            width: parent.width
                            notificationEntry: groupRow.modelData
                            historical: groupRow.modelData.read
                            onActivated: NotificationService.activate(groupRow.modelData)
                            onSecondaryAction: {
                                if (groupRow.modelData.read)
                                    NotificationService.removeEntry(groupRow.modelData.notificationId);
                                else
                                    NotificationService.markRead(groupRow.modelData.notificationId);
                            }
                        }
                    }
                }
            }

            Column {
                visible: root.contentReady && notificationList.count === 0
                anchors.centerIn: parent
                spacing: Appearance.spacingMedium

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Appearance.px(58)
                    height: width
                    radius: width / 2
                    color: Appearance.barLayer1

                    AppText {
                        anchors.centerIn: parent
                        text: NotificationService.doNotDisturb ? "󰂛" : "󰂚"
                        color: Appearance.barPrimary
                        font.family: Appearance.iconFontFamily
                        font.pixelSize: Appearance.px(26)
                    }
                }
                AppText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: I18n.tr("noUnreadNotifications")
                    color: Appearance.barLayer1Text
                    font.pixelSize: Appearance.fontSize
                }
            }
        }
    }
}
