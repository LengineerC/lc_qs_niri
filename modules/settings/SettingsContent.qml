pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services
import "../../common/SpotlightSearch.js" as SpotlightSearch

// Content pane for the Niri-managed settings window.
Item {
    id: root

    signal closeRequested
    property string highlightedSection: ""

    function revealSection(section) {
        const heading = settingsColumn.children.find(child => child.objectName === section);
        if (!heading)
            return;
        flickable.contentY = Math.max(0, Math.min(heading.y - flickable.fadeLength,
            settingsColumn.implicitHeight - flickable.height));
        highlightedSection = section;
        sectionHighlight.restart();
    }

    Timer {
        id: sectionHighlight
        interval: 1800
        onTriggered: root.highlightedSection = ""
    }

    property string weatherLocationDraft:
        ShellSettings.weatherLocationName
    property string weatherLatitudeDraft:
        Number(ShellSettings.weatherLatitude).toFixed(5)
    property string weatherLongitudeDraft:
        Number(ShellSettings.weatherLongitude).toFixed(5)
    property string barFontFamilyDraft: ShellSettings.barFontFamily
    property string monospaceFontFamilyDraft:
        ShellSettings.monospaceFontFamily
    property int fontWeightDraft: ShellSettings.fontWeight
    property int barFontSizeDraft: ShellSettings.barFontSize
    property real scaleDraft: ShellSettings.scale
    readonly property bool barAppearanceValid:
        barFontFamilyDraft.trim().length > 0
            && monospaceFontFamilyDraft.trim().length > 0
    readonly property bool barAppearanceDirty:
        barFontFamilyDraft.trim() !== ShellSettings.barFontFamily
            || monospaceFontFamilyDraft.trim()
                !== ShellSettings.monospaceFontFamily
            || fontWeightDraft !== ShellSettings.fontWeight
            || barFontSizeDraft !== ShellSettings.barFontSize
            || Math.abs(scaleDraft - ShellSettings.scale) > 0.001
    readonly property bool weatherCoordinatesValid: {
        const latitude = Number(weatherLatitudeDraft);
        const longitude = Number(weatherLongitudeDraft);
        return weatherLatitudeDraft.trim() !== ""
            && weatherLongitudeDraft.trim() !== ""
            && Number.isFinite(latitude)
            && Number.isFinite(longitude)
            && latitude >= -90 && latitude <= 90
            && longitude >= -180 && longitude <= 180;
    }
    readonly property var weekStartOptions: [
        { value: -1, label: I18n.tr("followLocale") },
        { value: 1, label: I18n.tr("monday") },
        { value: 0, label: I18n.tr("sunday") },
        { value: 6, label: I18n.tr("saturday") }
    ]
    readonly property var fontWeightOptions: [
        { value: Font.Normal, key: "fontWeightRegular" },
        { value: Font.Medium, key: "fontWeightMedium" },
        { value: Font.DemiBold, key: "fontWeightSemiBold" },
        { value: Font.Bold, key: "fontWeightBold" }
    ]

    function filteredFontFamilies(families, query, showAll) {
        const needle = showAll ? "" : String(query).trim().toLowerCase();
        const prefixMatches = [];
        const containsMatches = [];
        for (let index = 0; index < families.length; ++index) {
            const family = String(families[index]);
            const lowerFamily = family.toLowerCase();
            if (needle && !lowerFamily.includes(needle))
                continue;
            if (!needle || lowerFamily.startsWith(needle))
                prefixMatches.push(family);
            else
                containsMatches.push(family);
        }
        return prefixMatches.concat(containsMatches).slice(0, 100);
    }

    function applyBarAppearance() {
        if (!barAppearanceValid)
            return;

        ShellSettings.barFontFamily = barFontFamilyDraft.trim();
        ShellSettings.monospaceFontFamily =
            monospaceFontFamilyDraft.trim();
        ShellSettings.fontWeight = fontWeightDraft;
        ShellSettings.barFontSize = Math.round(barFontSizeDraft);
        // Apply scale last so the settings layout only moves once, after all
        // other draft values have already been committed.
        ShellSettings.scale = scaleDraft;
    }
    FileDialog {
        id: avatarFileDialog

        title: I18n.tr("chooseAvatar")
        fileMode: FileDialog.OpenFile
        nameFilters: ["Images (*.jpg *.jpeg *.png *.webp)"]
        onAccepted: {
            ShellSettings.userAvatarPath =
                UserService.stripFileProtocol(selectedFile);
        }
    }

    SettingsColorPicker {
        id: screenCornerPicker

        title: I18n.tr("screenCornerColor")
        allowAlpha: true
        onAccepted: color => ShellSettings.screenCornerColor = color
    }

    Connections {
        target: ShellSettings

        function onWeatherLocationNameChanged() {
            if (!weatherLocationInput.activeFocus)
                root.weatherLocationDraft =
                    ShellSettings.weatherLocationName;
        }

        function onWeatherLatitudeChanged() {
            if (!weatherLatitudeInput.activeFocus)
                root.weatherLatitudeDraft =
                    Number(ShellSettings.weatherLatitude).toFixed(5);
        }

        function onWeatherLongitudeChanged() {
            if (!weatherLongitudeInput.activeFocus)
                root.weatherLongitudeDraft =
                    Number(ShellSettings.weatherLongitude).toFixed(5);
        }
    }

    component PanelText: AppText {
        color: SettingsPalette.layer1Text
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.fontSize
        }

        MouseArea {
            anchors.fill: parent
            onClicked: forceActiveFocus()
        }
    }

    component SectionTitle: SettingsSection {
        highlighted: objectName.length > 0 && objectName === root.highlightedSection
    }

    component SettingCard: SettingsCard {
        onBackgroundClicked: root.forceActiveFocus()
    }

    component FontSelector: Item {
        id: selector

        required property string currentValue
        property string draftText: currentValue
        property bool browseAll: false
        readonly property var fontFamilies: Qt.fontFamilies()
        readonly property var filteredFamilies:
            root.filteredFontFamilies(fontFamilies, draftText, browseAll)
        signal valueEdited(string value)

        implicitHeight: Appearance.controlHeight

        function openSuggestions(showAll) {
            const wasOpened = fontPopup.opened;
            browseAll = showAll;
            fontPopup.updatePlacement();
            if (!wasOpened) {
                fontList.currentIndex = filteredFamilies.length > 0 ? 0 : -1;
                fontPopup.open();
            } else if (fontList.currentIndex >= filteredFamilies.length) {
                fontList.currentIndex = filteredFamilies.length - 1;
            }
        }

        function choose(value) {
            draftText = value;
            valueEdited(value);
            fontPopup.close();
        }

        onCurrentValueChanged: {
            if (!fontInput.activeFocus)
                draftText = currentValue;
        }

        Rectangle {
            anchors.fill: parent
            radius: Appearance.fieldRadius
            color: SettingsPalette.layer1
            border.width: fontInput.activeFocus || fontPopup.opened ? 1 : 0
            border.color: SettingsPalette.primary

            AppTextField {
                id: fontInput

                anchors {
                    fill: parent
                    leftMargin: Appearance.px(10)
                    rightMargin: Appearance.px(34)
                }
                padding: 0
                verticalAlignment: TextInput.AlignVCenter
                color: SettingsPalette.layer0Text
                selectionColor: SettingsPalette.primaryContainer
                selectedTextColor: SettingsPalette.primaryContainerText
                selectByMouse: true
                text: selector.draftText
                background: null
                font {
                    family: selector.draftText.trim()
                        || Appearance.fontFamily
                    pixelSize: Appearance.fontSize
                }

                onTextEdited: {
                    selector.browseAll = false;
                    selector.draftText = text;
                    selector.valueEdited(text);
                    selector.openSuggestions(false);
                }
                onActiveFocusChanged: {
                    if (activeFocus)
                        selector.openSuggestions(false);
                }
                onAccepted: {
                    if (fontPopup.opened && fontList.currentIndex >= 0) {
                        selector.choose(selector.filteredFamilies[
                            fontList.currentIndex]);
                    } else {
                        selector.valueEdited(text.trim());
                        fontPopup.close();
                    }
                }
                Keys.onDownPressed: event => {
                    const wasOpened = fontPopup.opened;
                    selector.openSuggestions(false);
                    if (wasOpened) {
                        fontList.currentIndex = Math.min(
                            selector.filteredFamilies.length - 1,
                            Math.max(0, fontList.currentIndex + 1));
                    }
                    event.accepted = true;
                }
                Keys.onUpPressed: event => {
                    const wasOpened = fontPopup.opened;
                    selector.openSuggestions(false);
                    if (wasOpened) {
                        fontList.currentIndex = Math.max(0,
                            fontList.currentIndex - 1);
                    } else if (selector.filteredFamilies.length > 0) {
                        fontList.currentIndex =
                            selector.filteredFamilies.length - 1;
                    }
                    event.accepted = true;
                }
            }

            AppText {
                anchors {
                    right: parent.right
                    rightMargin: Appearance.px(10)
                    verticalCenter: parent.verticalCenter
                }
                text: fontPopup.opened ? "󰅃" : "󰅀"
                color: SettingsPalette.subtext
                font {
                    family: Appearance.iconFontFamily
                    weight: Font.Normal
                    pixelSize: Appearance.px(14)
                }
            }

            MouseArea {
                anchors {
                    top: parent.top
                    right: parent.right
                    bottom: parent.bottom
                }
                width: Appearance.px(34)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const wasOpened = fontPopup.opened;
                    fontInput.forceActiveFocus();
                    if (wasOpened)
                        fontPopup.close();
                    else
                        selector.openSuggestions(true);
                }
            }
        }

        Controls.Popup {
            id: fontPopup

            parent: selector
            x: 0
            width: selector.width
            height: Math.min(Appearance.px(260), Math.max(
                Appearance.px(42),
                selector.filteredFamilies.length * Appearance.px(34)
                    + topPadding + bottomPadding))
            padding: Appearance.px(4)
            closePolicy: Controls.Popup.CloseOnEscape
                | Controls.Popup.CloseOnPressOutsideParent
            onClosed: selector.browseAll = false

            function updatePlacement() {
                const window = Window.window;
                if (!window) {
                    y = selector.height + Appearance.px(4);
                    return;
                }

                const scenePosition = selector.mapToItem(null, 0, 0);
                const spaceAbove = scenePosition.y;
                const spaceBelow = window.height - scenePosition.y
                    - selector.height;
                const requiredSpace = height + Appearance.px(8);
                y = spaceBelow < requiredSpace
                        && spaceAbove >= requiredSpace
                    ? -height - Appearance.px(4)
                    : selector.height + Appearance.px(4);
            }

            contentItem: ListView {
                id: fontList
                property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: fontList; }

                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: selector.filteredFamilies
                currentIndex: -1

                delegate: Controls.ItemDelegate {
                    id: fontDelegate

                    required property string modelData
                    required property int index
                    width: fontList.width
                    implicitHeight: Appearance.controlHeight
                    highlighted: fontList.currentIndex === index

                    contentItem: AppText {
                        text: fontDelegate.modelData
                        color: SettingsPalette.layer0Text
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        font {
                            family: fontDelegate.modelData
                            pixelSize: Appearance.smallFontSize
                        }
                    }
                    background: Rectangle {
                        radius: Appearance.fieldRadius
                        color: fontDelegate.highlighted
                            ? SettingsPalette.layer1Active : "transparent"
                    }
                    onClicked: selector.choose(modelData)
                }

                Controls.ScrollIndicator.vertical:
                    Controls.ScrollIndicator {}
            }

            background: Rectangle {
                radius: Appearance.controlRadius
                color: SettingsPalette.layer2
                border.width: 1
                border.color: SettingsPalette.outline
            }
        }
    }

    component MetricChoice: Rectangle {
        id: metricChoice

        required property string icon
        required property string label
        required property string value
        required property bool selected
        signal toggled

        Layout.fillWidth: true
        implicitHeight: Appearance.px(62)
        radius: Appearance.panelRadius
        color: selected
            ? SettingsPalette.primaryContainer
            : metricChoiceArea.containsMouse
                ? SettingsPalette.layer1Active : SettingsPalette.layer1
        border.width: 1
        border.color: selected
            ? Appearance.withAlpha(SettingsPalette.primary, 0.32) : SettingsPalette.cardEdge
        scale: metricChoiceArea.pressed ? 0.98 : 1

        RowLayout {
            anchors {
                fill: parent
                leftMargin: Appearance.px(12)
                rightMargin: Appearance.px(12)
            }
            spacing: Appearance.spacingSmall

            Rectangle {
                implicitWidth: Appearance.px(36)
                implicitHeight: implicitWidth
                radius: Appearance.fullRadius
                color: metricChoice.selected
                    ? SettingsPalette.primary
                    : SettingsPalette.layer1Active

                AppText {
                    anchors.centerIn: parent
                    text: metricChoice.icon
                    color: metricChoice.selected
                        ? SettingsPalette.primaryText
                        : SettingsPalette.primary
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
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Appearance.smallFontSize
                    text: metricChoice.label
                    color: metricChoice.selected
                        ? SettingsPalette.primaryContainerText
                        : SettingsPalette.layer0Text
                    elide: Text.ElideRight
                    font.weight: Font.DemiBold
                }

                PanelText {
                    text: metricChoice.value
                    color: metricChoice.selected
                        ? SettingsPalette.primaryContainerText
                        : SettingsPalette.subtext
                    font.pixelSize: Appearance.smallFontSize
                }
            }

            AppText {
                visible: metricChoice.selected
                text: "󰄬"
                color: SettingsPalette.primaryContainerText
                font {
                    family: Appearance.iconFontFamily
                    weight: Font.Normal
                    pixelSize: Appearance.px(15)
                }
            }
        }

        MouseArea {
            id: metricChoiceArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: metricChoice.toggled()
        }

        Behavior on color {
            ColorAnimation { duration: Appearance.fastDuration }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Appearance.fastDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    component ValueSlider: SettingSlider {

        useBarPalette: SettingsPalette.glassMode
        Layout.fillWidth: true
    }

    component SliderRow: RowLayout {
        id: row

        required property string label
        required property real currentValue
        property real from: 0
        property real to: 1
        property real stepSize: 0.01
        property string suffix: ""
        property int decimals: 2
        signal moved(real value)

        Layout.fillWidth: true
        spacing: Appearance.spacingMedium

        PanelText {
            Layout.preferredWidth: Appearance.px(
                I18n.language === "en_US" ? 150 : 118)
            text: row.label
            wrapMode: Text.Wrap
            color: SettingsPalette.layer1Text
        }

        ValueSlider {
            from: row.from
            to: row.to
            stepSize: row.stepSize
            value: row.currentValue
            onMoved: row.moved(value)
        }

        SettingsValue {
            text: Number(row.currentValue).toFixed(row.decimals) + row.suffix
        }
    }

    component FormatRow: RowLayout {
        id: formatRow

        required property string label
        required property string currentValue
        required property string hint
        property string draftValue: currentValue
        signal accepted(string value)

        Layout.fillWidth: true
        spacing: Appearance.spacingMedium

        function commit() {
            const format = draftValue.trim();
            if (format) {
                draftValue = format;
                accepted(format);
            } else {
                draftValue = currentValue;
            }
        }

        onCurrentValueChanged: {
            if (!formatInput.activeFocus)
                draftValue = currentValue;
        }

        ColumnLayout {
            readonly property int targetWidth: Appearance.px(
                I18n.language === "en_US" ? 260 : 230)

            Layout.preferredWidth: targetWidth
            Layout.minimumWidth: Appearance.px(180)
            Layout.maximumWidth: targetWidth
            spacing: Appearance.px(1)

            PanelText {
                Layout.fillWidth: true
                text: formatRow.label
                color: SettingsPalette.layer0Text
            }

            PanelText {
                Layout.fillWidth: true
                Layout.maximumWidth: parent.width
                text: formatRow.hint
                color: SettingsPalette.subtext
                wrapMode: Text.WordWrap
                font.pixelSize: Appearance.smallFontSize
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.minimumWidth: Appearance.px(160)
            Layout.preferredWidth: Appearance.px(240)
            implicitHeight: Appearance.controlHeight
            radius: Appearance.fieldRadius
            color: SettingsPalette.layer1
            border.width: formatInput.activeFocus ? 1 : 0
            border.color: SettingsPalette.primary

            AppTextField {
                id: formatInput

                anchors {
                    fill: parent
                    leftMargin: Appearance.px(10)
                    rightMargin: Appearance.px(10)
                }
                padding: 0
                verticalAlignment: TextInput.AlignVCenter
                color: SettingsPalette.layer0Text
                selectionColor: SettingsPalette.primaryContainer
                selectedTextColor: SettingsPalette.primaryContainerText
                selectByMouse: true
                persistentSelection: true
                text: formatRow.draftValue
                background: null
                font {
                    family: Appearance.fontFamily
                    pixelSize: Appearance.fontSize
                }
                onTextEdited: formatRow.draftValue = text
                onAccepted: formatRow.commit()
                onEditingFinished: formatRow.commit()
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: forceActiveFocus()
        }

        SettingsPageHeader {

            useBarPalette: SettingsPalette.glassMode
            id: pageHeader
            height: implicitHeight
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: Appearance.pagePadding
            }
            icon: "󰒓"
            title: I18n.tr("quickSettings")
            onCloseClicked: root.closeRequested()
        }

        SettingsScrollArea {
            id: flickable
            pageHeading: pageHeader

            ColumnLayout {
                id: settingsColumn
                width: parent.width
                spacing: Appearance.spacingSmall

                SectionTitle {
                    icon: "󰀄"
                    objectName: "userProfile"
                    title: I18n.tr("userProfile")
                }

                SettingCard {
                    surfaceColor: Appearance.mix(SettingsPalette.card, SettingsPalette.primaryContainer, 0.32)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        UserAvatar {
                            useBarPalette: SettingsPalette.glassMode
                            implicitSize: Appearance.px(60)
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.px(2)

                            PanelText {
                                Layout.fillWidth: true
                                text: UserService.displayName
                                color: SettingsPalette.layer0Text
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.largeFontSize
                                font.weight: Font.DemiBold
                            }

                            PanelText {
                                Layout.fillWidth: true
                                text: UserService.loginName ? "@" + UserService.loginName : I18n.tr("user")
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.smallFontSize
                            }
                        }

                        ActionButton {
                            useBarPalette: SettingsPalette.glassMode
                            radius: height / 2
                            primary: true
                            icon: "󰈔"
                            label: I18n.tr("chooseAvatar")
                            onClicked: avatarFileDialog.open()
                        }

                        ActionButton {
                            useBarPalette: SettingsPalette.glassMode
                            radius: height / 2
                            icon: "󰑐"
                            label: I18n.tr("restoreSystemProfile")
                            onClicked: ShellSettings.userAvatarPath = ""
                        }
                    }
                }

                SectionTitle {
                    icon: "󰌾"
                    title: I18n.tr("session")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        SettingsDescription {
                            title: I18n.tr("lockOnStartup")
                            hint: I18n.tr("lockOnStartupHint")
                        }

                        SettingSwitch {

                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.lockOnStartup
                            onToggled: checked => {
                                ShellSettings.lockOnStartup = checked;
                            }
                        }
                    }
                }

                SectionTitle {
                    icon: "󰍛"
                    objectName: "performanceMonitor"
                    title: I18n.tr("performanceMonitor")
                }

                SettingCard {
                    PanelText {
                        Layout.fillWidth: true
                        text: I18n.tr("performanceMonitorHint")
                        color: SettingsPalette.subtext
                        wrapMode: Text.WordWrap
                        font.pixelSize: Appearance.smallFontSize
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingSmall

                        MetricChoice {
                            icon: "󰻠"
                            label: I18n.tr("cpuUsage")
                            value: Math.round(
                                ResourceService.cpuUsage * 100) + "%"
                            selected: ShellSettings.showCpuUsage
                            onToggled:
                                ShellSettings.showCpuUsage = !selected
                        }

                        MetricChoice {
                            icon: "󰍛"
                            label: I18n.tr("memoryUsage")
                            value: Math.round(
                                ResourceService.memoryUsage * 100) + "%"
                            selected: ShellSettings.showMemoryUsage
                            onToggled:
                                ShellSettings.showMemoryUsage = !selected
                        }

                        MetricChoice {
                            icon: "󰔏"
                            label: I18n.tr("cpuTemperature")
                            value: ResourceService.temperatureAvailable
                                ? Math.round(
                                    ResourceService.cpuTemperature) + "°C"
                                : "--°C"
                            selected: ShellSettings.showCpuTemperature
                            onToggled:
                                ShellSettings.showCpuTemperature = !selected
                        }
                    }
                }

                SectionTitle {
                    icon: "󰖐"
                    objectName: "weatherLocation"
                    title: I18n.tr("weatherLocation")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingSmall

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.px(3)

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Appearance.controlHeight
                                radius: Appearance.fieldRadius
                                color: SettingsPalette.layer1
                                border.width:
                                    weatherLocationInput.activeFocus
                                        ? 1 : 0
                                border.color: SettingsPalette.primary

                                AppTextField {
                                    id: weatherLocationInput

                                    anchors {
                                        fill: parent
                                        leftMargin: Appearance.px(10)
                                        rightMargin: Appearance.px(10)
                                    }
                                    padding: 0
                                    verticalAlignment:
                                        TextInput.AlignVCenter
                                    color: SettingsPalette.layer0Text
                                    selectionColor:
                                        SettingsPalette.primaryContainer
                                    selectedTextColor:
                                        SettingsPalette.primaryContainerText
                                    selectByMouse: true
                                    persistentSelection: true
                                    text: root.weatherLocationDraft
                                    placeholderText:
                                        I18n.tr("weatherLocationHint")
                                    placeholderTextColor:
                                        SettingsPalette.subtext
                                    background: null
                                    font {
                                        family: Appearance.fontFamily
                                        pixelSize: Appearance.fontSize
                                    }
                                    onTextEdited:
                                        root.weatherLocationDraft = text
                                    onAccepted: {
                                        WeatherService.searchLocation(
                                            root.weatherLocationDraft);
                                    }
                                }
                            }

                            PanelText {
                                Layout.fillWidth: true
                                text: {
                                    switch (WeatherService
                                            .locationSearchStatus) {
                                    case "searching":
                                        return I18n.tr(
                                            "locationSearching");
                                    case "notFound":
                                        return I18n.tr(
                                            "locationNotFound");
                                    case "failed":
                                        return I18n.tr(
                                            "locationSearchFailed");
                                    default:
                                        return ShellSettings
                                            .weatherLocationName;
                                    }
                                }
                                color: WeatherService
                                        .locationSearchStatus
                                        === "failed"
                                        || WeatherService
                                            .locationSearchStatus
                                            === "notFound"
                                    ? SettingsPalette.error
                                    : SettingsPalette.subtext
                                elide: Text.ElideRight
                                font.pixelSize:
                                    Appearance.smallFontSize
                            }
                        }

                        Rectangle {
                            // Align with the field above the location status line.
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: weatherSearchRow.implicitWidth
                                + Appearance.px(20)
                            implicitHeight: Appearance.controlHeight
                            radius: Appearance.fieldRadius
                            color: weatherSearchArea.containsMouse
                                    && weatherSearchArea.enabled
                                ? SettingsPalette.layer1Active
                                : SettingsPalette.primaryContainer
                            opacity: weatherSearchArea.enabled ? 1 : 0.5

                            RowLayout {
                                id: weatherSearchRow
                                anchors.centerIn: parent
                                spacing: Appearance.spacingSmall

                                Item {
                                    implicitWidth: Appearance.px(16)
                                    implicitHeight: Appearance.px(16)

                                    AppText {
                                        anchors.centerIn: parent
                                        visible: WeatherService
                                                .locationSearchStatus
                                            !== "searching"
                                        text: "󰍉"
                                        rotation: 0
                                        color: SettingsPalette.primaryContainerText
                                        font {
                                            family: Appearance
                                                .iconFontFamily
                                            pixelSize:
                                                Appearance.px(15)
                                        }
                                    }

                                    AppText {
                                        id: locationLoadingIcon

                                        anchors.centerIn: parent
                                        visible: WeatherService
                                                .locationSearchStatus
                                            === "searching"
                                        text: "󰔟"
                                        color: SettingsPalette.primaryContainerText
                                        font {
                                            family: Appearance
                                                .iconFontFamily
                                            pixelSize:
                                                Appearance.px(15)
                                        }

                                        RotationAnimator {
                                            target: locationLoadingIcon
                                            running:
                                                locationLoadingIcon.visible
                                            from: 0
                                            to: 360
                                            duration: 900
                                            loops:
                                                Animation.Infinite
                                        }
                                    }
                                }

                                PanelText {
                                    text: I18n.tr("searchLocation")
                                    color:
                                        SettingsPalette.primaryContainerText
                                    font.pixelSize:
                                        Appearance.smallFontSize
                                }
                            }

                            MouseArea {
                                id: weatherSearchArea
                                anchors.fill: parent
                                enabled: WeatherService
                                        .locationSearchStatus
                                    !== "searching"
                                    && root.weatherLocationDraft
                                        .trim().length >= 2
                                hoverEnabled: true
                                cursorShape: enabled
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor
                                onClicked:
                                    WeatherService.searchLocation(
                                        root.weatherLocationDraft)
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: SettingsPalette.outline
                        opacity: 0.65
                    }

                    PanelText {
                        text: I18n.tr("directCoordinates")
                        color: SettingsPalette.layer0Text
                        font.weight: Font.DemiBold
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingSmall

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.px(3)

                            PanelText {
                                text: I18n.tr("latitude")
                                color: SettingsPalette.subtext
                                font.pixelSize:
                                    Appearance.smallFontSize
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Appearance.controlHeight
                                radius: Appearance.fieldRadius
                                color: SettingsPalette.layer1
                                border.width:
                                    weatherLatitudeInput.activeFocus
                                        ? 1 : 0
                                border.color: SettingsPalette.primary

                                AppTextField {
                                    id: weatherLatitudeInput

                                    anchors {
                                        fill: parent
                                        leftMargin: Appearance.px(10)
                                        rightMargin: Appearance.px(10)
                                    }
                                    padding: 0
                                    verticalAlignment:
                                        TextInput.AlignVCenter
                                    color: SettingsPalette.layer0Text
                                    selectionColor:
                                        SettingsPalette.primaryContainer
                                    selectedTextColor:
                                        SettingsPalette.primaryContainerText
                                    selectByMouse: true
                                    persistentSelection: true
                                    inputMethodHints:
                                        Qt.ImhFormattedNumbersOnly
                                    text: root.weatherLatitudeDraft
                                    placeholderText: "31.23040"
                                    placeholderTextColor:
                                        SettingsPalette.subtext
                                    background: null
                                    validator: DoubleValidator {
                                        bottom: -90
                                        top: 90
                                        decimals: 6
                                        notation:
                                            DoubleValidator
                                                .StandardNotation
                                    }
                                    font {
                                        family: Appearance.fontFamily
                                        pixelSize: Appearance.fontSize
                                    }
                                    onTextEdited:
                                        root.weatherLatitudeDraft = text
                                    onAccepted: {
                                        if (root.weatherCoordinatesValid)
                                            WeatherService.setCoordinates(
                                                root.weatherLatitudeDraft,
                                                root.weatherLongitudeDraft);
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.px(3)

                            PanelText {
                                text: I18n.tr("longitude")
                                color: SettingsPalette.subtext
                                font.pixelSize:
                                    Appearance.smallFontSize
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Appearance.controlHeight
                                radius: Appearance.fieldRadius
                                color: SettingsPalette.layer1
                                border.width:
                                    weatherLongitudeInput.activeFocus
                                        ? 1 : 0
                                border.color: SettingsPalette.primary

                                AppTextField {
                                    id: weatherLongitudeInput

                                    anchors {
                                        fill: parent
                                        leftMargin: Appearance.px(10)
                                        rightMargin: Appearance.px(10)
                                    }
                                    padding: 0
                                    verticalAlignment:
                                        TextInput.AlignVCenter
                                    color: SettingsPalette.layer0Text
                                    selectionColor:
                                        SettingsPalette.primaryContainer
                                    selectedTextColor:
                                        SettingsPalette.primaryContainerText
                                    selectByMouse: true
                                    persistentSelection: true
                                    inputMethodHints:
                                        Qt.ImhFormattedNumbersOnly
                                    text: root.weatherLongitudeDraft
                                    placeholderText: "121.47370"
                                    placeholderTextColor:
                                        SettingsPalette.subtext
                                    background: null
                                    validator: DoubleValidator {
                                        bottom: -180
                                        top: 180
                                        decimals: 6
                                        notation:
                                            DoubleValidator
                                                .StandardNotation
                                    }
                                    font {
                                        family: Appearance.fontFamily
                                        pixelSize: Appearance.fontSize
                                    }
                                    onTextEdited:
                                        root.weatherLongitudeDraft = text
                                    onAccepted: {
                                        if (root.weatherCoordinatesValid)
                                            WeatherService.setCoordinates(
                                                root.weatherLatitudeDraft,
                                                root.weatherLongitudeDraft);
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignBottom
                            implicitWidth: coordinateApplyRow.implicitWidth
                                + Appearance.px(20)
                            implicitHeight: Appearance.controlHeight
                            radius: Appearance.fieldRadius
                            color: coordinateApplyArea.containsMouse
                                    && coordinateApplyArea.enabled
                                ? SettingsPalette.layer1Active
                                : SettingsPalette.primaryContainer
                            opacity: coordinateApplyArea.enabled ? 1 : 0.5

                            RowLayout {
                                id: coordinateApplyRow
                                anchors.centerIn: parent
                                spacing: Appearance.spacingSmall

                                AppText {
                                    text: "󰍎"
                                    color:
                                        SettingsPalette.primaryContainerText
                                    font {
                                        family:
                                            Appearance.iconFontFamily
                                        weight: Font.Normal
                                        pixelSize: Appearance.px(15)
                                    }
                                }

                                PanelText {
                                    text: I18n.tr("applyCoordinates")
                                    color:
                                        SettingsPalette.primaryContainerText
                                    font.pixelSize:
                                        Appearance.smallFontSize
                                }
                            }

                            MouseArea {
                                id: coordinateApplyArea
                                anchors.fill: parent
                                enabled: root.weatherCoordinatesValid
                                hoverEnabled: true
                                cursorShape: enabled
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor
                                onClicked:
                                    WeatherService.setCoordinates(
                                        root.weatherLatitudeDraft,
                                        root.weatherLongitudeDraft)
                            }
                        }
                    }

                    PanelText {
                        Layout.fillWidth: true
                        text: I18n.tr("coordinateRangeHint")
                        color: root.weatherCoordinatesValid
                            ? SettingsPalette.subtext
                            : SettingsPalette.error
                        font.pixelSize: Appearance.smallFontSize
                    }
                }

                SectionTitle {
                    icon: "󰗊"
                    objectName: "language"
                    title: I18n.tr("language")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingSmall

                        PanelText {
                            Layout.fillWidth: true
                            text: I18n.tr("interfaceLanguage")
                            color: SettingsPalette.layer0Text
                        }

                        SettingsChoices {
                            options: [
                                { value: "zh_CN", label: "简体中文" },
                                { value: "en_US", label: "English" }
                            ]
                            currentValue: ShellSettings.language
                            onChosen: value => ShellSettings.language = value
                        }
                    }
                }

                SectionTitle {
                    icon: "󰍉"
                    objectName: "spotlightSearchEngine"
                    title: I18n.tr("spotlight")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingSmall

                        PanelText {
                            Layout.fillWidth: true
                            text: I18n.tr("spotlightSearchEngine")
                            color: SettingsPalette.layer0Text
                        }

                        SettingsChoices {
                            options: SpotlightSearch.engines.map(engine => ({
                                value: engine.id,
                                label: engine.labelKey ? I18n.tr(engine.labelKey) : engine.label
                            }))
                            currentValue: ShellSettings.spotlightSearchEngine
                            onChosen: value => ShellSettings.spotlightSearchEngine = value
                        }
                    }
                }

                SectionTitle {
                    icon: "󰔎"
                    objectName: "appearance"
                    title: I18n.tr("appearance")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingSmall

                        PanelText {
                            Layout.fillWidth: true
                            text: I18n.tr("colorMode")
                            color: SettingsPalette.layer0Text
                        }

                        SettingsModePicker {}
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        PanelText {
                            text: I18n.tr("barPosition")
                            Layout.fillWidth: true
                        }
                        SettingsChoices {
                            options: ["top", "bottom", "left", "right"].map(side => ({
                                value: side,
                                label: I18n.tr("bar" + side.charAt(0).toUpperCase() + side.slice(1))
                            }))
                            currentValue: ShellSettings.barPosition
                            onChosen: value => ShellSettings.barPosition = value
                        }
                    }
 
                    RowLayout {
                        Layout.fillWidth: true

                        SettingsDescription {
                            title: I18n.tr("barFrostedGlass")
                            hint: I18n.tr("barFrostedGlassHint")
                        }

                        SettingSwitch {

                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.barFrostedGlass
                            onToggled: checked =>
                                ShellSettings.barFrostedGlass = checked
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        SettingsDescription {
                            title: I18n.tr("monochromeAppIcons")
                            hint: I18n.tr("monochromeAppIconsHint")
                        }

                        SettingSwitch {

                            useBarPalette: SettingsPalette.glassMode
                            enabled: ShellSettings.barFrostedGlass
                            checked: ShellSettings.monochromeAppIcons
                            onToggled: checked =>
                                ShellSettings.monochromeAppIcons = checked
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        SettingsDescription {
                            title: I18n.tr("screenCornersEnabled")
                            hint: I18n.tr("screenCornersEnabledHint")
                        }

                        SettingSwitch {

                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.screenCornersEnabled
                            onToggled: checked =>
                                ShellSettings.screenCornersEnabled = checked
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        SettingsDescription {
                            title: I18n.tr("barCornersEnabled")
                            hint: I18n.tr("barCornersEnabledHint")
                        }

                        SettingSwitch {
                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.barCornersEnabled
                            onToggled: checked =>
                                ShellSettings.barCornersEnabled = checked
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        SettingsDescription {
                            title: I18n.tr("screenCornerColor")
                            hint: I18n.tr("screenCornerColorHint")
                        }

                        Rectangle {
                            id: screenCornerColorButton

                            enabled: ShellSettings.screenCornersEnabled
                            opacity: enabled ? 1 : 0.62
                            implicitWidth: Math.max(Appearance.px(138),
                                Appearance.px(78) + cornerColorText.implicitWidth)
                            implicitHeight: Appearance.controlHeight
                            radius: Appearance.controlRadius
                            color: screenCornerColorMouse.containsMouse
                                ? SettingsPalette.layer1Active : SettingsPalette.layer1
                            border.width: 1
                            border.color: SettingsPalette.outline

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: Appearance.px(8)
                                    rightMargin: Appearance.px(10)
                                }
                                spacing: Appearance.spacingSmall

                                Rectangle {
                                    Layout.preferredWidth: Appearance.px(22)
                                    Layout.preferredHeight: Appearance.px(22)
                                    radius: Appearance.px(6)
                                    color: ShellSettings.screenCornerColor
                                    border.width: 1
                                    border.color: SettingsPalette.outline
                                }

                                PanelText {
                                    id: cornerColorText
                                    Layout.fillWidth: true
                                    text: ShellSettings.screenCornerColor
                                        .toUpperCase()
                                    color: SettingsPalette.layer1Text
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: Appearance.smallFontSize
                                }

                                AppText {
                                    text: "󰏘"
                                    color: SettingsPalette.primary
                                    font {
                                        family: Appearance.iconFontFamily
                                        weight: Font.Normal
                                        pixelSize: Appearance.px(15)
                                    }
                                }
                            }

                            MouseArea {
                                id: screenCornerColorMouse

                                anchors.fill: parent
                                enabled: screenCornerColorButton.enabled
                                hoverEnabled: true
                                cursorShape: enabled
                                    ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: screenCornerPicker.pick(ShellSettings.screenCornerColor)
                            }

                            StyledToolTip {

                                useBarPalette: SettingsPalette.glassMode
                                visible:
                                    screenCornerColorMouse.containsMouse
                                text: I18n.tr("chooseColor")
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        SettingsDescription {
                            title: I18n.tr("showActiveWindowIcon")
                            hint: I18n.tr("activeWindowHint")
                        }

                        SettingSwitch {

                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.showActiveWindowIcon
                            onToggled: checked => {
                                ShellSettings.showActiveWindowIcon = checked;
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingSmall

                        SettingsDescription {
                            title: I18n.tr("workspaceIndicatorStyle")
                            hint: I18n.tr("workspaceIndicatorStyleHint")
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.spacingSmall

                            Repeater {
                                model: [
                                    { value: "circle",
                                        key: "workspaceStyleCircle" },
                                    { value: "dots",
                                        key: "workspaceStyleDots" }
                                ]

                                delegate: ChoiceChip {

                                    useBarPalette: SettingsPalette.glassMode
                                    required property var modelData

                                    label: I18n.tr(modelData.key)
                                    selected: ShellSettings
                                        .workspaceIndicatorStyle
                                            === modelData.value
                                    onChosen: ShellSettings
                                        .workspaceIndicatorStyle =
                                            modelData.value
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        SettingsDescription {
                            title: I18n.tr("showEmptyWorkspaces")
                            hint: I18n.tr("activeWorkspaceHint")
                        }

                        SettingSwitch {

                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.showEmptyWorkspaces
                            onToggled: checked => {
                                ShellSettings.showEmptyWorkspaces = checked;
                            }
                        }
                    }
                }

                SectionTitle {
                    icon: "󰕰"
                    objectName: "niriWorkspaceSettings"
                    title: I18n.tr("niriWorkspaceSettings")
                }

                SettingCard {
                    Repeater {
                        model: [
                            { title: "overviewBlurEnabled", hint: "overviewBlurHint" },
                            { title: "emptyWorkspaceAboveFirst", hint: "emptyWorkspaceAboveFirstHint" },
                            { title: "emptyWorkspaceAfterLast", hint: "emptyWorkspaceAfterLastHint" }
                        ]

                        delegate: RowLayout {
                            id: niriOption
                            required property var modelData
                            readonly property bool overview: modelData.title === "overviewBlurEnabled"
                            readonly property bool trailing: modelData.title === "emptyWorkspaceAfterLast"
                            Layout.fillWidth: true

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Appearance.px(1)

                                PanelText {
                                    Layout.fillWidth: true
                                    text: I18n.tr(niriOption.modelData.title)
                                    color: SettingsPalette.layer0Text
                                    wrapMode: Text.Wrap
                                }

                                PanelText {
                                    Layout.fillWidth: true
                                    text: I18n.tr(niriOption.modelData.hint)
                                    color: SettingsPalette.subtext
                                    font.pixelSize: Appearance.smallFontSize
                                    wrapMode: Text.Wrap
                                }
                            }

                            SettingSwitch {
                                useBarPalette: SettingsPalette.glassMode
                                checked: niriOption.overview ? ShellSettings.overviewBlurEnabled
                                    : niriOption.trailing || NiriService.emptyWorkspaceAboveFirst
                                enabled: NiriService.layoutReady && !niriOption.trailing
                                    && (niriOption.overview || !NiriService.layoutApplying)
                                onToggled: checked => {
                                    if (niriOption.overview)
                                        ShellSettings.overviewBlurEnabled = checked;
                                    else
                                        NiriService.applyLayout(checked);
                                }
                            }
                        }
                    }

                    PanelText {
                        Layout.fillWidth: true
                        visible: NiriService.layoutError !== ""
                        text: I18n.tr("niriLayoutApplyFailed")
                            + "\n" + NiriService.layoutError
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        color: SettingsPalette.error
                        font.pixelSize: Appearance.smallFontSize
                    }
                }

                SectionTitle {
                    icon: "󰝚"
                    objectName: "desktopSpectrum"
                    title: I18n.tr("desktopSpectrum")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true

                        PanelText {
                            Layout.fillWidth: true
                            text: I18n.tr("showDesktopSpectrum")
                            color: SettingsPalette.layer0Text
                            wrapMode: Text.Wrap
                        }

                        SettingSwitch {
                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.desktopSpectrumEnabled
                            onToggled: checked => ShellSettings.desktopSpectrumEnabled = checked
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: Math.max(2, Math.min(4, Math.floor(width / Appearance.px(128))))
                        columnSpacing: Appearance.spacingSmall
                        rowSpacing: Appearance.spacingSmall
                        uniformCellWidths: true

                        Repeater {
                            model: ShellSettings.desktopSpectrumStyles()

                            delegate: ChoiceChip {
                                required property string modelData
                                useBarPalette: SettingsPalette.glassMode
                                label: I18n.tr("spectrum_" + modelData)
                                selected: ShellSettings.desktopSpectrumStyle === modelData
                                onChosen: ShellSettings.desktopSpectrumStyle = modelData
                            }
                        }
                    }
                }

                SectionTitle {
                    icon: "󰛖"
                    objectName: "barFontSize"
                    title: I18n.tr("barFontSize")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        PanelText {
                            Layout.preferredWidth: Appearance.px(
                                I18n.language === "en_US" ? 150 : 118)
                            wrapMode: Text.Wrap
                            text: I18n.tr("font")
                        }

                        FontSelector {
                            Layout.fillWidth: true
                            currentValue: root.barFontFamilyDraft
                            onValueEdited: value => {
                                root.barFontFamilyDraft = value;
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        PanelText {
                            Layout.preferredWidth: Appearance.px(
                                I18n.language === "en_US" ? 150 : 118)
                            wrapMode: Text.Wrap
                            text: I18n.tr("monospaceFont")
                        }

                        FontSelector {
                            Layout.fillWidth: true
                            currentValue: root.monospaceFontFamilyDraft
                            onValueEdited: value => {
                                root.monospaceFontFamilyDraft = value;
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        PanelText {
                            Layout.preferredWidth: Appearance.px(
                                I18n.language === "en_US" ? 150 : 118)
                            wrapMode: Text.Wrap
                            text: I18n.tr("fontWeight")
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.spacingSmall

                            Repeater {
                                model: root.fontWeightOptions

                                delegate: ChoiceChip {

                                    useBarPalette: SettingsPalette.glassMode
                                    required property var modelData

                                    label: I18n.tr(modelData.key)
                                    selected: root.fontWeightDraft
                                        === modelData.value
                                    textWeight: modelData.value
                                    onChosen: root.fontWeightDraft =
                                        modelData.value
                                }
                            }
                        }
                    }

                    SliderRow {
                        label: I18n.tr("fontSize")
                        currentValue: root.barFontSizeDraft
                        from: 9
                        to: 24
                        stepSize: 1
                        decimals: 0
                        suffix: " px"
                        onMoved: value => {
                            root.barFontSizeDraft = Math.round(value);
                        }
                    }

                    SliderRow {
                        label: I18n.tr("overallScale")
                        currentValue: root.scaleDraft
                        from: 0.75
                        to: 1.5
                        stepSize: 0.05
                        decimals: 2
                        suffix: "×"
                        onMoved: value => root.scaleDraft = value
                    }

                    Rectangle {
                        id: confirmBarAppearanceButton

                        Layout.alignment: Qt.AlignRight
                        implicitWidth: confirmBarAppearanceRow.implicitWidth
                            + Appearance.px(22)
                        implicitHeight: Appearance.controlHeight
                        radius: Appearance.controlRadius
                        enabled: root.barAppearanceValid
                            && root.barAppearanceDirty
                        opacity: enabled ? 1 : 0.70
                        color: enabled ? SettingsPalette.primary : SettingsPalette.layer1Active

                        RowLayout {
                            id: confirmBarAppearanceRow
                            anchors.centerIn: parent
                            spacing: Appearance.spacingSmall

                            AppText {
                                text: "󰄬"
                                color: confirmBarAppearanceButton.enabled
                                    ? SettingsPalette.primaryText : SettingsPalette.layer1Text
                                font {
                                    family: Appearance.iconFontFamily
                                    weight: Font.Normal
                                    pixelSize: Appearance.px(14)
                                }
                            }

                            PanelText {
                                text: I18n.tr("confirm")
                                color: confirmBarAppearanceButton.enabled
                                    ? SettingsPalette.primaryText : SettingsPalette.layer1Text
                                font.pixelSize: Appearance.smallFontSize
                            }
                        }

                        MouseArea {
                            id: confirmBarAppearanceArea
                            anchors.fill: parent
                            enabled: parent.enabled
                            hoverEnabled: true
                            cursorShape: enabled
                                ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.applyBarAppearance()
                        }
                    }
                }

                SectionTitle {
                    icon: "󰅹"
                    objectName: "shadow"
                    title: I18n.tr("shadow")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true

                        SettingsDescription {
                            title: I18n.tr("barPopupShadow")
                            hint: I18n.tr("shadowHint")
                        }

                        SettingSwitch {

                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.shadowEnabled
                            onToggled: checked => {
                                ShellSettings.shadowEnabled = checked;
                            }
                        }
                    }

                    SliderRow {
                        enabled: ShellSettings.shadowEnabled
                        opacity: enabled ? 1 : 0.70
                        label: I18n.tr("blurRadius")
                        currentValue: ShellSettings.shadowBlurRadius
                        from: 0
                        to: 48
                        stepSize: 1
                        decimals: 0
                        suffix: " px"
                        onMoved: value => {
                            ShellSettings.shadowBlurRadius = Math.round(value);
                        }
                    }

                    SliderRow {
                        enabled: ShellSettings.shadowEnabled
                        opacity: enabled ? 1 : 0.70
                        label: I18n.tr("opacity")
                        currentValue: ShellSettings.shadowOpacity
                        from: 0
                        to: 0.9
                        stepSize: 0.05
                        decimals: 2
                        onMoved: value => ShellSettings.shadowOpacity = value
                    }

                    SliderRow {
                        enabled: ShellSettings.shadowEnabled
                        opacity: enabled ? 1 : 0.70
                        label: I18n.tr("verticalOffset")
                        currentValue: ShellSettings.shadowOffsetY
                        from: -12
                        to: 24
                        stepSize: 1
                        decimals: 0
                        suffix: " px"
                        onMoved: value => {
                            ShellSettings.shadowOffsetY = Math.round(value);
                        }
                    }
                }

                SectionTitle {
                    icon: "󰔛"
                    objectName: "animation"
                    title: I18n.tr("animation")
                }

                SettingCard {
                    SliderRow {
                        label: I18n.tr("animationDuration")
                        currentValue: ShellSettings.animationDuration
                        from: 100
                        to: 1200
                        stepSize: 10
                        decimals: 0
                        suffix: " ms"
                        onMoved: value => {
                            ShellSettings.animationDuration = Math.round(value);
                        }
                    }

                    PanelText {
                        text: I18n.tr("bezierCurve")
                        color: SettingsPalette.layer1Text
                    }

                    BezierCurveEditor {
                        Layout.fillWidth: true
                        curve: ShellSettings.popupBezierCurve
                        previewDuration: ShellSettings.animationDuration
                        onCurveEdited: next => {
                            ShellSettings.popupBezierX1 = next[0];
                            ShellSettings.popupBezierY1 = next[1];
                            ShellSettings.popupBezierX2 = next[2];
                            ShellSettings.popupBezierY2 = next[3];
                        }
                    }
                }

                SectionTitle {
                    icon: "󰃭"
                    objectName: "clock"
                    title: I18n.tr("clock")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        ColumnLayout {
                            id: alignmentLabel
                            readonly property int targetWidth: Appearance.px(
                                I18n.language === "en_US" ? 260 : 230)

                            Layout.preferredWidth: targetWidth
                            Layout.minimumWidth: Appearance.px(180)
                            Layout.maximumWidth: targetWidth
                            spacing: Appearance.px(1)

                            PanelText {
                                Layout.fillWidth: true
                                text: I18n.tr("barCenterAlignment")
                                color: SettingsPalette.layer0Text
                            }

                            PanelText {
                                Layout.fillWidth: true
                                Layout.maximumWidth: parent.width
                                text: I18n.tr("barCenterAlignmentHint")
                                color: SettingsPalette.subtext
                                wrapMode: Text.WordWrap
                                font.pixelSize: Appearance.smallFontSize
                            }
                        }

                        SettingsChoices {
                            Layout.fillWidth: true
                            options: [
                                { value: "group", label: I18n.tr("centerWholeGroup") },
                                { value: "clock", label: I18n.tr("centerOnClock") }
                            ]
                            currentValue: ShellSettings.barCenterAlignment
                            onChosen: value => ShellSettings.barCenterAlignment = value
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        PanelText {
                            Layout.preferredWidth: alignmentLabel.targetWidth
                            Layout.minimumWidth: Appearance.px(180)
                            Layout.maximumWidth: alignmentLabel.targetWidth
                            text: I18n.tr("hourCycle")
                            color: SettingsPalette.layer0Text
                        }

                        SettingsChoices {
                            Layout.fillWidth: true
                            options: [
                                { value: "12", label: I18n.tr("twelveHour") },
                                { value: "24", label: I18n.tr("twentyFourHour") }
                            ]
                            currentValue: ShellSettings.use12HourClock ? "12" : "24"
                            onChosen: value => {
                                // Commit any pending custom format before switching.
                                root.forceActiveFocus();
                                ShellSettings.setClockCycle(value === "12");
                            }
                        }
                    }

                    FormatRow {
                        label: I18n.tr("timeFormat")
                        currentValue: ShellSettings.timeFormat
                        hint: I18n.tr("timeFormatHint")
                        onAccepted: value => {
                            ShellSettings.timeFormat = value;
                        }
                    }

                    FormatRow {
                        label: I18n.tr("dateFormat")
                        currentValue: ShellSettings.dateFormat
                        hint: I18n.tr("dateFormatHint")
                        onAccepted: value => {
                            ShellSettings.dateFormat = value;
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        ColumnLayout {
                            readonly property int targetWidth: Appearance.px(
                                I18n.language === "en_US" ? 260 : 230)

                            Layout.preferredWidth: targetWidth
                            Layout.minimumWidth: Appearance.px(180)
                            Layout.maximumWidth: targetWidth
                            spacing: Appearance.px(1)

                            PanelText {
                                Layout.fillWidth: true
                                text: I18n.tr("weekStartsOn")
                                color: SettingsPalette.layer0Text
                            }

                            PanelText {
                                Layout.fillWidth: true
                                Layout.maximumWidth: parent.width
                                text: I18n.tr("weekStartsOnHint")
                                color: SettingsPalette.subtext
                                wrapMode: Text.WordWrap
                                font.pixelSize: Appearance.smallFontSize
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.spacingSmall

                            Repeater {
                                model: root.weekStartOptions

                                delegate: ChoiceChip {

                                    useBarPalette: SettingsPalette.glassMode
                                    required property var modelData

                                    label: modelData.label
                                    selected:
                                        ShellSettings.calendarWeekStart
                                            === modelData.value
                                    onChosen: {
                                        ShellSettings.calendarWeekStart =
                                            modelData.value;
                                    }
                                }
                            }
                        }
                    }
                }

                SectionTitle {
                    icon: "󰃭"
                    title: I18n.tr("calendarWeekly")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true
                        PanelText {
                            Layout.preferredWidth: Appearance.px(160)
                            text: I18n.tr("calendarPlacement")
                            color: SettingsPalette.layer0Text
                        }
                        SettingsChoices {
                            Layout.fillWidth: true
                            options: [
                                { value: "0", label: I18n.tr("calendarAttached") },
                                { value: "1", label: I18n.tr("calendarCentered") }
                            ]
                            currentValue: ShellSettings.calendarCentered ? "1" : "0"
                            onChosen: value => ShellSettings.calendarCentered = value === "1"
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PanelText {
                            Layout.preferredWidth: Appearance.px(160)
                            text: I18n.tr("calendarGrid")
                            color: SettingsPalette.layer0Text
                        }
                        SettingsChoices {
                            Layout.fillWidth: true
                            options: [
                                { value: "0", label: I18n.tr("calendarOutline") },
                                { value: "1", label: I18n.tr("calendarContrast") }
                            ]
                            currentValue: ShellSettings.calendarStrongGrid ? "1" : "0"
                            onChosen: value => ShellSettings.calendarStrongGrid = value === "1"
                        }
                    }
                    SliderRow {
                        label: I18n.tr("calendarHourOpacity")
                        currentValue: ShellSettings.calendarHourOpacity
                        from: 10
                        to: 100
                        stepSize: 10
                        decimals: 0
                        suffix: "%"
                        onMoved: value => ShellSettings.calendarHourOpacity = value
                    }
                    SliderRow {
                        label: I18n.tr("calendarDayOpacity")
                        currentValue: ShellSettings.calendarDayOpacity
                        from: 10
                        to: 100
                        stepSize: 10
                        decimals: 0
                        suffix: "%"
                        onMoved: value => ShellSettings.calendarDayOpacity = value
                    }
                }

                SectionTitle {
                    icon: "󰅇"
                    objectName: "clipboardStorage"
                    title: I18n.tr("clipboardStorage")
                }

                SettingCard {
                    SliderRow {
                        label: I18n.tr("clipboardMaxEntrySize")
                        currentValue: ShellSettings.clipboardMaxEntryMb
                        from: 1
                        to: 100
                        stepSize: 1
                        decimals: 0
                        suffix: " MB"
                        onMoved: value => {
                            ShellSettings.clipboardMaxEntryMb =
                                Math.round(value);
                        }
                    }

                    SliderRow {
                        label: I18n.tr("clipboardMaxEntries")
                        currentValue: ShellSettings.clipboardMaxEntries
                        from: 10
                        to: 500
                        stepSize: 10
                        decimals: 0
                        onMoved: value => {
                            ShellSettings.clipboardMaxEntries =
                                Math.round(value);
                        }
                    }
                }

                SectionTitle {
                    icon: "󰂚"
                    objectName: "notifications"
                    title: I18n.tr("notifications")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Appearance.px(1)

                            PanelText {
                                text: I18n.tr("doNotDisturb")
                                color: SettingsPalette.layer0Text
                            }

                            PanelText {
                                Layout.fillWidth: true
                                text: I18n.tr("notificationSettingsHint")
                                color: SettingsPalette.subtext
                                wrapMode: Text.WordWrap
                                font.pixelSize: Appearance.smallFontSize
                            }
                        }

                        SettingSwitch {

                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.doNotDisturb
                            onToggled: checked => {
                                ShellSettings.doNotDisturb = checked;
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignRight
                    Layout.topMargin: Appearance.px(4)
                    implicitWidth: resetText.implicitWidth + Appearance.px(24)
                    implicitHeight: Appearance.controlHeight
                    radius: Appearance.controlRadius
                    color: resetArea.containsMouse
                        ? SettingsPalette.layer1Active : SettingsPalette.layer1
                    border.width: 1
                    border.color: SettingsPalette.outline

                    PanelText {
                        id: resetText
                        anchors.centerIn: parent
                        text: "󰑓  " + I18n.tr("restoreDefaults")
                        color: SettingsPalette.layer1Text
                        font.pixelSize: Appearance.smallFontSize
                    }

                    MouseArea {
                        id: resetArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ShellSettings.resetDefaults();
                            root.barFontFamilyDraft =
                                ShellSettings.barFontFamily;
                            root.monospaceFontFamilyDraft =
                                ShellSettings.monospaceFontFamily;
                            root.fontWeightDraft = ShellSettings.fontWeight;
                            root.barFontSizeDraft = ShellSettings.barFontSize;
                            root.scaleDraft = ShellSettings.scale;
                        }
                    }
                }
            }
        }
    }
}
