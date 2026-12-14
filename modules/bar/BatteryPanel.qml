pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.common
import qs.common.widgets
import qs.services

Item {
    id: root

    signal closeRequested

    Component.onCompleted: BatteryService.refreshBattery()

    readonly property color accent: BatteryService.low ? Appearance.barError : Appearance.barPrimary
    readonly property string remaining: BatteryService.formatTime()
    readonly property string status: {
        if (!BatteryService.hasBattery)
            return BatteryService.pluggedIn ? I18n.tr("connectedToPower") : I18n.tr("unknownStatus");
        switch (BatteryService.state) {
        case UPowerDeviceState.Charging: return I18n.tr("batteryCharging");
        case UPowerDeviceState.Discharging: return I18n.tr("batteryDischarging");
        case UPowerDeviceState.FullyCharged: return I18n.tr("batteryFull");
        default: return BatteryService.statusText;
        }
    }

    implicitWidth: Appearance.px(420)
    implicitHeight: contentColumn.implicitHeight + Appearance.panelPadding * 2

    component PanelText: AppText {
        color: Appearance.barLayer1Text
        font.pixelSize: Appearance.fontSize
        elide: Text.ElideRight
    }

    component ProfileButton: Rectangle {
        id: profileButton
        required property int modelData
        readonly property bool selected: BatteryService.profile === modelData
        readonly property color ink: selected ? Appearance.barOnPrimary : Appearance.barLayer1Text

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Appearance.px(58)
        radius: Appearance.panelRadius
        color: selected ? Appearance.barPrimary
            : profileMouse.containsMouse ? Appearance.barLayer1Hover : "transparent"

        Column {
            anchors.centerIn: parent
            width: parent.width - Appearance.spacingSmall
            spacing: Appearance.px(3)

            AppText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: BatteryService.profileIcon(profileButton.modelData)
                color: profileButton.selected ? profileButton.ink : Appearance.barPrimary
                font.family: Appearance.iconFontFamily
                font.weight: Font.Normal
                font.pixelSize: Appearance.px(20)
            }

            PanelText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: BatteryService.profileLabel(profileButton.modelData)
                color: profileButton.ink
                font.pixelSize: Appearance.smallFontSize
                font.weight: profileButton.selected ? Font.DemiBold : Appearance.fontWeight
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: Appearance.px(10)
            }
        }

        MouseArea {
            id: profileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: BatteryService.setProfile(profileButton.modelData)
        }
    }

    ColumnLayout {
        id: contentColumn

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Appearance.panelPadding
        spacing: Appearance.px(10)

        PopupHeader {
            useBarPalette: true
            showDivider: false
            icon: BatteryService.powerIcon()
            iconColor: root.accent
            title: BatteryService.panelTitle

            ActionButton {
                useBarPalette: true
                compact: true
                radius: height / 2
                icon: "󰒓"
                label: I18n.tr("powerManagement")
                onClicked: {
                    root.closeRequested();
                    SettingsLauncher.openPower();
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacingTiny

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: summary.implicitHeight + Appearance.panelPadding * 2
                radius: Appearance.featureRadius
                bottomLeftRadius: BatteryService.hasBattery ? Appearance.detailRadius : radius
                bottomRightRadius: bottomLeftRadius
                color: BatteryService.low
                    ? Appearance.mix(Appearance.barLayer2, Appearance.barErrorContainer, 0.42)
                    : Appearance.mix(Appearance.barLayer3, Appearance.barSecondaryContainer, 0.32)

                RowLayout {
                    id: summary
                    anchors.fill: parent
                    anchors.margins: Appearance.panelPadding
                    spacing: Appearance.spacingLarge

                    ResourceArc {
                        visible: BatteryService.hasBattery
                        Layout.preferredWidth: Appearance.px(96)
                        Layout.preferredHeight: Appearance.px(96)
                        value: BatteryService.percentage
                        accent: root.accent

                        PanelText {
                            anchors.centerIn: parent
                            text: BatteryService.percent + "%"
                            color: Appearance.barLayer0Text
                            font.pixelSize: Appearance.px(23)
                            font.weight: Font.Bold
                        }
                        AppText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            text: BatteryService.pluggedIn ? "󰚥" : "󰚦"
                            color: root.accent
                            font.family: Appearance.iconFontFamily
                            font.weight: Font.Normal
                            font.pixelSize: Appearance.px(18)
                        }
                    }

                    Rectangle {
                        visible: !BatteryService.hasBattery
                        implicitWidth: Appearance.px(54)
                        implicitHeight: implicitWidth
                        radius: width / 2
                        color: Appearance.barPrimaryContainer
                        AppText {
                            anchors.centerIn: parent
                            text: "󰚥"
                            color: Appearance.barPrimaryContainerText
                            font.family: Appearance.iconFontFamily
                            font.pixelSize: Appearance.px(26)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.px(5)

                        PanelText {
                            Layout.fillWidth: true
                            text: root.status
                            color: Appearance.barLayer0Text
                            font.pixelSize: Appearance.px(21)
                            font.weight: Font.Bold
                        }

                        PanelText {
                            Layout.fillWidth: true
                            visible: !BatteryService.hasBattery || (!!root.remaining && !BatteryService.fullyCharged)
                            text: !BatteryService.hasBattery ? I18n.tr("noBatteryDetected")
                                : I18n.tr(BatteryService.charging ? "batteryTimeToFull" : "batteryTimeLeft")
                                    .arg(root.remaining)
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                        }

                        RowLayout {
                            visible: BatteryService.hasBattery && BatteryService.powerWatts > 0
                            spacing: Appearance.spacingTiny
                            AppText {
                                text: "󱐋"
                                color: root.accent
                                font.family: Appearance.iconFontFamily
                                font.weight: Font.Normal
                                font.pixelSize: Appearance.px(15)
                            }
                            PanelText {
                                text: BatteryService.powerWatts.toFixed(1) + " W"
                                color: root.accent
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }

            RowLayout {
                visible: BatteryService.hasBattery
                Layout.fillWidth: true
                spacing: Appearance.spacingTiny

                Repeater {
                    model: 2
                    delegate: Rectangle {
                        id: metric

                        required property int index
                        readonly property bool health: index === 1
                        readonly property bool warning: health && BatteryService.healthAvailable && BatteryService.health < 80
                        readonly property string value: {
                            if (health)
                                return BatteryService.healthAvailable ? Math.round(BatteryService.health) + "%" : I18n.tr("unknown");
                            return BatteryService.capacityWh > 0 ? BatteryService.capacityWh.toFixed(1) + " Wh" : I18n.tr("unknown");
                        }

                        bottomLeftRadius: health ? radius : Appearance.featureRadius
                        bottomRightRadius: health ? Appearance.featureRadius : radius

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: Math.max(Appearance.px(68), metricRow.implicitHeight + Appearance.px(20))
                        radius: Appearance.detailRadius
                        color: Appearance.barLayer2

                        RowLayout {
                            id: metricRow
                            anchors.fill: parent
                            anchors.margins: Appearance.px(10)
                            spacing: Appearance.spacingSmall

                            Rectangle {
                                implicitWidth: Appearance.controlHeight
                                implicitHeight: implicitWidth
                                radius: width / 2
                                color: metric.warning ? Appearance.barErrorContainer : Appearance.barLayer1
                                AppText {
                                    anchors.centerIn: parent
                                    text: metric.health ? "󰓙" : "󰁹"
                                    color: metric.warning ? Appearance.barOnErrorContainer : Appearance.barPrimary
                                    font.family: Appearance.iconFontFamily
                                    font.weight: Font.Normal
                                    font.pixelSize: Appearance.px(19)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Appearance.px(2)
                                PanelText {
                                    Layout.fillWidth: true
                                    text: I18n.tr(metric.health ? "batteryHealth" : "batteryCapacity")
                                    font.pixelSize: Appearance.smallFontSize
                                }
                                PanelText {
                                    Layout.fillWidth: true
                                    text: metric.value
                                    color: metric.warning ? Appearance.barError : Appearance.barLayer0Text
                                    font.pixelSize: Appearance.largeFontSize
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }
                }
            }
        }

        PanelText {
            Layout.leftMargin: Appearance.spacingTiny
            Layout.topMargin: Appearance.spacingTiny
            text: I18n.tr("powerProfile")
            color: Appearance.barLayer0Text
            font.weight: Font.DemiBold
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: profiles.implicitHeight + Appearance.px(10)
            radius: Appearance.featureRadius
            color: Appearance.barLayer2

            RowLayout {
                id: profiles
                anchors.fill: parent
                anchors.margins: Appearance.px(5)
                spacing: Appearance.spacingTiny

                Repeater {
                    model: BatteryService.profileOptions
                    delegate: ProfileButton {}
                }
            }
        }

        PanelText {
            visible: BatteryService.degradationReason !== PerformanceDegradationReason.None
            Layout.fillWidth: true
            text: I18n.tr("performanceLimited")
                + PerformanceDegradationReason.toString(BatteryService.degradationReason)
            color: Appearance.barError
            wrapMode: Text.WordWrap
            font.pixelSize: Appearance.smallFontSize
        }
    }
}
