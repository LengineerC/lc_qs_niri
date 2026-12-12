pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import qs.common
import qs.common.widgets

Item {
    id: root

    required property bool compact
    required property int currentPage
    signal pageRequested(int page)

    implicitWidth: Appearance.px(compact ? 76 : I18n.language === "en_US" ? 234 : 206)

    ColumnLayout {
        id: menu
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Appearance.px(14)
            topMargin: Appearance.px(25)
        }
        spacing: Appearance.px(4)

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.compact ? 0 : Appearance.spacingSmall
            Layout.bottomMargin: Appearance.px(16)
            spacing: Appearance.px(12)

            Item {
                Layout.preferredWidth: Appearance.px(46)
                Layout.preferredHeight: Appearance.px(46)
                Rectangle {
                    anchors.centerIn: parent
                    width: Appearance.px(40)
                    height: width
                    radius: Appearance.px(14)
                    rotation: 24
                    color: SettingsPalette.primaryContainer
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: Appearance.px(39)
                    height: width
                    radius: Appearance.px(14)
                    rotation: -9
                    color: SettingsPalette.primary
                }
                AppText {
                    anchors.centerIn: parent
                    text: "󰣇"
                    color: SettingsPalette.primaryText
                    font.family: Appearance.iconFontFamily
                    font.pixelSize: Appearance.px(24)
                    font.weight: Font.Normal
                }
            }
            Column {
                visible: !root.compact
                AppText {
                    text: "QuickShell"
                    font.weight: Font.Bold
                    font.pixelSize: Appearance.largeFontSize + Appearance.px(2)
                    color: SettingsPalette.layer0Text
                }
                AppText {
                    text: I18n.tr("settings")
                    font.pixelSize: Appearance.smallFontSize
                    color: SettingsPalette.layer1Text
                }
            }
        }

        Repeater {
            model: [
                {page: 0, icon: "󰒓", label: I18n.tr("quickSettings"), group: I18n.tr("settingsSystem")},
                {page: 1, icon: "󰛳", label: I18n.tr("networkDevices")},
                {page: 6, icon: "󰚥", label: I18n.tr("powerManagement")},
                {page: 3, icon: "󰍹", label: I18n.tr("displays")},
                {page: 2, icon: "󰏘", label: I18n.tr("style"), group: I18n.tr("settingsPersonalization")},
                {page: 5, icon: "󰨇", label: I18n.tr("dock")},
                {page: 4, icon: "󰘳", label: "Orbit"}
            ]

            delegate: ColumnLayout {
                id: entry
                required property var modelData
                required property int index
                readonly property bool selected: root.currentPage === modelData.page
                Layout.fillWidth: true
                spacing: Appearance.px(6)

                AppText {
                    visible: !root.compact && !!entry.modelData.group
                    Layout.leftMargin: Appearance.px(15)
                    Layout.topMargin: entry.index ? Appearance.spacingLarge : 0
                    text: entry.modelData.group ?? ""
                    color: SettingsPalette.primary
                    font.weight: Font.DemiBold
                    font.pixelSize: Appearance.smallFontSize
                }

                Rectangle {
                    visible: root.compact && entry.index > 0 && !!entry.modelData.group
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Appearance.spacingSmall
                    implicitWidth: Appearance.px(26)
                    implicitHeight: 1
                    color: SettingsPalette.outline
                }

                AbstractButton {
                    id: tab
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    implicitHeight: Appearance.px(46)
                    text: entry.modelData.label
                    hoverEnabled: true
                    padding: 0
                    leftPadding: root.compact ? 0 : Appearance.px(14)
                    rightPadding: root.compact ? 0 : Appearance.px(10)
                    onClicked: root.pageRequested(entry.modelData.page)
                    Accessible.role: Accessible.PageTab
                    Accessible.selected: entry.selected
                    HoverHandler { cursorShape: Qt.PointingHandCursor }

                    background: Rectangle {
                        radius: height / 2
                        color: "transparent"
                        border.width: tab.visualFocus ? 1 : 0
                        border.color: SettingsPalette.primary

                        // A color tween from transparent black passes through
                        // dark gray on light themes. Fade a single tint instead.
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: parent.border.width
                            radius: height / 2
                            color: SettingsPalette.primaryContainer
                            opacity: entry.selected ? 1 : tab.down ? 0.62 : tab.hovered ? 0.32 : 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Appearance.fastDuration
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }

                    contentItem: RowLayout {
                        spacing: Appearance.px(11)
                        AppText {
                            Layout.preferredWidth: Appearance.px(22)
                            Layout.fillWidth: root.compact
                            horizontalAlignment: Text.AlignHCenter
                            text: entry.modelData.icon
                            font.family: Appearance.iconFontFamily
                            font.pixelSize: Appearance.px(18)
                            font.weight: Font.Normal
                            color: entry.selected ? SettingsPalette.primaryContainerText : SettingsPalette.layer1Text
                        }
                        AppText {
                            id: caption
                            visible: !root.compact
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            text: tab.text
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: Appearance.smallFontSize
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.fontSize
                            font.weight: Font.DemiBold
                            color: entry.selected ? SettingsPalette.primaryContainerText : SettingsPalette.layer1Text
                        }
                    }

                    StyledToolTip {
                        visible: (root.compact || caption.truncated) && tab.hovered
                        useBarPalette: SettingsPalette.glassMode
                        text: tab.text
                        x: tab.width + Appearance.spacingSmall
                        y: (tab.height - height) / 2
                    }
                }
            }
        }
    }

    // Echo the hills of the sidebar clock in the space below the navigation.
    Shape {
        visible: !root.compact && y > menu.y + menu.height + Appearance.spacingSmall
        y: root.height - 118 * scale
        scale: root.width / 220
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: Appearance.withAlpha(SettingsPalette.primary, 0.16)
            strokeWidth: -1
            PathAngleArc { centerX: 60; centerY: 38; radiusX: 19; radiusY: 19; sweepAngle: 360 }
        }
        ShapePath {
            strokeWidth: -1
            fillColor: Appearance.withAlpha(SettingsPalette.primary, 0.09)
            PathSvg { path: "M0 50 Q32 39 72 54 C136 84 148 4 220 36 V118 H0Z" }
        }
        ShapePath {
            strokeWidth: -1
            fillColor: Appearance.withAlpha(SettingsPalette.primary, 0.13)
            PathSvg { path: "M0 62 C64 32 95 106 168 72 Q193 59 220 69 V118 H0Z" }
        }
        ShapePath {
            strokeWidth: -1
            fillColor: Appearance.withAlpha(SettingsPalette.primary, 0.18)
            PathSvg { path: "M0 97 C67 111 89 55 151 89 Q191 105 220 87 V118 H0Z" }
        }
    }
}
