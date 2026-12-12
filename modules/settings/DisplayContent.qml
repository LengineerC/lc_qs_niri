pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.common.widgets
import qs.services

Item {
    id: root

    signal closeRequested

    readonly property var transformOptions: [
        { value: "normal", label: I18n.tr("orientationNormal") },
        { value: "90", label: I18n.tr("orientation90") },
        { value: "180", label: I18n.tr("orientation180") },
        { value: "270", label: I18n.tr("orientation270") },
        { value: "flipped", label: I18n.tr("orientationFlipped") },
        { value: "flipped-90", label: I18n.tr("orientationFlipped90") },
        { value: "flipped-180",
            label: I18n.tr("orientationFlipped180") },
        { value: "flipped-270",
            label: I18n.tr("orientationFlipped270") }
    ]
    readonly property var bpcOptions: [6, 8, 10, 12, 14, 16]
        .map(value => ({
            value: value,
            label: value + " " + I18n.tr("bitsPerChannel")
        }))

    function indexForValue(model, value) {
        if (!model)
            return -1;
        for (let index = 0; index < model.length; index++) {
            if (String(model[index].value) === String(value))
                return index;
        }
        return -1;
    }

    function scaleOptions(currentScale) {
        const values = [1, 1.25, 1.5, 1.75, 2, 2.5, 3];
        const scale = Number(currentScale) || 1;
        if (!values.some(value => Math.abs(value - scale) < 0.001))
            values.push(scale);
        values.sort((first, second) => first - second);
        return values.map(value => ({
            value: value,
            label: Number(value).toFixed(
                Number.isInteger(value) ? 0 : 2) + "×"
        }));
    }

    onVisibleChanged: {
        if (visible) {
            OutputService.refresh();
            BrightnessService.refresh();
        }
    }

    component PanelText: AppText {
        color: SettingsPalette.layer1Text
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.fontSize
        }
    }

    component SettingCombo: Controls.ComboBox {
        id: control

        implicitHeight: Appearance.controlHeight
        leftPadding: Appearance.px(10)
        rightPadding: Appearance.px(30)
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.smallFontSize
        }

        contentItem: AppText {
            text: control.displayText
            color: control.enabled
                ? SettingsPalette.layer0Text : SettingsPalette.subtext
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            font: control.font
        }

        indicator: AppText {
            x: control.width - width - Appearance.px(10)
            anchors.verticalCenter: parent.verticalCenter
            text: "󰅀"
            color: SettingsPalette.subtext
            font {
                family: Appearance.iconFontFamily
                weight: Font.Normal
                pixelSize: Appearance.px(14)
            }
        }

        background: Rectangle {
            radius: Appearance.fieldRadius
            color: control.down
                ? SettingsPalette.layer1Active : SettingsPalette.layer1
            border.width: control.activeFocus ? 1 : 0
            border.color: SettingsPalette.primary
        }

        delegate: Controls.ItemDelegate {
            id: option
            required property int index
            required property var modelData

            width: control.width
            implicitHeight: Appearance.controlHeight
            highlighted: control.highlightedIndex === index
            contentItem: AppText {
                text: control.textRole
                    ? option.modelData[control.textRole] : option.modelData
                color: SettingsPalette.layer0Text
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                font: control.font
            }
            background: Rectangle {
                radius: Appearance.fieldRadius
                color: option.highlighted
                    ? SettingsPalette.layer1Active : "transparent"
            }
        }

        popup: Controls.Popup {
            y: control.height + Appearance.px(3)
            width: control.width
            implicitHeight: Math.min(
                contentItem.implicitHeight + Appearance.px(8),
                Appearance.px(300))
            padding: Appearance.px(4)

            contentItem: ListView {
                id: optionList
                property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: optionList; }
                clip: true
                implicitHeight: contentHeight
                model: control.popup.visible
                    ? control.delegateModel : null
                currentIndex: control.highlightedIndex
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

    component NumberField: AppTextField {
        implicitWidth: Appearance.px(105)
        implicitHeight: Appearance.controlHeight
        horizontalAlignment: TextInput.AlignHCenter
        color: SettingsPalette.layer0Text
        selectionColor: SettingsPalette.primaryContainer
        selectedTextColor: SettingsPalette.primaryContainerText
        selectByMouse: true
        validator: IntValidator {
            bottom: -32768
            top: 32767
        }
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.smallFontSize
        }
        background: Rectangle {
            radius: Appearance.fieldRadius
            color: SettingsPalette.layer1
            border.width: parent.activeFocus ? 1 : 0
            border.color: SettingsPalette.primary
        }
    }

    component BrightnessSlider: SettingSlider {

        useBarPalette: SettingsPalette.glassMode
        from: 1
        to: 100
        stepSize: 1
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: Appearance.pagePadding
        }
        spacing: Appearance.spacingMedium

        SettingsPageHeader {

            useBarPalette: SettingsPalette.glassMode
            icon: "󰍹"
            title: I18n.tr("displaySettings")
            onCloseClicked: root.closeRequested()

            ActionButton {

                useBarPalette: SettingsPalette.glassMode
                icon: "󰑐"
                label: I18n.tr("refresh")
                onClicked: OutputService.refresh()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: sessionHint.implicitHeight
                + Appearance.px(20)
            radius: Appearance.smallRadius
            color: SettingsPalette.accentWash

            RowLayout {
                anchors {
                    fill: parent
                    margins: Appearance.spacingMedium
                }
                spacing: Appearance.spacingSmall

                AppText {
                    text: "󰋼"
                    color: SettingsPalette.layer1Text
                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(17)
                    }
                }

                PanelText {
                    id: sessionHint
                    Layout.fillWidth: true
                    text: I18n.tr("displaySessionHint")
                    color: SettingsPalette.layer1Text
                    wrapMode: Text.WordWrap
                    font.pixelSize: Appearance.smallFontSize
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: OutputService.errorMessage.length > 0
            implicitHeight: errorText.implicitHeight + Appearance.px(20)
            radius: Appearance.smallRadius
            color: Appearance.withAlpha(
                SettingsPalette.errorContainer, 0.85)

            PanelText {
                id: errorText
                anchors {
                    fill: parent
                    margins: Appearance.spacingMedium
                }
                text: OutputService.errorMessage
                color: SettingsPalette.errorContainerText
                wrapMode: Text.WordWrap
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                id: displayScroll
                property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: displayScroll; }
                anchors.fill: parent
                visible: OutputService.outputs.length > 0
                contentWidth: width
                contentHeight: outputColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: outputColumn

                    width: displayScroll.width - (displayScroll.contentHeight > displayScroll.height ? Appearance.px(10) : 0)
                    spacing: Appearance.spacingMedium

                    DisplayArrangement {
                        Layout.fillWidth: true
                    }

                    Repeater {
                        model: ScriptModel {
                            values: OutputService.outputs.map(output => output.name)
                        }

                        delegate: Rectangle {
                            id: outputCard

                            MouseArea {
                                anchors.fill: parent
                                onClicked: forceActiveFocus()
                            }

                            required property string modelData
                            readonly property var output: OutputService.outputs.find(
                                output => output.name === modelData)
                            property var edits: ({})
                            property bool submitted: false
                            readonly property bool submitting: OutputService.applying
                                && OutputService.operationOutput === modelData
                            readonly property bool draftEnabled:
                                edits.enabled ?? output?.enabled ?? false
                            readonly property string draftMode:
                                edits.mode ?? output?.currentMode ?? "auto"
                            readonly property real draftScale: edits.scale ?? output?.scale ?? 1
                            readonly property string draftTransform:
                                edits.transform ?? output?.transform ?? "normal"
                            readonly property bool draftVrr: edits.vrr ?? output?.vrrEnabled ?? false
                            readonly property int draftMaxBpc: edits.maxBpc ?? output?.maxBpc ?? 8
                            readonly property var brightnessState:
                                BrightnessService.stateFor(modelData)
                            readonly property var scaleModel:
                                root.scaleOptions(output?.scale)

                            function edit(field, value) {
                                edits = Object.assign({}, edits, { [field]: value });
                            }

                            Connections {
                                target: OutputService
                                function onApplyFinished(success) {
                                    if (!outputCard.submitted
                                            || OutputService.operationOutput !== outputCard.modelData)
                                        return;
                                    if (success)
                                        outputCard.edits = ({});
                                    outputCard.submitted = false;
                                }
                            }

                            Layout.fillWidth: true
                            implicitHeight: cardContent.implicitHeight
                                + Appearance.px(24)
                            radius: Appearance.normalRadius
                            color: SettingsPalette.card
                            border.width: 1
                            border.color: SettingsPalette.cardEdge

                            ColumnLayout {
                                id: cardContent
                                enabled: !outputCard.submitting
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    margins: Appearance.spacingMedium
                                }
                                spacing: Appearance.px(11)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Appearance.spacingMedium

                                    Rectangle {
                                        implicitWidth: Appearance.px(44)
                                        implicitHeight: Appearance.px(44)
                                        radius: Appearance.cardRadius
                                        color: outputCard.draftEnabled
                                            ? SettingsPalette.primaryContainer
                                            : SettingsPalette.layer1Active

                                        AppText {
                                            anchors.centerIn: parent
                                            text: "󰍹"
                                            color: outputCard.draftEnabled
                                                ? SettingsPalette.primaryContainerText
                                                : SettingsPalette.subtext
                                            font {
                                                family: Appearance.iconFontFamily
                                                weight: Font.Normal
                                                pixelSize: Appearance.px(24)
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        PanelText {
                                            Layout.fillWidth: true
                                            text: outputCard.modelData
                                            color: SettingsPalette.layer0Text
                                            elide: Text.ElideRight
                                            font {
                                                pixelSize:
                                                    Appearance.largeFontSize
                                                weight: Font.DemiBold
                                            }
                                        }

                                        PanelText {
                                            Layout.fillWidth: true
                                            text: ((outputCard.output?.make ?? "")
                                                + " "
                                                + (outputCard.output?.model ?? ""))
                                                .trim()
                                            color: SettingsPalette.subtext
                                            elide: Text.ElideRight
                                            font.pixelSize:
                                                Appearance.smallFontSize
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: statusText.implicitWidth
                                            + Appearance.px(16)
                                        implicitHeight: Appearance.px(26)
                                        radius: Appearance.fullRadius
                                        color: outputCard.draftEnabled
                                            ? SettingsPalette.primaryContainer
                                            : SettingsPalette.layer1

                                        PanelText {
                                            id: statusText
                                            anchors.centerIn: parent
                                            text: outputCard.draftEnabled
                                                ? I18n.tr("displayConnected")
                                                : I18n.tr("displayDisabled")
                                            color: outputCard.draftEnabled
                                                ? SettingsPalette.primaryContainerText
                                                : SettingsPalette.subtext
                                            font.pixelSize:
                                                Appearance.smallFontSize
                                        }
                                    }

                                    SettingSwitch {

                                        useBarPalette: SettingsPalette.glassMode
                                        checked: outputCard.draftEnabled
                                        enabled: !OutputService.recovering
                                            && !(outputCard.output?.enabled
                                                && OutputService.enabledCount <= 1
                                                && outputCard.draftEnabled)
                                        onToggled: checked =>
                                            outputCard.edit("enabled", checked)
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 1
                                    color: SettingsPalette.outline
                                    opacity: 0.55
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Appearance.px(2)
                                    enabled: outputCard.draftEnabled
                                    opacity: enabled ? 1 : 0.70

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Appearance.spacingMedium

                                        AppText {
                                            text: "󰃠"
                                            color: outputCard.brightnessState
                                                    .available
                                                ? SettingsPalette.primary
                                                : SettingsPalette.subtext
                                            font {
                                                family:
                                                    Appearance.iconFontFamily
                                                weight: Font.Normal
                                                pixelSize: Appearance.px(19)
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            PanelText {
                                                Layout.fillWidth: true
                                                text: I18n.tr("brightness")
                                                color: SettingsPalette.layer0Text
                                            }

                                            PanelText {
                                                Layout.fillWidth: true
                                                visible: text.length > 0
                                                text: outputCard.brightnessState
                                                    .error
                                                    || outputCard
                                                        .brightnessState.reason
                                                color: outputCard
                                                        .brightnessState.error
                                                    ? SettingsPalette.error
                                                    : SettingsPalette.subtext
                                                elide: Text.ElideRight
                                                font.pixelSize:
                                                    Appearance.smallFontSize
                                            }
                                        }

                                        PanelText {
                                            Layout.preferredWidth:
                                                Appearance.px(48)
                                            horizontalAlignment: Text.AlignRight
                                            text: outputCard.brightnessState
                                                    .available
                                                ? Math.round(outputCard
                                                    .brightnessState.percent)
                                                    + "%"
                                                : "—"
                                            color: SettingsPalette.subtext
                                        }
                                    }

                                    BrightnessSlider {
                                        Layout.fillWidth: true
                                        enabled: outputCard.brightnessState
                                            .available
                                        value: outputCard.brightnessState
                                                .available
                                            ? outputCard.brightnessState
                                                .percent : 1
                                        onMoved:
                                            BrightnessService.setBrightness(
                                                outputCard.modelData,
                                                value)
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Appearance.spacingMedium
                                    enabled: outputCard.draftEnabled
                                    opacity: enabled ? 1 : 0.70

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Appearance.spacingTiny

                                        PanelText {
                                            text: I18n.tr(
                                                "resolutionRefresh")
                                            color: SettingsPalette.subtext
                                            font.pixelSize:
                                                Appearance.smallFontSize
                                        }

                                        SettingCombo {
                                            Layout.fillWidth: true
                                            model: outputCard.output?.modes ?? []
                                            textRole: "label"
                                            valueRole: "value"
                                            currentIndex:
                                                root.indexForValue(
                                                    model,
                                                    outputCard.draftMode)
                                            onActivated:
                                                outputCard.edit("mode", currentValue)
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.preferredWidth:
                                            Appearance.px(115)
                                        spacing: Appearance.spacingTiny

                                        PanelText {
                                            text: I18n.tr("displayScale")
                                            color: SettingsPalette.subtext
                                            font.pixelSize:
                                                Appearance.smallFontSize
                                        }

                                        SettingCombo {
                                            Layout.fillWidth: true
                                            model: outputCard.scaleModel
                                            textRole: "label"
                                            valueRole: "value"
                                            currentIndex:
                                                root.indexForValue(
                                                    model,
                                                    outputCard.draftScale)
                                            onActivated:
                                                outputCard.edit("scale", currentValue)
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.preferredWidth:
                                            Appearance.px(175)
                                        spacing: Appearance.spacingTiny

                                        PanelText {
                                            text: I18n.tr("orientation")
                                            color: SettingsPalette.subtext
                                            font.pixelSize:
                                                Appearance.smallFontSize
                                        }

                                        SettingCombo {
                                            Layout.fillWidth: true
                                            model: root.transformOptions
                                            textRole: "label"
                                            valueRole: "value"
                                            currentIndex:
                                                root.indexForValue(
                                                    model,
                                                    outputCard.draftTransform)
                                            onActivated:
                                                outputCard.edit("transform", currentValue)
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Appearance.spacingMedium
                                    enabled: outputCard.draftEnabled
                                    opacity: enabled ? 1 : 0.70

                                    ColumnLayout {
                                        visible: outputCard.output?.vrrSupported ?? false
                                        Layout.preferredWidth: Appearance.px(160)
                                        spacing: Appearance.spacingTiny

                                        PanelText {
                                            text: I18n.tr(
                                                "variableRefreshRate")
                                            color: SettingsPalette.subtext
                                            font.pixelSize:
                                                Appearance.smallFontSize
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                            implicitHeight: Appearance.controlHeight
                                            SettingSwitch {
                                                anchors.verticalCenter: parent.verticalCenter
                                                useBarPalette: SettingsPalette.glassMode
                                                checked: outputCard.draftVrr
                                                onToggled: checked => outputCard.edit("vrr", checked)
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: Appearance.spacingTiny

                                        PanelText {
                                            text: I18n.tr("colorDepth")
                                            color: SettingsPalette.subtext
                                            font.pixelSize:
                                                Appearance.smallFontSize
                                        }

                                        SettingCombo {
                                            Layout.fillWidth: true
                                            model: root.bpcOptions
                                            textRole: "label"
                                            valueRole: "value"
                                            currentIndex:
                                                root.indexForValue(
                                                    model,
                                                    outputCard.draftMaxBpc)
                                            onActivated:
                                                outputCard.edit("maxBpc", currentValue)
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true

                                    PanelText {
                                        Layout.fillWidth: true
                                        text: outputCard.output?.enabled
                                            ? outputCard.output
                                                .logicalWidth
                                                + " × "
                                                + outputCard.output
                                                    .logicalHeight
                                                + "  @  "
                                                + outputCard.output.x
                                                + ", "
                                                + outputCard.output.y
                                            : I18n.tr("displayDisabled")
                                        color: SettingsPalette.subtext
                                        font.pixelSize:
                                            Appearance.smallFontSize
                                    }

                                    ActionButton {

                                        useBarPalette: SettingsPalette.glassMode
                                        primary: true
                                        icon: outputCard.submitting
                                            ? "󰦖" : "󰄬"
                                        label: outputCard.submitting
                                            ? I18n.tr("applying")
                                            : I18n.tr("apply")
                                        enabled: !OutputService.applying
                                            && !OutputService.recovering
                                            && OutputService.persistenceReady
                                        opacity: OutputService.persistenceReady
                                            && !OutputService.recovering ? 1 : 0.4
                                        onClicked: {
                                            if (!outputCard.output)
                                                return;
                                            outputCard.submitted = OutputService.applyOutput(
                                                outputCard.modelData,
                                                outputCard.draftEnabled,
                                                outputCard.draftMode,
                                                outputCard.draftScale,
                                                outputCard.draftTransform,
                                                outputCard.output.automaticPosition,
                                                outputCard.output.x,
                                                outputCard.output.y,
                                                outputCard.draftVrr,
                                                outputCard.draftMaxBpc);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    policy: Controls.ScrollBar.AsNeeded
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                visible: !OutputService.refreshing
                    && OutputService.outputs.length === 0
                spacing: Appearance.spacingSmall

                AppText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "󰶐"
                    color: SettingsPalette.primary
                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(44)
                    }
                }

                PanelText {
                    Layout.alignment: Qt.AlignHCenter
                    text: I18n.tr("noOutputs")
                    color: SettingsPalette.subtext
                }
            }

            Controls.BusyIndicator {
                anchors.centerIn: parent
                visible: OutputService.refreshing
                    && OutputService.outputs.length === 0
                running: visible
            }
        }
    }
}
