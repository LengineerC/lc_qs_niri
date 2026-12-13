pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import "../../common/ThemeColors.js" as ThemeColors

SettingsCard {
    id: root

    readonly property bool automatic: ShellSettings.wallpaperAutoTheme
    readonly property bool hasOverrides: Object.keys(Theme.overrides).length > 0
    readonly property var roleLabels: ({
        primary: I18n.tr("themePrimary"),
        secondary: I18n.tr("themeSecondary"),
        tertiary: I18n.tr("themeTertiary"),
        primary_container: I18n.tr("themePrimaryContainer"),
        secondary_container: I18n.tr("themeSecondaryContainer"),
        tertiary_container: I18n.tr("themeTertiaryContainer")
    })

    component Label: AppText {
        color: SettingsPalette.layer0Text
        font.pixelSize: Appearance.fontSize
    }

    readonly property SettingsColorPicker colorPicker: SettingsColorPicker {
        id: picker

        property string role: ""
        allowAlpha: role !== ""
        title: role ? root.roleLabels[role] : I18n.tr("chooseColor")
        onAccepted: color => {
            if (role)
                Theme.setOverride(role, color);
            else
                Theme.fromColor(color);
        }
    }

    function pickColor(role, value) {
        picker.role = role;
        picker.pick(value);
    }

    RowLayout {
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: I18n.tr("colorMode")
        }
        SettingsModePicker {}
    }

    RowLayout {
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            text: I18n.tr("themeSource")
        }
        SettingsChoices {
            options: [
                { value: "auto", label: I18n.tr("themeWallpaper") },
                { value: "manual", label: I18n.tr("themeCustom") }
            ]
            currentValue: root.automatic ? "auto" : "manual"
            onChosen: value => {
                if (value === "auto")
                    ShellSettings.wallpaperAutoTheme = true;
                else if (root.automatic)
                    Theme.fromColor(ShellSettings.customThemeColor || Theme.sourceColor);
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacingSmall

        SettingsDescription {
            title: I18n.tr("themeSeed")
            hint: I18n.tr(root.automatic ? "themeWallpaperHint" : "themeCustomHint")
        }

        Rectangle {
            implicitWidth: Appearance.px(130)
            implicitHeight: Appearance.controlHeight
            radius: Appearance.fieldRadius
            color: SettingsPalette.layer1
            border.width: hexField.activeFocus ? 1 : 0
            border.color: hexField.acceptableInput ? SettingsPalette.primary : SettingsPalette.error

            Rectangle {
                id: preview
                anchors.left: parent.left
                anchors.leftMargin: Appearance.spacingSmall
                anchors.verticalCenter: parent.verticalCenter
                width: Appearance.px(22)
                height: width
                radius: width / 2
                color: ThemeColors.hex(hexField.text) || Theme.seedColor
                border.width: 1
                border.color: SettingsPalette.cardEdge
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pickColor("", preview.color)
                }
            }

            AppTextField {
                id: hexField
                anchors {
                    left: preview.right
                    right: parent.right
                    top: parent.top
                    bottom: parent.bottom
                    margins: Appearance.spacingTiny
                }
                padding: 0
                background: null
                color: SettingsPalette.layer0Text
                font.pixelSize: Appearance.smallFontSize
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                selectByMouse: true
                readOnly: root.automatic
                function resetText() {
                    text = Qt.binding(() => Theme.seedColor.toUpperCase());
                }
                Component.onCompleted: resetText()
                onReadOnlyChanged: resetText()
                validator: RegularExpressionValidator { regularExpression: /#?[0-9a-fA-F]{6}/ }
                onAccepted: Theme.fromColor(text)
                Keys.onEscapePressed: resetText()
            }
        }

        ActionButton {
            useBarPalette: SettingsPalette.glassMode
            readonly property bool edited: !root.automatic
                && ThemeColors.hex(hexField.text) !== Theme.seedColor
            enabled: !edited || hexField.acceptableInput
            icon: edited ? "󰄬" : "󰏘"
            label: I18n.tr(edited ? "apply" : "chooseColor")
            onClicked: {
                if (edited)
                    Theme.fromColor(hexField.text);
                else
                    root.pickColor("", Theme.seedColor);
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !root.automatic
        spacing: Appearance.spacingTiny
        Repeater {
            model: ["#cf465b", "#e67838", "#c5a02b", "#519766", "#008d87",
                "#227ebd", "#445dcc", "#8754c9", "#bf508e", "#637488"]
            delegate: Rectangle {
                required property string modelData
                Layout.fillWidth: true
                implicitHeight: Appearance.compactControlHeight
                radius: Appearance.fieldRadius
                color: modelData
                scale: presetMouse.pressed ? 0.92 : presetMouse.containsMouse ? 1.04 : 1
                Label {
                    anchors.centerIn: parent
                    visible: Theme.seedColor === parent.modelData
                    text: "󰄬"
                    font.family: Appearance.iconFontFamily
                    color: Theme.relativeLuminance(parent.color) > 0.18 ? "black" : "white"
                }
                MouseArea {
                    id: presetMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Theme.fromColor(parent.modelData)
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Appearance.spacingTiny
        SettingsDescription {
            title: I18n.tr("themeAdjust") + " · " + I18n.tr(Theme.mode)
            hint: I18n.tr("themeAdjustHint")
        }
        ActionButton {
            useBarPalette: SettingsPalette.glassMode
            compact: true
            icon: "󰑐"
            label: I18n.tr("reset")
            enabled: root.hasOverrides
            onClicked: Theme.resetOverrides()
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: root.width < Appearance.px(540) ? 2 : 3
        uniformCellWidths: true
        rowSpacing: Appearance.spacingTiny
        columnSpacing: Appearance.spacingTiny
        Repeater {
            model: ThemeColors.roles
            delegate: Rectangle {
                id: tile
                required property string modelData
                readonly property color swatch: Theme.palette[Theme.qmlPropertyFor(modelData)]
                readonly property bool customized: !!Theme.overrides[modelData]

                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: Appearance.px(54)
                radius: Appearance.fieldRadius
                color: tileMouse.containsMouse ? SettingsPalette.layer1Hover : SettingsPalette.layer1
                border.width: customized ? 1 : 0
                border.color: Appearance.withAlpha(swatch, 0.65)

                MouseArea {
                    id: tileMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: root.pickColor(tile.modelData, tile.swatch)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Appearance.spacingSmall
                    spacing: Appearance.spacingSmall
                    Rectangle {
                        implicitWidth: Appearance.compactControlHeight
                        implicitHeight: implicitWidth
                        radius: width / 2
                        color: tile.swatch
                        border.width: 1
                        border.color: SettingsPalette.cardEdge
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Label {
                            Layout.fillWidth: true
                            text: root.roleLabels[tile.modelData]
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.smallFontSize
                            font.weight: Font.DemiBold
                        }
                        Label {
                            text: tile.swatch.toString().toUpperCase()
                            color: SettingsPalette.subtext
                            font.pixelSize: Appearance.smallFontSize
                        }
                    }
                    Label {
                        visible: tile.customized
                        Layout.preferredWidth: Appearance.px(24)
                        Layout.fillHeight: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "󰑐"
                        font.family: Appearance.iconFontFamily
                        MouseArea {
                            id: resetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Theme.setOverride(tile.modelData, "")
                        }
                        StyledToolTip {
                            useBarPalette: SettingsPalette.glassMode
                            visible: resetMouse.containsMouse
                            text: I18n.tr("reset")
                        }
                    }
                }
            }
        }
    }
}
