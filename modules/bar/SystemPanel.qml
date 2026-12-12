pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell.Bluetooth
import qs.common
import qs.common.widgets
import qs.services
import "." as SystemWidgets

Item {
    id: root

    property bool embedded: false
    property bool useBarPalette: !embedded
        || ShellSettings.barFrostedGlass
    readonly property color secondaryText: embedded ? SettingsPalette.subtext : panelPalette.subtext
    property bool active: visible
    property string outputName: ""
    property string expandedSection: embedded ? "wifi" : ""
    property bool wifiPasswordVisible: false
    property BluetoothDevice bluetoothDetailsDevice: null
    readonly property string wifiAction: SystemService.wifiConnecting
        ? I18n.tr(SystemService.wifiDisconnecting ? "disconnecting" : "connecting") : ""
    readonly property BluetoothDevice busyDevice: SystemService.bluetoothDevices.find(
        device => SystemService.bluetoothAction(device)) ?? null
    readonly property real pixelRatio: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property var brightnessState:
        BrightnessService.stateFor(outputName)
    signal closeRequested

    BarPalette {
        id: panelPalette
        enabled: root.useBarPalette
    }

    function submitWifiPassword() {
        const ssid = SystemService.passwordRequestedSsid;
        if (!ssid || !wifiPassword.text || SystemService.wifiConnecting)
            return;
        SystemService.connectWifi(ssid, wifiPassword.text);
    }

    function wifiDetailRows(details) {
        const rows = [
            { label: I18n.tr("securityType"),
                value: details.security || I18n.tr("openNetwork") },
            { label: I18n.tr("signalStrength"),
                value: details.strength !== undefined
                    ? details.strength + "%" : "" },
            { label: I18n.tr("networkBand"),
                value: SystemService.wifiBand(details.frequency) },
            { label: I18n.tr("networkChannel"), value: details.channel },
            { label: I18n.tr("linkSpeed"), value: details.rate },
            { label: I18n.tr("bssid"), value: details.bssid },
            { label: I18n.tr("networkAdapter"), value: details.device },
            { label: I18n.tr("ipv4Address"), value: details.ipv4Address },
            { label: I18n.tr("ipv4Gateway"), value: details.ipv4Gateway },
            { label: I18n.tr("dnsServers"), value: details.ipv4Dns },
            { label: I18n.tr("ipv6Address"), value: details.ipv6Address },
            { label: I18n.tr("macAddress"), value: details.macAddress },
            { label: I18n.tr("mtu"), value: details.mtu }
        ];
        return rows.filter(row => String(row.value ?? "").length > 0
            && row.value !== "—");
    }

    function bluetoothDetailRows(device) {
        if (!device)
            return [];
        const battery = SystemService.bluetoothBatteryLevel(device);
        const rows = [
            { label: I18n.tr("macAddress"), value: device.address },
            { label: I18n.tr("bluetoothAdapter"), value: device.adapter?.name },
            { label: I18n.tr("bluetoothPairingStatus"), value: device.pairing
                ? I18n.tr("pairing") : device.paired || device.bonded
                    ? I18n.tr("paired") : I18n.tr("bluetoothNotPaired") },
            { label: I18n.tr("bluetoothTrustStatus"), value: device.trusted
                ? I18n.tr("bluetoothTrusted") : I18n.tr("bluetoothNotTrusted") },
            { label: I18n.tr("bluetoothBattery"),
                value: battery < 0 ? "" : Math.round(battery * 100) + "%" }
        ];
        return rows.filter(row => row.value);
    }

    function toggleBluetoothDetails(device) {
        bluetoothDetailsDevice = bluetoothDetailsDevice === device ? null : device;
        if (bluetoothDetailsDevice)
            bluetoothDetailsScroll.restart();
    }

    Timer {
        id: bluetoothDetailsScroll

        interval: 32
        onTriggered: {
            if (!bluetoothDetailsCard.visible)
                return;
            const top = bluetoothDetailsCard.mapToItem(scroll.contentItem, 0, 0).y;
            scroll.contentY = Math.max(0, Math.min(top, scroll.contentHeight - scroll.height));
        }
    }

    onActiveChanged: {
        if (active)
            BrightnessService.refresh();
    }
    onOutputNameChanged: {
        if (active)
            BrightnessService.refresh();
    }

    Connections {
        target: SystemService

        function onPasswordRequestedSsidChanged() {
            wifiPassword.clear();
            root.wifiPasswordVisible = false;
            if (SystemService.passwordRequestedSsid) {
                Qt.callLater(() => {
                    if (!root.active || root.expandedSection !== "wifi"
                            || !SystemService.passwordRequestedSsid)
                        return;
                    wifiPassword.forceActiveFocus();
                    scroll.contentY = Math.max(0,
                        scroll.contentHeight - scroll.height);
                });
            }
        }

        function onWifiConnectTargetSsidChanged() {
            if (!SystemService.wifiConnecting)
                return;
            // Submitting the password removes the editor below the list.
            Qt.callLater(() => {
                if (!root.active || root.expandedSection !== "wifi")
                    return;
                for (let i = 0; i < wifiRows.count; ++i) {
                    const row = wifiRows.itemAt(i);
                    if (!row?.busy)
                        continue;
                    const top = row.mapToItem(scroll.contentItem, 0, 0).y;
                    if (top < scroll.contentY || top + row.height > scroll.contentY + scroll.height)
                        scroll.contentY = Math.max(0, Math.min(top - Appearance.spacingMedium,
                            scroll.contentHeight - scroll.height));
                    break;
                }
            });
        }
    }

    implicitWidth: Appearance.px(650)
    implicitHeight: panelColumn.implicitHeight + Appearance.px(24)

    component PanelText: AppText {
        color: panelPalette.layer1Text
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.fontSize
        }
    }

    component ControlSlider: SegmentedSlider {
        Layout.fillWidth: true
        useBarPalette: root.useBarPalette
    }

    component SummaryCard: Rectangle {
        id: card

        required property string icon
        required property string title
        property string subtitle: ""
        property bool active: false
        property bool expandable: false
        property bool expanded: false
        signal iconClicked
        signal bodyClicked

        Layout.fillWidth: true
        implicitHeight: Appearance.px(70)
        radius: Appearance.normalRadius
        color: bodyArea.containsMouse
            ? panelPalette.layer1Hover
            : card.active ? Appearance.mix(root.embedded ? SettingsPalette.card : panelPalette.layer3,
                panelPalette.primaryContainer, root.embedded ? 0.45 : 0.24)
            : root.embedded ? SettingsPalette.card : panelPalette.layer2
        border.width: card.expanded ? 1 : 0
        border.color: panelPalette.primary

        Rectangle {
            id: iconButton
            anchors {
                left: parent.left
                leftMargin: Appearance.px(9)
                verticalCenter: parent.verticalCenter
            }
            width: Appearance.px(46)
            height: width
            radius: Appearance.px(15)
            color: iconArea.containsMouse
                ? panelPalette.layer1Active
                : card.active
                    ? panelPalette.primaryContainer : panelPalette.layer1
            scale: iconArea.pressed ? 0.9 : 1

            AppText {
                anchors.centerIn: parent
                text: card.icon
                color: card.active
                    ? panelPalette.primaryContainerText : root.secondaryText
                font {
                    family: Appearance.iconFontFamily
                    weight: Font.Normal
                    pixelSize: Appearance.px(25)
                }
            }

            MouseArea {
                id: iconArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: card.iconClicked()
            }

            Behavior on color {
                ColorAnimation {
                    duration: Appearance.fastDuration
                }
            }

            Behavior on scale {
                NumberAnimation {
                    duration: Appearance.fastDuration
                    easing.type: Easing.OutCubic
                }
            }
        }

        Column {
            anchors {
                left: iconButton.right
                right: expandIcon.visible ? expandIcon.left : parent.right
                leftMargin: Appearance.px(12)
                rightMargin: Appearance.px(10)
                verticalCenter: parent.verticalCenter
            }
            spacing: Appearance.px(2)

            PanelText {
                width: parent.width
                text: card.title
                elide: Text.ElideRight
                color: panelPalette.layer0Text
                font.pixelSize: Appearance.fontSize + Appearance.px(1)
            }
            PanelText {
                width: parent.width
                text: card.subtitle
                elide: Text.ElideRight
                color: root.secondaryText
                font.pixelSize: Appearance.smallFontSize
            }
        }

        AppText {
            id: expandIcon

            visible: card.expandable
            anchors {
                right: parent.right
                rightMargin: Appearance.px(12)
                verticalCenter: parent.verticalCenter
            }
            text: "󰅀"
            rotation: card.expanded ? 90 : 0
            color: root.secondaryText
            font {
                family: Appearance.iconFontFamily
                weight: Font.Normal
                pixelSize: Appearance.px(15)
            }

            Behavior on rotation {
                NumberAnimation {
                    duration: Appearance.fastDuration
                    easing.type: Easing.OutCubic
                }
            }
        }

        MouseArea {
            id: bodyArea
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: iconButton.right
                right: parent.right
            }
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: card.bodyClicked()
        }
    }

    SettingsPageHeader {
        id: settingsHeader
        visible: root.embedded
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Appearance.pagePadding
        useBarPalette: root.useBarPalette
        icon: "󰛳"
        title: I18n.tr("networkDevices")
        onCloseClicked: root.closeRequested()
    }

    FadingViewport {
        id: scrollViewport
        y: root.embedded ? settingsHeader.y + settingsHeader.height + Appearance.spacingMedium : 0

        // Match the viewport to whole device pixels before sampling its layer.
        width: Math.floor(root.width * root.pixelRatio) / root.pixelRatio
        height: Math.max(0, Math.floor((root.height - y) * root.pixelRatio) / root.pixelRatio)
        radius: Appearance.normalRadius
        fadeFlickable: scroll
        layer.smooth: true
    }

    Flickable {
        id: scroll
        parent: scrollViewport
        property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: scroll; }
        anchors.fill: parent
        contentWidth: width
        contentHeight: root.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Controls.ScrollBar.vertical: Controls.ScrollBar {
            policy: Controls.ScrollBar.AsNeeded
        }

        ColumnLayout {
            id: panelColumn
            x: Appearance.pagePadding
            y: root.embedded ? 0 : Appearance.px(12)
            width: scroll.width - 2 * x
            spacing: Appearance.spacingMedium

            PopupHeader {
                useBarPalette: root.useBarPalette
                visible: !root.embedded
                showDivider: false
                icon: "󰒓"
                title: I18n.tr("networkDevices")
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacingMedium

                ControlSlider {
                    from: 0
                    to: 1
                    value: SystemService.volume
                    valueText: Math.round(value * 100) + "%"
                    iconText: SystemService.volumeIcon()
                    iconColor: SystemService.muted
                        ? root.secondaryText : panelPalette.layer1Text
                    onMoved: SystemService.setVolume(value)
                    onIconActivated: SystemService.toggleMute()
                }

                ControlSlider {
                    from: 0
                    to: 1
                    value: SystemService.microphoneVolume
                    valueText: Math.round(value * 100) + "%"
                    iconText: SystemService.microphoneIcon()
                    iconColor: SystemService.microphoneMuted
                        ? root.secondaryText : panelPalette.layer1Text
                    onMoved: SystemService.setMicrophoneVolume(value)
                    onIconActivated:
                        SystemService.toggleMicrophoneMute()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: brightnessContent.implicitHeight
                    + Appearance.px(15)
                radius: Appearance.normalRadius
                color: root.embedded ? SettingsPalette.card : panelPalette.layer2

                ColumnLayout {
                    id: brightnessContent

                    anchors {
                        fill: parent
                        leftMargin: Appearance.px(12)
                        rightMargin: Appearance.px(12)
                        topMargin: Appearance.px(8)
                        bottomMargin: Appearance.px(7)
                    }
                    spacing: Appearance.px(2)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            PanelText {
                                Layout.fillWidth: true
                                text: I18n.tr("brightness") + " · "
                                    + (root.outputName || I18n.tr("unknown"))
                                color: panelPalette.layer0Text
                                elide: Text.ElideRight
                            }

                            PanelText {
                                Layout.fillWidth: true
                                text: root.brightnessState.error
                                    || root.brightnessState.reason
                                visible: text.length > 0
                                color: root.brightnessState.error
                                    ? panelPalette.error
                                    : root.secondaryText
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.smallFontSize
                            }
                        }

                    }

                    ControlSlider {
                        Layout.fillWidth: true
                        from: 1
                        to: 100
                        stepSize: 1
                        enabled: root.brightnessState.available
                        value: root.brightnessState.available
                            ? root.brightnessState.percent : 1
                        valueText: root.brightnessState.available
                            ? Math.round(value) + "%" : "—"
                        iconText: "󰃠"
                        iconColor: root.brightnessState.available
                            ? panelPalette.layer1Text : root.secondaryText
                        onMoved: BrightnessService.setBrightness(
                            root.outputName, value)
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                uniformCellWidths: true
                columnSpacing: Appearance.px(9)
                rowSpacing: Appearance.px(9)

                SummaryCard {
                    icon: SystemService.wifiEnabled
                        ? SystemService.wifiIcon() : "󰤭"
                    title: SystemService.wifiEnabled
                        ? (SystemService.activeWifiSsid
                            || I18n.tr("wifiEnabled"))
                        : I18n.tr("wifiDisabled")
                    subtitle: root.wifiAction
                        ? root.wifiAction + " " + SystemService.wifiConnectTargetSsid
                        : SystemService.activeWifiSsid
                        ? SystemService.wifiStrength + "%"
                        : I18n.tr("clickNetworks")
                    active: SystemService.wifiEnabled
                    expandable: true
                    expanded: root.expandedSection === "wifi"
                    onIconClicked: SystemService.toggleWifi()
                    onBodyClicked: {
                        root.expandedSection =
                            root.expandedSection === "wifi" ? "" : "wifi";
                        if (root.expandedSection === "wifi")
                            SystemService.refreshWifi(true);
                    }
                }

                SummaryCard {
                    icon: "󰂯"
                    title: SystemService.bluetoothEnabled
                        ? I18n.tr("bluetoothEnabled")
                        : I18n.tr("bluetoothDisabled")
                    subtitle: root.busyDevice
                        ? I18n.tr(SystemService.bluetoothAction(root.busyDevice)) + " "
                            + (root.busyDevice.name || root.busyDevice.deviceName)
                        : SystemService.connectedBluetoothName || I18n.tr("clickDevices")
                    active: SystemService.bluetoothEnabled
                    expandable: true
                    expanded: root.expandedSection === "bluetooth"
                    onIconClicked: SystemService.toggleBluetooth()
                    onBodyClicked: {
                        root.expandedSection =
                            root.expandedSection === "bluetooth" ? "" : "bluetooth";
                        if (root.expandedSection === "bluetooth")
                            SystemService.setBluetoothDiscovering(true);
                    }
                }

                SummaryCard {
                    icon: SystemService.volumeIcon()
                    title: SystemService.sinkName
                    subtitle: SystemService.muted
                        ? I18n.tr("muted")
                        : Math.round(SystemService.volume * 100) + "%"
                    active: !SystemService.muted
                    expandable: true
                    expanded: root.expandedSection === "audioOutput"
                    onIconClicked: SystemService.toggleMute()
                    onBodyClicked: {
                        root.expandedSection =
                            root.expandedSection === "audioOutput"
                                ? "" : "audioOutput";
                    }
                }

                SummaryCard {
                    icon: SystemService.microphoneIcon()
                    title: SystemService.sourceName
                    subtitle: SystemService.microphoneMuted
                        ? I18n.tr("microphoneDisabled")
                        : Math.round(SystemService.microphoneVolume * 100) + "%"
                    active: !SystemService.microphoneMuted
                    expandable: true
                    expanded: root.expandedSection === "audioInput"
                    onIconClicked: SystemService.toggleMicrophoneMute()
                    onBodyClicked: {
                        root.expandedSection =
                            root.expandedSection === "audioInput"
                                ? "" : "audioInput";
                    }
                }

                SummaryCard {
                    Layout.columnSpan: 2
                    enabled: SystemService.locationAvailable
                        && !SystemService.locationBusy
                    opacity: SystemService.locationAvailable ? 1 : 0.55
                    icon: "󰍎"
                    title: I18n.tr("locationServices")
                    subtitle: SystemService.locationBusy
                        ? I18n.tr("loading") + "…"
                        : !SystemService.locationAvailable
                            ? I18n.tr("locationUnavailable")
                            : SystemService.locationEnabled
                                ? I18n.tr("locationEnabled")
                                : I18n.tr("locationDisabled")
                    active: SystemService.locationEnabled
                    onIconClicked: SystemService.toggleLocation()
                    onBodyClicked: SystemService.toggleLocation()
                }
            }

            Rectangle {
                visible: root.expandedSection === "wifi"
                Layout.fillWidth: true
                implicitHeight: wifiColumn.implicitHeight + Appearance.px(20)
                radius: Appearance.normalRadius
                color: root.embedded ? SettingsPalette.card : panelPalette.layer1

                ColumnLayout {
                    id: wifiColumn
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Appearance.spacingMedium
                    }
                    spacing: Appearance.spacingSmall

                    RowLayout {
                        Layout.fillWidth: true
                        PanelText {
                            Layout.fillWidth: true
                            text: I18n.tr("wifiNetworks")
                            color: panelPalette.layer0Text
                            font.weight: Font.DemiBold
                        }
                        PanelText {
                            text: SystemService.wifiScanning
                                ? I18n.tr("scanning") : "󰑐"
                            color: panelPalette.primary
                            MouseArea {
                                anchors.fill: parent
                                onClicked: SystemService.refreshWifi(true)
                            }
                        }
                    }

                    Repeater {
                        id: wifiRows
                        model: SystemService.wifiNetworks.slice(0, 8)
                        delegate: Rectangle {
                            id: wifiRow
                            required property var modelData
                            readonly property bool busy: SystemService.wifiConnectTargetSsid === modelData.ssid
                            readonly property bool failed: SystemService.wifiFailedSsid === modelData.ssid
                            readonly property bool selected: SystemService.passwordRequestedSsid === modelData.ssid
                            Layout.fillWidth: true
                            implicitHeight: Appearance.px(54)
                            radius: Appearance.controlRadius
                            color: busy || selected || wifiMouse.pressed
                                ? Appearance.mix(panelPalette.layer2, panelPalette.primary, 0.12)
                                : wifiMouse.containsMouse ? panelPalette.layer1Hover : panelPalette.layer2
                            border.width: busy || selected || modelData.active ? 2
                                : SystemService.wifiDetailsSsid
                                    === modelData.ssid ? 1 : 0
                            border.color: failed ? panelPalette.error : panelPalette.primary
                            RowLayout {
                                anchors {
                                    fill: parent
                                    margins: Appearance.spacingMedium
                                }
                                SystemWidgets.SystemConnectionIcon {
                                    busy: wifiRow.busy
                                    icon: SystemService.wifiIcon(modelData.strength)
                                    color: panelPalette.primary
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    PanelText {
                                        Layout.fillWidth: true
                                        text: modelData.ssid
                                        elide: Text.ElideRight
                                        color: panelPalette.layer0Text
                                    }
                                    PanelText {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: wifiRow.busy ? root.wifiAction
                                            : wifiRow.failed ? I18n.tr(SystemService.wifiDisconnecting
                                                ? "disconnectionFailed" : "connectionFailed")
                                            : wifiRow.selected ? I18n.tr("wifiPasswordHint")
                                            : (modelData.active
                                                ? I18n.tr("connected") + " · " : "")
                                            + (modelData.secure
                                                ? I18n.tr("secure") + " · " : "")
                                            + modelData.strength + "%"
                                        color: wifiRow.failed ? panelPalette.error
                                            : wifiRow.busy || wifiRow.selected ? panelPalette.primary
                                            : root.secondaryText
                                        font.pixelSize: Appearance.smallFontSize
                                    }
                                }

                                Rectangle {
                                    id: wifiDetailsButton

                                    Layout.preferredWidth: Appearance.px(34)
                                    Layout.preferredHeight: Appearance.px(34)
                                    radius: Appearance.fullRadius
                                    color: SystemService.wifiDetailsSsid
                                            === modelData.ssid
                                        ? panelPalette.primaryContainer
                                        : wifiDetailsMouse.containsMouse
                                            ? panelPalette.layer1Active
                                            : "transparent"

                                    AppText {
                                        anchors.centerIn: parent
                                        text: "󰋼"
                                        color: SystemService.wifiDetailsSsid
                                                === modelData.ssid
                                            ? panelPalette.primaryContainerText
                                            : root.secondaryText
                                        font {
                                            family: Appearance.iconFontFamily
                                            weight: Font.Normal
                                            pixelSize: Appearance.px(17)
                                        }
                                    }

                                    MouseArea {
                                        id: wifiDetailsMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: SystemService.toggleWifiDetails(
                                            modelData.ssid)
                                    }
                                }
                            }
                            MouseArea {
                                id: wifiMouse
                                anchors {
                                    top: parent.top
                                    bottom: parent.bottom
                                    left: parent.left
                                    right: parent.right
                                    rightMargin: Appearance.px(54)
                                }
                                enabled: !SystemService.wifiConnecting
                                hoverEnabled: enabled
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.BusyCursor
                                onClicked: SystemService.connectWifi(modelData.ssid)
                            }
                        }
                    }

                    Rectangle {
                        visible: SystemService.wifiDetailsSsid !== ""
                        Layout.fillWidth: true
                        implicitHeight: wifiDetailsColumn.implicitHeight
                            + Appearance.px(20)
                        radius: Appearance.cardRadius
                        color: panelPalette.layer2
                        border.width: 1
                        border.color: panelPalette.outline

                        ColumnLayout {
                            id: wifiDetailsColumn

                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: Appearance.spacingMedium
                            }
                            spacing: Appearance.spacingSmall

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Appearance.spacingSmall

                                Rectangle {
                                    Layout.preferredWidth: Appearance.px(38)
                                    Layout.preferredHeight: Appearance.px(38)
                                    radius: Appearance.fullRadius
                                    color: panelPalette.primaryContainer

                                    AppText {
                                        anchors.centerIn: parent
                                        text: SystemService.wifiIcon(
                                            SystemService.wifiDetails.strength)
                                        color: panelPalette.primaryContainerText
                                        font {
                                            family: Appearance.iconFontFamily
                                            weight: Font.Normal
                                            pixelSize: Appearance.px(19)
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    PanelText {
                                        Layout.fillWidth: true
                                        text: SystemService.wifiDetailsSsid
                                        color: panelPalette.layer0Text
                                        elide: Text.ElideRight
                                        font.weight: Font.DemiBold
                                    }

                                    PanelText {
                                        text: SystemService.wifiConnectTargetSsid === SystemService.wifiDetailsSsid
                                            ? root.wifiAction
                                            : SystemService.wifiDetails.active
                                            ? I18n.tr("connected") + " · "
                                                + I18n.tr("networkDetails")
                                            : I18n.tr("networkDetails")
                                        color: SystemService.wifiDetails.active
                                            ? panelPalette.primary
                                            : root.secondaryText
                                        font.pixelSize:
                                            Appearance.smallFontSize
                                    }
                                }

                                PanelText {
                                    visible: SystemService.wifiDetailsLoading
                                    text: I18n.tr("loading") + "…"
                                    color: root.secondaryText
                                    font.pixelSize: Appearance.smallFontSize
                                }

                                Rectangle {
                                    Layout.preferredWidth: Appearance.px(32)
                                    Layout.preferredHeight: Appearance.px(32)
                                    radius: Appearance.fullRadius
                                    color: closeWifiDetailsMouse.containsMouse
                                        ? panelPalette.layer1Active
                                        : "transparent"

                                    AppText {
                                        anchors.centerIn: parent
                                        text: "󰅖"
                                        color: root.secondaryText
                                        font {
                                            family: Appearance.iconFontFamily
                                            weight: Font.Normal
                                            pixelSize: Appearance.px(16)
                                        }
                                    }

                                    MouseArea {
                                        id: closeWifiDetailsMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: SystemService.hideWifiDetails()
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 1
                                color: panelPalette.outline
                                opacity: 0.7
                            }

                            SystemWidgets.SystemDetailGrid {
                                Layout.fillWidth: true
                                rows: root.wifiDetailRows(SystemService.wifiDetails)
                                labelColor: root.secondaryText
                                valueColor: panelPalette.layer0Text
                            }
                        }
                    }

                    Rectangle {
                        visible: SystemService.passwordRequestedSsid !== ""
                        Layout.fillWidth: true
                        implicitHeight: wifiPasswordColumn.implicitHeight
                            + Appearance.px(20)
                        radius: Appearance.cardRadius
                        color: panelPalette.layer2
                        border.width: 1
                        border.color: wifiPassword.activeFocus
                            ? panelPalette.primary : panelPalette.outline

                        ColumnLayout {
                            id: wifiPasswordColumn

                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: Appearance.spacingMedium
                            }
                            spacing: Appearance.spacingSmall

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Appearance.spacingSmall

                                AppText {
                                    text: "󰌾"
                                    color: panelPalette.primary
                                    font {
                                        family: Appearance.iconFontFamily
                                        weight: Font.Normal
                                        pixelSize: Appearance.px(19)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    PanelText {
                                        Layout.fillWidth: true
                                        text: I18n.tr("wifiPassword")
                                        color: panelPalette.layer0Text
                                        font.weight: Font.DemiBold
                                    }

                                    PanelText {
                                        Layout.fillWidth: true
                                        text: SystemService.passwordRequestedSsid
                                        color: root.secondaryText
                                        elide: Text.ElideRight
                                        font.pixelSize:
                                            Appearance.smallFontSize
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: Appearance.px(32)
                                    Layout.preferredHeight: Appearance.px(32)
                                    radius: Appearance.fullRadius
                                    color: cancelWifiMouse.containsMouse
                                        ? panelPalette.layer1Active
                                        : "transparent"

                                    AppText {
                                        anchors.centerIn: parent
                                        text: "󰅖"
                                        color: root.secondaryText
                                        font {
                                            family: Appearance.iconFontFamily
                                            weight: Font.Normal
                                            pixelSize: Appearance.px(16)
                                        }
                                    }

                                    MouseArea {
                                        id: cancelWifiMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked:
                                            SystemService.cancelWifiPassword()
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Appearance.spacingSmall

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Appearance.largeControlHeight
                                    radius: Appearance.controlRadius
                                    color: panelPalette.layer1
                                    border.width: wifiPassword.activeFocus
                                        ? 1 : 0
                                    border.color: panelPalette.primary

                                    AppTextField {
                                        id: wifiPassword

                                        anchors {
                                            top: parent.top
                                            bottom: parent.bottom
                                            left: parent.left
                                            right: showWifiPasswordButton.left
                                            leftMargin: Appearance.px(10)
                                        }
                                        padding: 0
                                        color: panelPalette.layer0Text
                                        placeholderText:
                                            I18n.tr("wifiPasswordHint")
                                        placeholderTextColor:
                                            root.secondaryText
                                        selectionColor:
                                            panelPalette.primaryContainer
                                        selectedTextColor:
                                            panelPalette.primaryContainerText
                                        selectByMouse: true
                                        echoMode: root.wifiPasswordVisible
                                            ? TextInput.Normal
                                            : TextInput.Password
                                        inputMethodHints: Qt.ImhSensitiveData
                                            | Qt.ImhNoPredictiveText
                                        verticalAlignment:
                                            TextInput.AlignVCenter
                                        background: null
                                        enabled: !SystemService.wifiConnecting
                                        font {
                                            family: Appearance.fontFamily
                                            pixelSize: Appearance.fontSize
                                        }
                                        onAccepted: root.submitWifiPassword()
                                    }

                                    Rectangle {
                                        id: showWifiPasswordButton

                                        anchors {
                                            right: parent.right
                                            rightMargin: Appearance.px(4)
                                            verticalCenter: parent.verticalCenter
                                        }
                                        width: Appearance.px(32)
                                        height: Appearance.px(32)
                                        radius: Appearance.fullRadius
                                        color: showWifiPasswordMouse.containsMouse
                                            ? panelPalette.layer1Active
                                            : "transparent"

                                        AppText {
                                            anchors.centerIn: parent
                                            text: root.wifiPasswordVisible
                                                ? "󰈈" : "󰈉"
                                            color: root.secondaryText
                                            font {
                                                family:
                                                    Appearance.iconFontFamily
                                                weight: Font.Normal
                                                pixelSize: Appearance.px(17)
                                            }
                                        }

                                        MouseArea {
                                            id: showWifiPasswordMouse

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.wifiPasswordVisible =
                                                    !root.wifiPasswordVisible;
                                                wifiPassword.forceActiveFocus();
                                            }
                                        }

                                        StyledToolTip {
                                            visible:
                                                showWifiPasswordMouse
                                                    .containsMouse
                                            text: root.wifiPasswordVisible
                                                ? I18n.tr("hidePassword")
                                                : I18n.tr("showPassword")
                                        }
                                    }
                                }

                                Rectangle {
                                    readonly property bool canConnect:
                                        wifiPassword.text.length > 0
                                            && !SystemService.wifiConnecting

                                    Layout.preferredWidth: Appearance.px(88)
                                    implicitHeight: Appearance.largeControlHeight
                                    radius: Appearance.controlRadius
                                    color: canConnect
                                        ? panelPalette.primaryContainer
                                        : panelPalette.layer1Active
                                    opacity: canConnect ? 1 : 0.65

                                    PanelText {
                                        anchors.centerIn: parent
                                        text: SystemService.wifiConnecting
                                            ? I18n.tr("loading") + "…"
                                            : I18n.tr("connect")
                                        color: parent.canConnect
                                            ? panelPalette.primaryContainerText
                                            : root.secondaryText
                                        font.weight: Font.DemiBold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: parent.canConnect
                                        hoverEnabled: enabled
                                        cursorShape: enabled
                                            ? Qt.PointingHandCursor
                                            : Qt.ArrowCursor
                                        onClicked: root.submitWifiPassword()
                                    }
                                }
                            }

                            PanelText {
                                visible: SystemService.statusMessage !== ""
                                Layout.fillWidth: true
                                text: SystemService.statusMessage
                                color: panelPalette.error
                                wrapMode: Text.WordWrap
                                font.pixelSize: Appearance.smallFontSize
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: root.expandedSection === "bluetooth"
                Layout.fillWidth: true
                implicitHeight: bluetoothColumn.implicitHeight + Appearance.px(20)
                radius: Appearance.normalRadius
                color: root.embedded ? SettingsPalette.card : panelPalette.layer1

                ColumnLayout {
                    id: bluetoothColumn
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Appearance.spacingMedium
                    }
                    spacing: Appearance.spacingSmall

                    RowLayout {
                        Layout.fillWidth: true
                        PanelText {
                            Layout.fillWidth: true
                            text: I18n.tr("bluetoothDevices")
                            color: panelPalette.layer0Text
                            font.weight: Font.DemiBold
                        }
                        PanelText {
                            text: SystemService.bluetoothDiscovering
                                ? I18n.tr("scanning") : I18n.tr("scan")
                            color: panelPalette.primary
                            MouseArea {
                                anchors.fill: parent
                                onClicked: SystemService.setBluetoothDiscovering(true)
                            }
                        }
                    }

                    Repeater {
                        model: SystemService.bluetoothDevices
                        delegate: Rectangle {
                            id: bluetoothDeviceRow
                            required property BluetoothDevice modelData
                            readonly property string action: SystemService.bluetoothAction(modelData)
                            property string requestedAction: ""
                            property string failure: ""
                            readonly property bool busy: !!action || !!requestedAction
                            readonly property bool detailsOpen: root.bluetoothDetailsDevice === modelData
                            readonly property real batteryLevel: SystemService.bluetoothBatteryLevel(modelData)
                            readonly property bool hasBattery: batteryLevel >= 0
                            readonly property int batteryPercent: hasBattery
                                ? Math.round(batteryLevel * 100) : 0
                            Layout.fillWidth: true
                            implicitHeight: Appearance.px(52)
                            radius: Appearance.controlRadius
                            color: busy || bluetoothMouse.pressed
                                ? Appearance.mix(panelPalette.layer2, panelPalette.primary, 0.12)
                                : bluetoothMouse.containsMouse ? panelPalette.layer1Hover : panelPalette.layer2
                            border.width: busy ? 2 : detailsOpen ? 1 : 0
                            border.color: panelPalette.primary

                            function request() {
                                if (busy)
                                    return;
                                failure = "";
                                requestedAction = modelData.connected ? "disconnecting"
                                    : modelData.paired ? "connecting" : "pairing";
                                responseTimer.restart();
                                SystemService.toggleBluetoothDevice(modelData);
                            }

                            function checkResult() {
                                if (action || !requestedAction)
                                    return;
                                responseTimer.stop();
                                if (requestedAction === "connecting" && !modelData.connected)
                                    failure = "connectionFailed";
                                else if (requestedAction === "disconnecting" && modelData.connected)
                                    failure = "disconnectionFailed";
                                else if (requestedAction === "pairing" && !modelData.paired)
                                    failure = "pairingFailed";
                                requestedAction = "";
                            }

                            Connections {
                                target: SystemService
                                function onBluetoothPairingCancelled(device) {
                                    if (device === bluetoothDeviceRow.modelData)
                                        bluetoothDeviceRow.requestedAction = "";
                                }
                            }

                            onActionChanged: {
                                if (action)
                                    failure = "";
                                else
                                    Qt.callLater(checkResult);
                            }

                            // A rejected request may never enter a BlueZ transition.
                            Timer {
                                id: responseTimer
                                interval: 3000
                                onTriggered: bluetoothDeviceRow.checkResult()
                            }

                            RowLayout {
                                anchors {
                                    fill: parent
                                    margins: Appearance.spacingMedium
                                }
                                SystemWidgets.SystemConnectionIcon {
                                    busy: bluetoothDeviceRow.busy
                                    icon: "󰂯"
                                    color: bluetoothDeviceRow.busy || modelData.connected
                                        ? panelPalette.primary : root.secondaryText
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    PanelText {
                                        Layout.fillWidth: true
                                        text: modelData.name || modelData.deviceName
                                        elide: Text.ElideRight
                                        color: panelPalette.layer0Text
                                    }
                                    PanelText {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: bluetoothDeviceRow.busy
                                            ? I18n.tr(bluetoothDeviceRow.action || bluetoothDeviceRow.requestedAction)
                                            : bluetoothDeviceRow.failure ? I18n.tr(bluetoothDeviceRow.failure)
                                            : I18n.tr(modelData.connected ? "connected"
                                                : modelData.paired ? "paired" : "availableToConnect")
                                        color: bluetoothDeviceRow.failure ? panelPalette.error
                                            : bluetoothDeviceRow.busy ? panelPalette.primary : root.secondaryText
                                        font.pixelSize: Appearance.smallFontSize
                                    }
                                }
                                RowLayout {
                                    visible: bluetoothDeviceRow.hasBattery
                                    spacing: Appearance.px(4)
                                    AppText {
                                        text: "󰁹"
                                        font.family: Appearance.iconFontFamily
                                        font.pixelSize: Appearance.px(18)
                                        color: root.secondaryText
                                    }
                                    PanelText {
                                        text: bluetoothDeviceRow.batteryPercent + "%"
                                        color: root.secondaryText
                                    }
                                }
                                PanelText {
                                    visible: !bluetoothDeviceRow.busy
                                    text: modelData.connected
                                        ? I18n.tr("disconnect") : I18n.tr("connect")
                                    color: panelPalette.primary
                                }

                                Rectangle {
                                    Layout.preferredWidth: Appearance.px(34)
                                    Layout.preferredHeight: Appearance.px(34)
                                    radius: Appearance.fullRadius
                                    color: bluetoothDeviceRow.detailsOpen
                                        ? panelPalette.primaryContainer
                                        : bluetoothInfoMouse.containsMouse
                                            ? panelPalette.layer1Active : "transparent"

                                    AppText {
                                        anchors.centerIn: parent
                                        text: "󰋼"
                                        color: bluetoothDeviceRow.detailsOpen
                                            ? panelPalette.primaryContainerText : root.secondaryText
                                        font {
                                            family: Appearance.iconFontFamily
                                            weight: Font.Normal
                                            pixelSize: Appearance.px(17)
                                        }
                                    }

                                    MouseArea {
                                        id: bluetoothInfoMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleBluetoothDetails(bluetoothDeviceRow.modelData)
                                    }
                                }
                            }
                            MouseArea {
                                id: bluetoothMouse
                                anchors {
                                    fill: parent
                                    rightMargin: Appearance.spacingMedium + Appearance.px(34)
                                }
                                enabled: !bluetoothDeviceRow.busy
                                hoverEnabled: enabled
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.BusyCursor
                                onClicked: bluetoothDeviceRow.request()
                            }
                        }
                    }

                    Rectangle {
                        id: bluetoothDetailsCard

                        readonly property BluetoothDevice device: root.bluetoothDetailsDevice
                        visible: device !== null
                        Layout.fillWidth: true
                        implicitHeight: bluetoothDetailsColumn.implicitHeight + 2 * Appearance.spacingMedium
                        radius: Appearance.cardRadius
                        color: panelPalette.layer2
                        border.width: 1
                        border.color: panelPalette.outline

                        ColumnLayout {
                            id: bluetoothDetailsColumn
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: Appearance.spacingMedium
                            }
                            spacing: Appearance.spacingSmall

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Appearance.spacingSmall

                                Rectangle {
                                    Layout.preferredWidth: Appearance.px(38)
                                    Layout.preferredHeight: Appearance.px(38)
                                    radius: Appearance.fullRadius
                                    color: panelPalette.primaryContainer

                                    AppText {
                                        anchors.centerIn: parent
                                        text: "󰂯"
                                        color: panelPalette.primaryContainerText
                                        font {
                                            family: Appearance.iconFontFamily
                                            weight: Font.Normal
                                            pixelSize: Appearance.px(19)
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    PanelText {
                                        Layout.fillWidth: true
                                        text: bluetoothDetailsCard.device?.name
                                            || bluetoothDetailsCard.device?.deviceName
                                            || bluetoothDetailsCard.device?.address || ""
                                        textFormat: Text.PlainText
                                        color: panelPalette.layer0Text
                                        elide: Text.ElideRight
                                        font.weight: Font.DemiBold
                                    }

                                    PanelText {
                                        Layout.fillWidth: true
                                        text: I18n.tr("bluetoothDeviceDetails") + " · "
                                            + I18n.tr(SystemService.bluetoothAction(bluetoothDetailsCard.device)
                                                || (bluetoothDetailsCard.device?.connected
                                                    ? "connected" : "bluetoothNotConnected"))
                                        color: root.secondaryText
                                        font.pixelSize: Appearance.smallFontSize
                                        elide: Text.ElideRight
                                    }
                                }

                                CloseButton {
                                    iconColor: root.secondaryText
                                    hoverColor: panelPalette.layer1Active
                                    onClicked: root.bluetoothDetailsDevice = null
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 1
                                color: panelPalette.outline
                                opacity: 0.7
                            }

                            SystemWidgets.SystemDetailGrid {
                                Layout.fillWidth: true
                                rows: root.bluetoothDetailRows(bluetoothDetailsCard.device)
                                labelColor: root.secondaryText
                                valueColor: panelPalette.layer0Text
                            }

                            ActionButton {
                                readonly property bool pairing: bluetoothDetailsCard.device?.pairing ?? false
                                enabled: pairing || !SystemService.bluetoothAction(bluetoothDetailsCard.device)
                                visible: pairing || !!(bluetoothDetailsCard.device?.paired
                                    || bluetoothDetailsCard.device?.bonded)
                                Layout.alignment: Qt.AlignRight
                                useBarPalette: root.useBarPalette
                                compact: true
                                destructive: !pairing
                                icon: ""
                                label: I18n.tr(pairing ? "bluetoothCancelPairing" : "bluetoothUnpair")
                                onClicked: SystemService.unpairBluetoothDevice(bluetoothDetailsCard.device)
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: root.expandedSection === "audioOutput"
                Layout.fillWidth: true
                implicitHeight: outputColumn.implicitHeight
                    + Appearance.px(20)
                radius: Appearance.smallRadius
                color: root.embedded ? SettingsPalette.card : panelPalette.layer1

                ColumnLayout {
                    id: outputColumn

                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Appearance.spacingMedium
                    }
                    spacing: Appearance.spacingSmall

                    PanelText {
                        Layout.fillWidth: true
                        text: I18n.tr("audioOutputs")
                        color: panelPalette.layer0Text
                        font.weight: Font.DemiBold
                    }

                    PanelText {
                        visible: SystemService.outputDevices.length === 0
                        Layout.fillWidth: true
                        text: I18n.tr("noAudioDevices")
                        color: root.secondaryText
                    }

                    Repeater {
                        model: SystemService.outputDevices

                        delegate: Rectangle {
                            required property var modelData

                            readonly property bool selected:
                                modelData === SystemService.sink

                            Layout.fillWidth: true
                            implicitHeight: Appearance.px(52)
                            radius: Appearance.controlRadius
                            color: outputMouse.containsMouse
                                ? panelPalette.layer1Hover : panelPalette.layer2
                            border.width: selected ? 2 : 0
                            border.color: panelPalette.primary

                            RowLayout {
                                anchors {
                                    fill: parent
                                    margins: Appearance.spacingMedium
                                }
                                spacing: Appearance.spacingSmall

                                AppText {
                                    text: "󰕾"
                                    color: parent.parent.selected
                                        ? panelPalette.primary
                                        : root.secondaryText
                                    font {
                                        family: Appearance.iconFontFamily
                                        weight: Font.Normal
                                        pixelSize: Appearance.px(18)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    PanelText {
                                        Layout.fillWidth: true
                                        text: SystemService.audioDeviceName(
                                            modelData)
                                        elide: Text.ElideRight
                                        color: panelPalette.layer0Text
                                    }

                                    PanelText {
                                        visible: parent.parent.parent.selected
                                        text: I18n.tr("currentDevice")
                                        color: panelPalette.primary
                                        font.pixelSize:
                                            Appearance.smallFontSize
                                    }
                                }

                                PanelText {
                                    visible: parent.parent.selected
                                    text: "󰄬"
                                    color: panelPalette.primary
                                    font.family:
                                        Appearance.iconFontFamily
                                }
                            }

                            MouseArea {
                                id: outputMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SystemService.setDefaultOutput(modelData);
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: root.expandedSection === "audioInput"
                Layout.fillWidth: true
                implicitHeight: inputColumn.implicitHeight
                    + Appearance.px(20)
                radius: Appearance.smallRadius
                color: root.embedded ? SettingsPalette.card : panelPalette.layer1

                ColumnLayout {
                    id: inputColumn

                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Appearance.spacingMedium
                    }
                    spacing: Appearance.spacingSmall

                    PanelText {
                        Layout.fillWidth: true
                        text: I18n.tr("audioInputs")
                        color: panelPalette.layer0Text
                        font.weight: Font.DemiBold
                    }

                    PanelText {
                        visible: SystemService.inputDevices.length === 0
                        Layout.fillWidth: true
                        text: I18n.tr("noAudioDevices")
                        color: root.secondaryText
                    }

                    Repeater {
                        model: SystemService.inputDevices

                        delegate: Rectangle {
                            required property var modelData

                            readonly property bool selected:
                                modelData === SystemService.source

                            Layout.fillWidth: true
                            implicitHeight: Appearance.px(52)
                            radius: Appearance.controlRadius
                            color: inputMouse.containsMouse
                                ? panelPalette.layer1Hover : panelPalette.layer2
                            border.width: selected ? 2 : 0
                            border.color: panelPalette.primary

                            RowLayout {
                                anchors {
                                    fill: parent
                                    margins: Appearance.spacingMedium
                                }
                                spacing: Appearance.spacingSmall

                                AppText {
                                    text: "󰍬"
                                    color: parent.parent.selected
                                        ? panelPalette.primary
                                        : root.secondaryText
                                    font {
                                        family: Appearance.iconFontFamily
                                        weight: Font.Normal
                                        pixelSize: Appearance.px(18)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    PanelText {
                                        Layout.fillWidth: true
                                        text: SystemService.audioDeviceName(
                                            modelData)
                                        elide: Text.ElideRight
                                        color: panelPalette.layer0Text
                                    }

                                    PanelText {
                                        visible: parent.parent.parent.selected
                                        text: I18n.tr("currentDevice")
                                        color: panelPalette.primary
                                        font.pixelSize:
                                            Appearance.smallFontSize
                                    }
                                }

                                PanelText {
                                    visible: parent.parent.selected
                                    text: "󰄬"
                                    color: panelPalette.primary
                                    font.family:
                                        Appearance.iconFontFamily
                                }
                            }

                            MouseArea {
                                id: inputMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SystemService.setDefaultInput(modelData);
                                }
                            }
                        }
                    }
                }
            }

            PanelText {
                visible: SystemService.statusMessage !== ""
                    && SystemService.passwordRequestedSsid === ""
                Layout.fillWidth: true
                text: SystemService.statusMessage
                color: panelPalette.error
                wrapMode: Text.WordWrap
                font.pixelSize: Appearance.smallFontSize
            }
        }
    }
}
