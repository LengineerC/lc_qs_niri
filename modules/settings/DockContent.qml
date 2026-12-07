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

    component PanelText: AppText {
        color: SettingsPalette.layer1Text
        font {
            family: Appearance.fontFamily
            pixelSize: Appearance.fontSize
        }
    }

    component SectionTitle: RowLayout {
        required property string icon
        required property string title

        Layout.fillWidth: true
        Layout.topMargin: Appearance.px(4)
        spacing: Appearance.spacingSmall

        AppText {
            text: parent.icon
            color: SettingsPalette.primary
            font {
                family: Appearance.iconFontFamily
                weight: Font.Normal
                pixelSize: Appearance.px(17)
            }
        }

        PanelText {
            text: parent.title
            color: SettingsPalette.layer0Text
            font {
                pixelSize: Appearance.fontSize + Appearance.px(1)
                weight: Font.DemiBold
            }
        }
    }

    component SettingCard: SurfaceCard {
        useBarPalette: SettingsPalette.glassMode
        onBackgroundClicked: root.forceActiveFocus()
    }

    component LabeledSwitch: RowLayout {
        id: switchRow

        required property string title
        required property string hint
        required property bool checked
        signal toggled(bool checked)

        Layout.fillWidth: true

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Appearance.px(1)

            PanelText {
                text: switchRow.title
                color: SettingsPalette.layer0Text
            }

            PanelText {
                Layout.fillWidth: true
                text: switchRow.hint
                color: SettingsPalette.subtext
                font.pixelSize: Appearance.smallFontSize
                wrapMode: Text.Wrap
            }
        }

        SettingSwitch {
            useBarPalette: SettingsPalette.glassMode
            checked: switchRow.checked
            onToggled: checked => switchRow.toggled(checked)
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
            id: pageHeader

            useBarPalette: SettingsPalette.glassMode
            height: implicitHeight
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: Appearance.pagePadding
            }
            icon: "󰨇"
            title: I18n.tr("dockSettings")
            onCloseClicked: root.closeRequested()
        }

        Flickable {
            id: flickable

            property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: flickable; }

            anchors {
                top: pageHeader.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                topMargin: Appearance.px(5)
                leftMargin: Appearance.px(18)
                rightMargin: Appearance.px(10)
                bottomMargin: Appearance.px(14)
            }
            contentWidth: width
            contentHeight: dockColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Controls.ScrollBar.vertical: Controls.ScrollBar {
                policy: Controls.ScrollBar.AsNeeded
            }

            ColumnLayout {
                id: dockColumn

                width: flickable.width - Appearance.px(10)
                spacing: Appearance.spacingSmall

                SectionTitle {
                    icon: "󰨇"
                    title: I18n.tr("dock")
                }

                SettingCard {
                    LabeledSwitch {
                        title: I18n.tr("dockEnabled")
                        hint: I18n.tr("dockEnabledHint")
                        checked: ShellSettings.dockEnabled
                        onToggled: checked =>
                            ShellSettings.dockEnabled = checked
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: Appearance.spacingSmall

                        PanelText {
                            text: I18n.tr("dockPosition")
                            Layout.fillWidth: true
                            color: SettingsPalette.layer0Text
                        }

                        Repeater {
                            model: ["bottom", "top", "left", "right"]

                            delegate: ChoiceChip {
                                required property string modelData

                                useBarPalette: SettingsPalette.glassMode
                                Layout.minimumWidth: Appearance.px(52)
                                Layout.preferredWidth: Appearance.px(72)
                                Layout.fillWidth: false
                                label: I18n.tr("dock" + modelData.charAt(0)
                                    .toUpperCase() + modelData.slice(1))
                                selected: ShellSettings.dockPosition
                                    === modelData
                                onChosen: ShellSettings.dockPosition =
                                    modelData
                            }
                        }
                    }
                }

                SectionTitle {
                    icon: "󰒓"
                    title: I18n.tr("dockIconSize")
                }

                SettingCard {
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        PanelText {
                            Layout.preferredWidth: Appearance.px(
                                I18n.language === "en_US" ? 150 : 118)
                            text: I18n.tr("dockIconSize")
                        }

                        SettingSlider {
                            useBarPalette: SettingsPalette.glassMode
                            Layout.fillWidth: true
                            from: 28
                            to: 64
                            stepSize: 1
                            value: ShellSettings.dockIconSize
                            onMoved: ShellSettings.dockIconSize =
                                Math.round(value)
                        }

                        Rectangle {
                            Layout.preferredWidth: Appearance.px(58)
                            implicitHeight: Appearance.compactControlHeight
                            radius: Appearance.fieldRadius
                            color: SettingsPalette.layer1

                            PanelText {
                                anchors.centerIn: parent
                                text: ShellSettings.dockIconSize + " px"
                                color: SettingsPalette.subtext
                                font.pixelSize: Appearance.smallFontSize
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Appearance.spacingMedium

                        PanelText {
                            Layout.preferredWidth: Appearance.px(
                                I18n.language === "en_US" ? 150 : 118)
                            text: I18n.tr("dockMagnification")
                        }

                        SettingSlider {
                            useBarPalette: SettingsPalette.glassMode
                            Layout.fillWidth: true
                            from: 1
                            to: 1.8
                            stepSize: 0.01
                            value: ShellSettings.dockMagnification
                            enabled: ShellSettings.dockMagnificationEnabled
                            onMoved: ShellSettings.dockMagnification = value
                        }

                        PanelText {
                            Layout.preferredWidth: Appearance.px(58)
                            text: Number(ShellSettings.dockMagnification)
                                .toFixed(2) + "×"
                            color: SettingsPalette.subtext
                            font.pixelSize: Appearance.smallFontSize
                        }
                    }

                    LabeledSwitch {
                        title: I18n.tr("dockMagnificationEnabled")
                        hint: I18n.tr("dockMagnificationHint")
                        checked: ShellSettings.dockMagnificationEnabled
                        onToggled: checked =>
                            ShellSettings.dockMagnificationEnabled = checked
                    }
                }

                SectionTitle {
                    icon: "󰐃"
                    title: I18n.tr("dockRunningApps")
                }

                SettingCard {
                    LabeledSwitch {
                        title: I18n.tr("dockShowRunning")
                        hint: I18n.tr("dockShowRunningHint")
                        checked: ShellSettings.dockShowRunning
                        onToggled: checked =>
                            ShellSettings.dockShowRunning = checked
                    }

                }

                SectionTitle {
                    icon: "󰤮"
                    title: I18n.tr("dockPin")
                }

                SettingCard {
                    Repeater {
                        model: ShellSettings.dockPinnedApps

                        delegate: RowLayout {
                            required property string modelData
                            required property int index

                            Layout.fillWidth: true
                            spacing: Appearance.spacingSmall

                            PanelText {
                                Layout.fillWidth: true
                                text: modelData
                                elide: Text.ElideRight
                            }

                            ActionButton {
                                useBarPalette: SettingsPalette.glassMode
                                compact: true
                                icon: "󰅖"
                                label: ""
                                onClicked: ShellSettings.setDockPinned(false,
                                    modelData)
                            }
                        }
                    }

                    PanelText {
                        visible: ShellSettings.dockPinnedApps.length === 0
                        Layout.fillWidth: true
                        text: I18n.tr("dockEmptyHint")
                        color: SettingsPalette.subtext
                        font.pixelSize: Appearance.smallFontSize
                        wrapMode: Text.Wrap
                    }
                }

                Item {
                    Layout.preferredHeight: Appearance.px(4)
                }
            }
        }
    }
}
