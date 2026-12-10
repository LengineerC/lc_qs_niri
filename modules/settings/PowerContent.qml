pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.common
import qs.common.widgets
import qs.services

Item {
    id: root

    signal closeRequested

    readonly property string backend: BatteryService.powerDetails?.backend ?? ""
    readonly property var tlp: BatteryService.powerDetails?.tlp ?? ({})
    readonly property var thresholds: BatteryService.powerDetails?.thresholds ?? []
    readonly property bool checking: BatteryService.refreshingPowerDetails

    function tlpStatus() {
        if (BatteryService.powerDetailsFailed)
            return I18n.tr("powerReadFailed");
        if (!BatteryService.powerDetails)
            return I18n.tr("loading");
        if (!tlp.installed)
            return I18n.tr("tlpNotInstalled");
        switch (tlp.state) {
        case "enabled": return I18n.tr("tlpEnabled");
        case "disabled": return I18n.tr("tlpDisabled");
        default: return I18n.tr("unknown");
        }
    }

    Component.onCompleted: BatteryService.refreshPowerDetails()

    Timer {
        interval: 15000
        running: root.visible
        repeat: true
        onTriggered: BatteryService.refreshPowerDetails()
    }

    component PowerText: AppText {
        color: SettingsPalette.layer0Text
        font.pixelSize: Appearance.fontSize
    }

    component DetailText: PowerText {
        Layout.fillWidth: true
        color: SettingsPalette.subtext
        font.pixelSize: Appearance.smallFontSize
        wrapMode: Text.Wrap
    }

    component Card: SurfaceCard {
        useBarPalette: SettingsPalette.glassMode
    }

    component DetailRow: RowLayout {
        id: row

        required property string label
        required property string value

        Layout.fillWidth: true
        spacing: Appearance.spacingMedium

        DetailText {
            Layout.preferredWidth: 0
            text: row.label
        }
        PowerText {
            Layout.fillWidth: true
            Layout.preferredWidth: 0
            text: row.value
            horizontalAlignment: Text.AlignRight
            wrapMode: Text.Wrap
        }
    }

    SettingsPageHeader {
        id: header

        useBarPalette: SettingsPalette.glassMode
        height: implicitHeight
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Appearance.pagePadding
        }
        icon: "󰚥"
        title: I18n.tr("powerManagement")
        onCloseClicked: root.closeRequested()
    }

    Flickable {
        id: flickable

        property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: flickable }

        anchors {
            top: header.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: Appearance.px(5)
            leftMargin: Appearance.px(18)
            rightMargin: Appearance.px(10)
            bottomMargin: Appearance.px(14)
        }
        contentWidth: width
        contentHeight: cards.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }

        ColumnLayout {
            id: cards

            width: flickable.width - Appearance.px(10)
            spacing: Appearance.spacingMedium

            Card {
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacingMedium

                    Rectangle {
                        implicitWidth: Appearance.px(48)
                        implicitHeight: implicitWidth
                        radius: Appearance.cardRadius
                        color: SettingsPalette.primaryContainer

                        AppText {
                            anchors.centerIn: parent
                            text: BatteryService.powerIcon()
                            color: SettingsPalette.primaryContainerText
                            font.family: Appearance.iconFontFamily
                            font.pixelSize: Appearance.px(24)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.px(2)

                        PowerText {
                            text: I18n.tr(BatteryService.hasBattery ? "battery" : "power")
                            font.weight: Font.DemiBold
                        }

                        DetailText {
                            text: BatteryService.statusText
                                + (BatteryService.formatTime() ? " · " + BatteryService.formatTime() : "")
                        }
                    }

                    PowerText {
                        text: BatteryService.hasBattery ? BatteryService.percent + "%"
                            : I18n.tr("noBatteryDetected")
                        font.pixelSize: BatteryService.hasBattery
                            ? Appearance.px(25) : Appearance.smallFontSize
                        font.weight: Font.DemiBold
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Appearance.px(6)
                    visible: BatteryService.hasBattery
                    radius: height / 2
                    color: SettingsPalette.layer1
                    Accessible.role: Accessible.ProgressBar
                    Accessible.name: I18n.tr("battery") + " " + BatteryService.percent + "%"

                    Rectangle {
                        width: parent.width * BatteryService.percentage
                        height: parent.height
                        radius: parent.radius
                        color: BatteryService.low ? SettingsPalette.error : SettingsPalette.primary
                    }
                }

                DetailRow {
                    visible: BatteryService.hasBattery
                    label: I18n.tr("batteryCapacity")
                    value: BatteryService.capacityWh > 0
                        ? BatteryService.capacityWh.toFixed(1) + " Wh" : I18n.tr("unknown")
                }

                DetailRow {
                    visible: BatteryService.hasBattery
                    label: I18n.tr("batteryHealth")
                    value: BatteryService.healthAvailable
                        ? Math.round(BatteryService.health) + "%" : I18n.tr("unknown")
                }

                DetailRow {
                    visible: BatteryService.hasBattery && BatteryService.powerWatts > 0
                    label: I18n.tr("batteryPowerRate")
                    value: BatteryService.powerWatts.toFixed(1) + " W"
                }
            }

            Card {
                PowerText {
                    text: I18n.tr("powerProfile")
                    font.weight: Font.DemiBold
                }

                DetailText {
                    text: root.backend === "tlp" ? I18n.tr("powerBackendTlp")
                        : root.backend === "system" ? I18n.tr("powerBackendSystem")
                        : root.checking ? I18n.tr("loading") : I18n.tr("powerBackendUnavailable")
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacingSmall
                    visible: root.backend !== ""

                    Repeater {
                        model: BatteryService.profileOptions

                        delegate: ChoiceChip {
                            required property int modelData

                            useBarPalette: SettingsPalette.glassMode
                            label: BatteryService.profileLabel(modelData)
                            selected: BatteryService.profile === modelData
                            onChosen: BatteryService.setProfile(modelData)
                        }
                    }
                }

                DetailText {
                    visible: root.backend !== "" && BatteryService.degradationReason
                        !== PerformanceDegradationReason.None
                    text: I18n.tr("performanceLimited")
                        + PerformanceDegradationReason.toString(BatteryService.degradationReason)
                    color: SettingsPalette.error
                }
            }

            Card {
                RowLayout {
                    Layout.fillWidth: true

                    PowerText {
                        Layout.fillWidth: true
                        text: "TLP" + (root.tlp.version ? " " + root.tlp.version : "")
                        font.weight: Font.DemiBold
                    }

                    ActionButton {
                        compact: true
                        useBarPalette: SettingsPalette.glassMode
                        icon: "󰑐"
                        label: I18n.tr("refresh")
                        enabled: !root.checking
                        onClicked: BatteryService.refreshPowerDetails()
                    }
                }

                DetailText { text: root.tlpStatus() }

                DetailRow {
                    visible: !!root.tlp.service
                    label: I18n.tr("tlpService")
                    value: I18n.tr(({ active: "tlpServiceActive", inactive: "tlpServiceInactive",
                        failed: "tlpServiceFailed", activating: "loading" })[root.tlp.service] ?? "unknown")
                }

                DetailText {
                    visible: root.tlp.installed === true && root.backend !== "tlp"
                    text: I18n.tr("tlpProfilesHint")
                }

                DetailText {
                    visible: root.tlp.installed === false
                    text: I18n.tr("tlpInstallHint")
                }
            }

            Card {
                visible: root.thresholds.length > 0

                PowerText {
                    text: I18n.tr("chargeThresholds")
                    font.weight: Font.DemiBold
                }

                Repeater {
                    model: root.thresholds

                    delegate: DetailRow {
                        required property var modelData

                        label: modelData.name
                        value: [
                            modelData.start === null ? "" : I18n.tr("chargeStart") + " " + modelData.start + "%",
                            modelData.stop === null ? "" : I18n.tr("chargeStop") + " " + modelData.stop + "%"
                        ].filter(Boolean).join(" · ")
                    }
                }
            }
        }
    }
}
