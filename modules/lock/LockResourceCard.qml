pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services

LockCard {
    id: root

    headerIcon: "󰍛"
    headerTitle: I18n.tr("systemResources")

    readonly property var filesystem: ResourceService.selectedFilesystem
    readonly property bool dense: height < Appearance.px(246) || width < Appearance.px(290)
    readonly property bool spacious: height >= Appearance.px(334) && width >= Appearance.px(390)
    readonly property int gap: Appearance.px(dense ? 5 : spacious ? 15 : 9)
    readonly property int labelSize: Appearance.px(dense ? 12 : spacious ? 16 : 14)

    function percentage(value) {
        return Math.round(value * 100) + "%";
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.gap

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.fillHeight: true
            spacing: root.gap

            UsageDial {
                icon: "󰻠"
                label: "CPU"
                accent: Appearance.barPrimary
                value: ResourceService.cpuUsage
                detailIcon: "󰔏"
                detail: ResourceService.temperatureAvailable
                    ? Math.round(ResourceService.cpuTemperature) + "°C" : "—°C"
            }

            UsageDial {
                icon: "󰍛"
                label: diameter < Appearance.px(110) && I18n.language === "en_US"
                    ? "RAM" : I18n.tr("memory")
                accent: Appearance.barTertiary
                available: ResourceService.memoryTotalKb > 0
                value: ResourceService.memoryUsage
                detail: !available ? "—"
                    : ResourceService.formatBytesFromKb(ResourceService.memoryUsedKb)
                        + (root.spacious ? " / " + ResourceService.formatBytesFromKb(
                            ResourceService.memoryTotalKb) : "")
            }
        }

        Rectangle {
            id: disk

            readonly property real usage: root.filesystem?.usage ?? 0
            readonly property color accent: usage >= 0.9 ? Appearance.barError : Appearance.barPrimary
            readonly property int inset: Appearance.px(root.dense ? 0 : root.spacious ? 16 : 10)

            Layout.fillWidth: true
            implicitHeight: Appearance.px(root.dense ? 30 : root.spacious ? 74 : 48)
            radius: Appearance.panelRadius
            color: root.dense ? "transparent" : ShellSettings.barFrostedGlass
                ? Appearance.barLayer2 : Appearance.mix(Appearance.barLayer0, Appearance.barPrimary, 0.09)

            ColumnLayout {
                anchors.verticalCenter: parent.verticalCenter
                x: disk.inset
                width: parent.width - 2 * disk.inset
                spacing: Appearance.px(root.dense ? 4 : root.spacious ? 10 : 6)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.px(root.dense ? 5 : 8)

                    AppText {
                        text: "󰋊"
                        color: disk.accent
                        font.family: Appearance.iconFontFamily
                        font.pixelSize: root.labelSize + Appearance.px(2)
                        font.weight: Font.Normal
                    }

                    AppText {
                        Layout.fillWidth: true
                        text: I18n.tr("disk") + (root.filesystem?.target ? " · " + root.filesystem.target : "")
                        color: Appearance.barLayer0Text
                        elide: Text.ElideMiddle
                        font.pixelSize: root.labelSize
                        font.weight: Font.DemiBold
                    }

                    AppText {
                        visible: root.spacious && (root.filesystem?.totalBytes ?? 0) > 0
                        text: ResourceService.formatBytes(root.filesystem?.usedBytes, 0)
                            + " / " + ResourceService.formatBytes(root.filesystem?.totalBytes, 0)
                        color: Appearance.barLayer1Text
                        font.pixelSize: Appearance.px(14)
                    }

                    AppText {
                        text: root.filesystem ? root.percentage(disk.usage) : "—"
                        color: disk.accent
                        font.pixelSize: root.labelSize + Appearance.px(2)
                        font.weight: Font.Bold
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Appearance.px(root.dense ? 5 : root.spacious ? 10 : 7)
                    radius: height / 2
                    color: Appearance.withAlpha(disk.accent, 0.15)

                    Rectangle {
                        property real progress: Math.round(disk.usage * 100) / 100
                        visible: !!root.filesystem
                        height: parent.height
                        width: parent.width * progress
                        radius: height / 2
                        color: disk.accent

                        Behavior on progress {
                            enabled: root.visible && !!root.filesystem
                            NumberAnimation {
                                duration: Appearance.spatialDuration
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Appearance.px(root.dense ? 21 : root.spacious ? 52 : 36)
            Layout.maximumHeight: Layout.preferredHeight
            spacing: root.gap

            NetworkRate {
                icon: "󰁅"
                label: I18n.tr("download")
                accent: Appearance.barPrimary
                rate: ResourceService.downloadBytesPerSecond
            }

            Rectangle {
                implicitWidth: 1
                implicitHeight: Appearance.px(root.dense ? 14 : root.spacious ? 32 : 24)
                color: Appearance.barOutline
            }

            NetworkRate {
                icon: "󰁝"
                label: I18n.tr("upload")
                accent: Appearance.barTertiary
                rate: ResourceService.uploadBytesPerSecond
            }
        }
    }

    component UsageDial: Item {
        id: dial

        required property string icon
        required property string label
        required property real value
        required property color accent
        required property string detail
        property string detailIcon: ""
        property bool available: true

        readonly property color ink: available && value >= 0.9 ? Appearance.barError : accent
        readonly property real diameter: Math.min(width, height, Appearance.px(178))
        Layout.preferredWidth: 1
        Layout.fillWidth: true
        Layout.fillHeight: true

        // The 90° opening below each dial leaves room for its secondary reading.
        Item {
            anchors.centerIn: parent
            width: dial.diameter
            height: width

            ResourceArc {
                anchors.fill: parent
                value: dial.value
                available: dial.available
                accent: dial.ink
            }

            RowLayout {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -dial.diameter * 0.16
                spacing: Appearance.px(5)

                AppText {
                    visible: dial.diameter >= Appearance.px(138)
                    text: dial.icon
                    color: dial.ink
                    font.family: Appearance.iconFontFamily
                    font.pixelSize: root.labelSize + Appearance.px(1)
                    font.weight: Font.Normal
                }

                AppText {
                    text: dial.label
                    color: Appearance.barLayer1Text
                    font.pixelSize: root.labelSize
                    font.weight: Font.DemiBold
                }
            }

            AppText {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: dial.diameter * 0.06
                text: dial.available ? root.percentage(dial.value) : "—"
                color: Appearance.barLayer0Text
                font.pixelSize: Math.round(dial.diameter * 0.215)
                font.weight: Font.Bold
            }
        }

        RowLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: dial.diameter * 0.46
            width: Math.min(implicitWidth, dial.width, dial.diameter * 0.89)
            spacing: Appearance.px(3)

            AppText {
                visible: !!dial.detailIcon
                text: dial.detailIcon
                color: dial.accent
                font.family: Appearance.iconFontFamily
                font.pixelSize: root.labelSize
                font.weight: Font.Normal
            }

            AppText {
                Layout.fillWidth: true
                text: dial.detail
                color: Appearance.barLayer1Text
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: Appearance.px(10)
                font.pixelSize: Appearance.px(root.dense ? 11 : root.spacious ? 15 : 13)
                font.weight: Font.Medium
            }
        }
    }

    component NetworkRate: Item {
        id: network

        required property string icon
        required property color accent
        required property string label
        required property real rate

        Layout.preferredWidth: 1
        Layout.fillWidth: true
        Layout.fillHeight: true
        Accessible.name: label + " " + ResourceService.formatRate(rate)

        RowLayout {
            anchors.centerIn: parent
            width: Math.min(network.width, Appearance.px(root.dense ? 99 : root.spacious ? 164 : 132))
            spacing: Appearance.px(root.dense ? 3 : 9)

            Rectangle {
                implicitWidth: Appearance.px(root.dense ? 16 : root.spacious ? 39 : 29)
                implicitHeight: implicitWidth
                radius: width / 2
                color: root.dense ? "transparent" : Appearance.withAlpha(network.accent, 0.13)

                AppText {
                    anchors.centerIn: parent
                    text: network.icon
                    color: network.accent
                    font.family: Appearance.iconFontFamily
                    font.pixelSize: Appearance.px(root.dense ? 15 : root.spacious ? 23 : 18)
                    font.weight: Font.Normal
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                AppText {
                    visible: !root.dense
                    text: network.label
                    color: Appearance.barLayer1Text
                    font.pixelSize: Appearance.px(root.spacious ? 14 : 12)
                }

                AppText {
                    Layout.fillWidth: true
                    text: ResourceService.formatRate(network.rate)
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Appearance.px(root.dense ? 9 : 11)
                    color: Appearance.barLayer0Text
                    font.pixelSize: Appearance.px(root.dense ? 12 : root.spacious ? 18 : 14)
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
