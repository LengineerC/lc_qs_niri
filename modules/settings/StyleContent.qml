pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Dialogs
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

    readonly property var schemes: [
        {
            value: "scheme-content",
            key: "schemeContent"
        },
        {
            value: "scheme-expressive",
            key: "schemeExpressive"
        },
        {
            value: "scheme-fidelity",
            key: "schemeFidelity"
        },
        {
            value: "scheme-fruit-salad",
            key: "schemeFruitSalad"
        },
        {
            value: "scheme-monochrome",
            key: "schemeMonochrome"
        },
        {
            value: "scheme-neutral",
            key: "schemeNeutral"
        },
        {
            value: "scheme-rainbow",
            key: "schemeRainbow"
        },
        {
            value: "scheme-tonal-spot",
            key: "schemeTonalSpot"
        },
        {
            value: "scheme-vibrant",
            key: "schemeVibrant"
        }
    ]
    readonly property var wallpaperModes: [
        {
            value: "Stretch",
            key: "wallpaperStretch"
        },
        {
            value: "PreserveAspectFit",
            key: "wallpaperFit"
        },
        {
            value: "PreserveAspectCrop",
            key: "wallpaperFill"
        },
        {
            value: "Tile",
            key: "wallpaperTile"
        },
        {
            value: "TileVertically",
            key: "wallpaperVerticalTile"
        },
        {
            value: "TileHorizontally",
            key: "wallpaperHorizontalTile"
        },
        {
            value: "Pad",
            key: "wallpaperCover"
        }
    ]
    readonly property var wallpaperTransitions: [
        {
            value: "none",
            key: "wallpaperTransitionNone"
        },
        {
            value: "fade",
            key: "wallpaperTransitionFade"
        },
        {
            value: "wipe",
            key: "wallpaperTransitionWipe"
        },
        {
            value: "disc",
            key: "wallpaperTransitionDisc"
        },
        {
            value: "stripes",
            key: "wallpaperTransitionStripes"
        },
        {
            value: "iris",
            key: "wallpaperTransitionIris"
        },
        {
            value: "pixelate",
            key: "wallpaperTransitionPixelate"
        },
        {
            value: "portal",
            key: "wallpaperTransitionPortal"
        },
        {
            value: "random",
            key: "random"
        }
    ]

    FileDialog {
        id: wallpaperFileDialog
        title: I18n.tr("chooseWallpaper")
        currentFolder: WallpaperService.fileUrl(WallpaperService.directory)
        fileMode: FileDialog.OpenFile
        nameFilters: ["Images (*.jpg *.jpeg *.png *.webp)"]
        onAccepted: WallpaperService.apply(selectedFile)
    }

    FolderDialog {
        id: wallpaperFolderDialog
        title: I18n.tr("chooseWallpaperDirectory")
        currentFolder: WallpaperService.fileUrl(WallpaperService.directory)
        onAccepted: WallpaperService.setDirectory(selectedFolder)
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
            id: stylePageHeader

            height: implicitHeight
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: Appearance.pagePadding
            }
            icon: "󰏘"
            title: I18n.tr("style")
            onCloseClicked: root.closeRequested()

            PanelText {
                visible: Theme.generating
                text: I18n.tr("generating")
                color: SettingsPalette.primary
                font.pixelSize: Appearance.smallFontSize
            }
        }

        SettingsScrollArea {
            id: styleFlickable
            pageHeading: stylePageHeader

            ColumnLayout {
                id: styleColumn

                width: parent.width
                spacing: Appearance.spacingMedium

                SettingsWallpaperFrame {
                    Layout.fillWidth: true
                    implicitHeight: Appearance.px(196)
                    radius: Appearance.featureRadius
                    color: SettingsPalette.primaryContainer
                    border.width: 1
                    border.color: SettingsPalette.cardEdge

                    AppText {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -Appearance.px(16)
                        text: "󰸉"
                        visible: wallpaperPreview.status !== Image.Ready
                        color: SettingsPalette.primaryContainerText
                        opacity: 0.55
                        font.family: Appearance.iconFontFamily
                        font.pixelSize: Appearance.px(54)
                    }

                    Image {
                        id: wallpaperPreview
                        anchors.fill: parent
                        source: WallpaperService.fileUrl(WallpaperService.currentPath)
                        sourceSize.width: Math.max(1, Math.ceil(width * (Window.window?.devicePixelRatio ?? 1)))
                        fillMode: WallpaperService.imageFillMode
                        asynchronous: true
                        cache: false
                        smooth: true
                        mipmap: true
                    }

                    Rectangle {
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                        height: Appearance.px(82)
                        gradient: Gradient {
                            GradientStop { position: 0; color: "transparent" }
                            GradientStop { position: 1; color: "#cc000000" }
                        }

                        RowLayout {
                            anchors {
                                fill: parent
                                topMargin: Appearance.px(26)
                                leftMargin: Appearance.px(12)
                                rightMargin: Appearance.px(12)
                            }
                            spacing: Appearance.spacingSmall

                            PanelText {
                                Layout.fillWidth: true
                                text: WallpaperService.currentPath || I18n.tr("noWallpaperSelected")
                                color: "white"
                                elide: Text.ElideMiddle
                                font.pixelSize: Appearance.smallFontSize
                            }

                            ActionButton {
                                useBarPalette: SettingsPalette.glassMode
                                icon: "󰈔"
                                label: I18n.tr("chooseFile")
                                onClicked: wallpaperFileDialog.open()
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Appearance.spacingSmall

                    ActionButton {
                        useBarPalette: SettingsPalette.glassMode
                        icon: "󰒮"
                        label: I18n.tr("previous")
                        enabled: WallpaperService.wallpapers.length > 0
                        opacity: enabled ? 1 : 0.4
                        onClicked: WallpaperService.previous()
                    }

                    ActionButton {
                        useBarPalette: SettingsPalette.glassMode
                        icon: "󰒝"
                        label: I18n.tr("random")
                        enabled: WallpaperService.wallpapers.length > 0
                        opacity: enabled ? 1 : 0.4
                        onClicked: WallpaperService.random()
                    }

                    ActionButton {
                        useBarPalette: SettingsPalette.glassMode
                        icon: "󰒭"
                        label: I18n.tr("next")
                        enabled: WallpaperService.wallpapers.length > 0
                        opacity: enabled ? 1 : 0.4
                        onClicked: WallpaperService.next()
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    ActionButton {
                        useBarPalette: SettingsPalette.glassMode
                        icon: "󰉋"
                        label: I18n.tr("wallpaperDirectory")
                        onClicked: wallpaperFolderDialog.open()
                    }
                }

                SettingsCard {
                    PanelText {
                        text: I18n.tr("wallpaperDisplayMode")
                        color: SettingsPalette.layer0Text
                        font.weight: Font.DemiBold
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: I18n.language === "en_US" || styleColumn.width < Appearance.px(640) ? 4 : 7
                        uniformCellWidths: true
                        columnSpacing: Appearance.px(5)
                        rowSpacing: Appearance.px(5)

                        Repeater {
                            model: root.wallpaperModes

                            delegate: ChoiceChip {
                                useBarPalette: SettingsPalette.glassMode
                                required property var modelData

                                label: I18n.tr(modelData.key)
                                selected: ShellSettings.wallpaperFillMode === modelData.value
                                onChosen: ShellSettings.wallpaperFillMode = modelData.value
                            }
                        }
                    }
                }

                SettingsCard {
                    PanelText {
                        text: I18n.tr("wallpaperTransition")
                        color: SettingsPalette.layer0Text
                        font.weight: Font.DemiBold
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        uniformCellWidths: true
                        columnSpacing: Appearance.px(5)
                        rowSpacing: Appearance.px(5)

                        Repeater {
                            model: root.wallpaperTransitions

                            delegate: ChoiceChip {
                                useBarPalette: SettingsPalette.glassMode
                                required property var modelData

                                label: I18n.tr(modelData.key)
                                selected: ShellSettings.wallpaperTransition === modelData.value
                                onChosen: ShellSettings.wallpaperTransition = modelData.value
                            }
                        }
                    }
                }

                SettingsCard {
                    RowLayout {
                        Layout.fillWidth: true

                        SettingsDescription {
                            title: I18n.tr("wallpaperAutoTheme")
                            hint: I18n.tr("wallpaperAutoThemeHint")
                        }

                        SettingSwitch {
                            useBarPalette: SettingsPalette.glassMode
                            checked: ShellSettings.wallpaperAutoTheme
                            onToggled: checked => ShellSettings.wallpaperAutoTheme = checked
                        }
                    }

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

                    PanelText {
                        text: I18n.tr("matugenScheme")
                        color: SettingsPalette.layer0Text
                        font.weight: Font.DemiBold
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        uniformCellWidths: true
                        columnSpacing: Appearance.px(6)
                        rowSpacing: Appearance.px(6)

                        Repeater {
                            model: root.schemes

                            delegate: ActionButton {
                                useBarPalette: SettingsPalette.glassMode
                                required property var modelData
                                Layout.fillWidth: true
                                icon: "󰏘"
                                label: I18n.tr(modelData.key)
                                selected: Theme.scheme === modelData.value
                                onClicked: Theme.setScheme(modelData.value)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    PanelText {
                        Layout.fillWidth: true
                        text: I18n.tr("wallpapers") + "  " + WallpaperService.wallpapers.length
                        color: SettingsPalette.layer0Text
                        font.weight: Font.DemiBold
                    }

                    PanelText {
                        Layout.maximumWidth: styleColumn.width * 0.65
                        text: WallpaperService.directory
                        color: SettingsPalette.subtext
                        elide: Text.ElideMiddle
                        font.pixelSize: Appearance.smallFontSize
                    }
                }

                GridView {
                    id: wallpaperGrid
                    property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: wallpaperGrid; }

                    readonly property int columnCount:
                        width >= Appearance.px(660) ? 3 : 2

                    Layout.fillWidth: true
                    visible: count > 0
                    Layout.preferredHeight: Math.min(Appearance.px(680),
                        Math.ceil(count / columnCount) * cellHeight)
                    clip: true
                    cellWidth: Math.floor(width / columnCount)
                    cellHeight: Math.max(
                        Appearance.px(160),
                        Math.round(cellWidth * 0.62))
                    model: WallpaperService.wallpapers

                    delegate: Item {
                        id: wallpaperTile
                        required property var modelData
                        width: wallpaperGrid.cellWidth
                        height: wallpaperGrid.cellHeight

                        SettingsWallpaperFrame {
                            anchors {
                                fill: parent
                                margins: Appearance.spacingTiny
                            }
                            radius: Appearance.smallRadius
                            color: SettingsPalette.layer1
                            border.width: wallpaperTile.modelData === WallpaperService.currentPath ? 3 : 1
                            border.color: wallpaperTile.modelData === WallpaperService.currentPath ? SettingsPalette.primary : SettingsPalette.outline

                            Image {
                                anchors.fill: parent
                                source: WallpaperService.previewUrl(wallpaperTile.modelData)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: Math.ceil(width)
                                sourceSize.height: Math.ceil(height)
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: WallpaperService.apply(wallpaperTile.modelData)
                            }
                        }
                    }

                    Controls.ScrollBar.vertical: Controls.ScrollBar {
                        policy: Controls.ScrollBar.AsNeeded
                    }
                }
            }
        }
    }
}
