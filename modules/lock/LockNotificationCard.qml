pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

LockCard {
    id: root

    readonly property var privateEntries:
        NotificationService.unreadEntries.slice(0, 4)
    readonly property int unreadCount:
        NotificationService.unreadCount

    function formatTime(timestamp) {
        const date = new Date(Number(timestamp));
        if (Number.isNaN(date.getTime()))
            return "";
        const now = new Date();
        if (date.toDateString() === now.toDateString())
            return I18n.locale.toString(date, "HH:mm");
        return I18n.locale.toString(date, "MM/dd");
    }

    headerIcon: "󰂚"
    headerTitle: I18n.tr("notifications")
    headerAccessories: [
        AppText {
            visible: root.unreadCount > 0
            text: root.unreadCount.toString()
            color: Appearance.barPrimary
            font.pixelSize: Appearance.px(14)
            font.weight: Font.DemiBold
            Accessible.name: I18n.tr("newNotificationCount").arg(root.unreadCount)
        },
        Rectangle {
            implicitWidth: privacyRow.implicitWidth
                + Appearance.px(14)
            implicitHeight: Appearance.px(24)
            radius: Appearance.fullRadius
            color: Appearance.barLayer2
            Accessible.name: I18n.tr("private")

            RowLayout {
                id: privacyRow
                anchors.centerIn: parent
                spacing: Appearance.px(5)

                AppText {
                    text: "󰌾"
                    color: Appearance.barLayer1Text
                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(12)
                    }
                }

                AppText {
                    visible: root.width >= Appearance.px(275)
                    text: I18n.tr("private")
                    color: Appearance.barLayer1Text
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                        weight: Font.DemiBold
                    }
                }
            }
        }
    ]

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.px(9)

        AppText {
            Layout.fillWidth: true
            visible: root.unreadCount > 0
            text: I18n.tr("notificationContentHidden")
            color: Appearance.barLayer1Text
            wrapMode: Text.Wrap
            font {
                family: Appearance.fontFamily
                pixelSize: Appearance.smallFontSize
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.centerIn: parent
                visible: root.privateEntries.length === 0
                spacing: Appearance.spacingSmall

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: Appearance.px(54)
                    implicitHeight: implicitWidth
                    radius: Appearance.px(19)
                    color: Appearance.barLayer2

                    AppText {
                        anchors.centerIn: parent
                        text: "󰂛"
                        color: Appearance.barPrimary
                        font.family: Appearance.iconFontFamily
                        font.pixelSize: Appearance.px(25)
                        font.weight: Font.Normal
                    }
                }

                AppText {
                    Layout.alignment: Qt.AlignHCenter
                    text: I18n.tr("noUnreadNotifications")
                    color: Appearance.barLayer1Text
                    font.pixelSize: Appearance.fontSize
                }
            }

            ListView {
                id: privateList

                readonly property real rowHeight: Math.min(Appearance.px(48),
                    Math.max(Appearance.px(28), (height - spacing * Math.max(0, count - 1))
                        / Math.max(1, count)))

                anchors.fill: parent
                visible: root.privateEntries.length > 0
                interactive: false
                clip: true
                spacing: Appearance.px(6)
                model: root.privateEntries

                delegate: Rectangle {
                    id: notificationDelegate

                    required property var modelData

                    width: privateList.width
                    height: privateList.rowHeight
                    radius: Appearance.smallRadius
                    color: Appearance.barLayer2

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Appearance.px(8)
                            rightMargin: Appearance.px(8)
                        }
                        spacing: Appearance.px(10)

                        Rectangle {
                            implicitWidth: Appearance.px(25)
                            implicitHeight: implicitWidth
                            radius: Appearance.px(9)
                            color: Appearance.barPrimaryContainer

                            TextMetrics {
                                id: lockMetrics
                                text: lockGlyph.text
                                font: lockGlyph.font
                                renderType: lockGlyph.renderType
                            }

                            AppText {
                                id: lockGlyph
                                anchors.verticalCenter: parent.verticalCenter
                                // Center the lock outline independently of the font's side bearings.
                                x: (parent.width - lockMetrics.tightBoundingRect.width) / 2
                                    - lockMetrics.tightBoundingRect.x
                                text: "󰌾"
                                color: Appearance.barPrimaryContainerText
                                font {
                                    family: Appearance.iconFontFamily
                                    weight: Font.Normal
                                    pixelSize: Appearance.px(16)
                                }
                            }
                        }

                        AppText {
                            Layout.fillWidth: true
                            text: notificationDelegate.modelData?.appName
                                || I18n.tr("unknownApplication")
                            color: Appearance.barLayer0Text
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fontSize
                            font.weight: Font.DemiBold
                        }

                        AppText {
                            text: root.formatTime(
                                notificationDelegate.modelData
                                    ?.timestamp)
                            color: Appearance.barSubtext
                            font {
                                family: Appearance.fontFamily
                                pixelSize: Appearance.smallFontSize
                            }
                        }
                    }
                }
            }
        }
    }
}
