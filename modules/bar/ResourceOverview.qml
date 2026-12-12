pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services

GridLayout {
    id: root

    required property BarPalette colors
    required property bool active
    required property bool compact
    readonly property color usageSurface: Appearance.mix(colors.layer3, colors.secondaryContainer, 0.24)
    readonly property int inset: Appearance.px(compact ? 10 : 14)
    readonly property int dialSize: Appearance.px(compact ? 72 : 92)
    readonly property int titleSize: Appearance.px(compact ? 15 : 17)
    readonly property var filesystem: ResourceService.selectedFilesystem
    readonly property real networkMaximum: Math.max(1024, ...downloadHistory, ...uploadHistory)
    property var downloadHistory: []
    property var uploadHistory: []
    readonly property int historyLimit: Math.max(2, Math.round(30000 / ResourceService.updateInterval))

    columns: 2
    uniformCellWidths: true
    columnSpacing: Appearance.px(10)
    rowSpacing: Appearance.px(compact ? 7 : 10)

    function diskText(bytes) {
        const value = Math.max(0, Number(bytes) || 0);
        const units = ["B", "KiB", "MiB", "GiB", "TiB", "PiB"];
        let unitIndex = 0;
        let scaledValue = value;
        while (scaledValue >= 1024 && unitIndex < units.length - 1) {
            scaledValue /= 1024;
            unitIndex += 1;
        }
        if (unitIndex === 0)
            return Math.round(scaledValue) + " " + units[unitIndex];
        return scaledValue.toFixed(1) + " " + units[unitIndex];
    }

    function clearHistory() {
        downloadHistory = [];
        uploadHistory = [];
    }

    function appendSample(history, rate) {
        const value = Math.max(0, rate);
        if (history.length === historyLimit && history.every(sample => sample === value))
            return history;
        return history.slice(1 - historyLimit).concat(value);
    }

    function recordSample() {
        downloadHistory = appendSample(downloadHistory, ResourceService.downloadBytesPerSecond);
        uploadHistory = appendSample(uploadHistory, ResourceService.uploadBytesPerSecond);
    }

    onActiveChanged: {
        if (!active)
            clearHistory();
        else if (ResourceService.previousNetworkStats)
            recordSample();
    }

    Connections {
        target: ResourceService
        enabled: root.active
        function onNetworkInterfaceChanged() { root.clearHistory(); }
        function onNetworkSampled() { root.recordSample(); }
    }

    component Label: AppText {
        color: root.colors.layer1Text
        font.pixelSize: Appearance.smallFontSize
        elide: Text.ElideRight
    }

    component Symbol: AppText {
        color: root.colors.primary
        font.family: Appearance.iconFontFamily
        font.pixelSize: Appearance.px(17)
        font.weight: Font.Normal
    }

    component UsageCard: Rectangle {
        id: card

        required property real value
        required property color accent
        required property string icon
        required property string title
        required property string description
        required property string detail
        property bool available: true
        property string temperature: ""
        readonly property color ink: available && value >= 0.9 ? root.colors.error : accent

        Layout.preferredWidth: 1
        Layout.fillWidth: true
        implicitHeight: root.dialSize + root.inset * 2
        radius: Appearance.featureRadius
        color: root.usageSurface

        RowLayout {
            anchors.fill: parent
            anchors.margins: root.inset
            spacing: root.inset

            ResourceArc {
                Layout.preferredWidth: root.dialSize
                Layout.preferredHeight: root.dialSize
                value: card.value
                accent: card.ink
                animate: root.active
                available: card.available

                Label {
                    anchors.centerIn: parent
                    text: card.available ? Math.round(card.value * 100) + "%" : "—"
                    color: root.colors.layer0Text
                    font.pixelSize: Math.round(root.dialSize * 0.22)
                    font.weight: Font.Bold
                }
                Symbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    text: card.icon
                    color: card.ink
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: Appearance.px(root.compact ? 3 : 5)
                Layout.bottomMargin: Appearance.px(root.compact ? 3 : 5)
                spacing: Appearance.px(root.compact ? 3 : 5)

                Label {
                    Layout.fillWidth: true
                    text: card.title
                    color: root.colors.layer0Text
                    font.pixelSize: root.titleSize
                    font.weight: Font.DemiBold
                }

                Label {
                    Layout.fillWidth: true
                    id: descriptionLabel
                    Layout.fillHeight: true
                    verticalAlignment: Text.AlignVCenter
                    text: card.description
                    font.pixelSize: Appearance.fontSize
                    wrapMode: Text.WordWrap
                    maximumLineCount: root.compact ? 1 : 2
                    HoverHandler { id: descriptionHover }
                    StyledToolTip {
                        visible: descriptionHover.hovered && descriptionLabel.truncated
                        useBarPalette: root.colors.enabled
                        text: card.description
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.px(5)

                    Symbol {
                        visible: !!card.temperature
                        text: "󰓅"
                        color: card.ink
                    }

                    Label {
                        Layout.fillWidth: true
                        text: card.detail
                        color: card.ink
                        font.weight: Font.DemiBold
                    }

                    Symbol {
                        visible: !!card.temperature
                        text: "󰔏"
                        color: temperatureLabel.color
                    }
                    Label {
                        id: temperatureLabel
                        visible: !!card.temperature
                        text: card.temperature
                        color: ResourceService.temperatureAvailable && ResourceService.cpuTemperature >= 85
                            ? root.colors.error : root.colors.layer1Text
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    UsageCard {
        title: "CPU"
        icon: "󰻠"
        value: ResourceService.cpuUsage
        accent: root.colors.primary
        description: ResourceService.cpuModel
        detail: ResourceService.cpuFrequencyGhz > 0
            ? ResourceService.cpuFrequencyGhz.toFixed(2) + " GHz" : "— GHz"
        temperature: ResourceService.temperatureAvailable
            ? Math.round(ResourceService.cpuTemperature) + "°C" : "—°C"
    }

    UsageCard {
        title: I18n.tr("memory")
        icon: "󰍛"
        value: ResourceService.memoryUsage
        available: ResourceService.memoryTotalKb > 0
        accent: root.colors.tertiary
        description: I18n.tr("used") + "  " + (available
            ? ResourceService.formatBytesFromKb(ResourceService.memoryUsedKb) + " / "
                + ResourceService.formatBytesFromKb(ResourceService.memoryTotalKb) : "—")
        detail: I18n.tr("available") + "  " + (available
            ? ResourceService.formatBytesFromKb(ResourceService.memoryAvailableKb) : "—")
    }

    component DiskSwitch: Rectangle {
        id: button
        required property int direction
        implicitWidth: Appearance.px(root.compact ? 22 : 26)
        implicitHeight: implicitWidth
        radius: width / 2
        color: diskMouse.containsMouse ? root.colors.layer1Active : root.colors.layer1

        Symbol {
            anchors.centerIn: parent
            text: button.direction < 0 ? "󰅁" : "󰅂"
            font.pixelSize: Appearance.px(14)
        }
        MouseArea {
            id: diskMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ResourceService.selectFilesystemRelative(button.direction)
        }
    }

    Rectangle {
        id: disk
        readonly property real usage: root.filesystem?.usage ?? 0
        readonly property color ink: usage >= 0.9 ? root.colors.error : root.colors.primary

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: Appearance.px(root.compact ? 86 : 106)
        radius: Appearance.normalRadius
        color: root.colors.layer2

        WheelHandler {
            enabled: ResourceService.filesystems.length > 1
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                ResourceService.selectFilesystemRelative(event.angleDelta.y < 0 ? 1 : -1);
                event.accepted = true;
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.inset
            spacing: Appearance.px(4)

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.px(6)

                Symbol { text: "󰋊"; color: disk.ink }
                Label {
                    Layout.fillWidth: true
                    text: root.filesystem ? I18n.tr("disk") + "  " + root.filesystem.target
                        : I18n.tr("noFilesystems")
                    color: root.colors.layer0Text
                    font.pixelSize: Appearance.fontSize
                    font.weight: Font.DemiBold
                    elide: Text.ElideMiddle
                }
                Label {
                    text: root.filesystem ? (disk.usage * 100).toFixed(1) + "%" : "—"
                    color: disk.ink
                    font.pixelSize: Appearance.fontSize
                    font.weight: Font.Bold
                }

                RowLayout {
                    visible: ResourceService.filesystems.length > 1
                    spacing: Appearance.px(5)
                    DiskSwitch { direction: -1 }
                    Label {
                        text: (ResourceService.selectedFilesystemIndex + 1) + "/"
                            + ResourceService.filesystems.length
                    }
                    DiskSwitch { direction: 1 }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Appearance.px(root.compact ? 7 : 10)
                radius: height / 2
                color: Appearance.withAlpha(disk.ink, 0.15)
                Rectangle {
                    property real progress: Math.round(disk.usage * 1000) / 1000
                    visible: !!root.filesystem
                    width: parent.width * progress
                    height: parent.height
                    radius: height / 2
                    color: disk.ink
                    Behavior on progress {
                        enabled: root.active
                        NumberAnimation {
                            duration: Appearance.spatialDuration
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacingSmall
                Label {
                    Layout.fillWidth: true
                    text: root.filesystem ? root.filesystem.filesystemType.toLocaleUpperCase()
                        + " · " + root.filesystem.source : ResourceService.filesystemError
                    elide: Text.ElideMiddle
                }
                Label {
                    visible: !!root.filesystem
                    text: I18n.tr("used") + "  " + root.diskText(root.filesystem?.usedBytes)
                        + " / " + root.diskText(root.filesystem?.totalBytes)
                }
            }
        }
    }

    TextMetrics {
        id: downloadLabel
        text: I18n.tr("download")
        font.family: Appearance.fontFamily
        font.pixelSize: Appearance.smallFontSize
        font.weight: Appearance.fontWeight
    }

    TextMetrics {
        id: uploadLabel
        text: I18n.tr("upload")
        font: downloadLabel.font
    }

    component NetworkRate: RowLayout {
        id: row
        required property string icon
        required property string label
        required property color accent
        required property real rate
        required property var history

        Layout.fillWidth: true
        spacing: Appearance.px(6)
        Symbol { text: row.icon; color: row.accent }
        Label {
            Layout.preferredWidth: Math.max(downloadLabel.advanceWidth, uploadLabel.advanceWidth)
            text: row.label
        }
        Label {
            Layout.preferredWidth: Appearance.px(105)
            text: ResourceService.formatRate(row.rate)
            color: root.colors.layer0Text
            font.pixelSize: Appearance.fontSize
            font.weight: Font.DemiBold
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Appearance.px(11)
        }

        ResourceSparkline {
            Layout.fillWidth: true
            Layout.preferredHeight: Appearance.px(root.compact ? 18 : 23)
            samples: row.history
            maximum: root.networkMaximum
            lineColor: row.accent
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.fillHeight: true
        radius: Appearance.normalRadius
        color: root.colors.layer2

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.inset
            spacing: Appearance.px(4)

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.px(6)
                Symbol { text: "󰛳" }
                Label {
                    text: I18n.tr("networkSpeed")
                    color: root.colors.layer0Text
                    font.pixelSize: Appearance.fontSize
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    text: ResourceService.networkInterface || I18n.tr("unknown")
                    horizontalAlignment: Text.AlignRight
                }
            }
            NetworkRate {
                icon: "󰁅"
                label: I18n.tr("download")
                accent: root.colors.primary
                rate: ResourceService.downloadBytesPerSecond
                history: root.downloadHistory
            }
            NetworkRate {
                icon: "󰁝"
                label: I18n.tr("upload")
                accent: root.colors.tertiary
                rate: ResourceService.uploadBytesPerSecond
                history: root.uploadHistory
            }
        }
    }
}
