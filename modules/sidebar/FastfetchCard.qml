pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Widgets
import qs.common
import qs.services

ClippingRectangle {
    id: root

    property bool useBarPalette: false

    BarPalette {
        id: cardPalette
        enabled: root.useBarPalette
    }

    MouseArea {
        anchors.fill: parent
        onClicked: forceActiveFocus()
    }

    readonly property string unknownValue: "—"
    readonly property var informationRows: [
        {
            icon: "󰍹",
            label: "OS",
            value: FastfetchService.osName || unknownValue
        },
        {
            icon: "󰕮",
            label: "WM",
            value: FastfetchService.windowManager || unknownValue
        },
        {
            icon: "󰀄",
            label: "USER",
            value: FastfetchService.userName
                || UserService.loginName || unknownValue
        },
        {
            icon: "󰔟",
            label: "UP",
            value: UserService.formatUptime()
        },
        {
            icon: "󰒋",
            label: "KERN",
            value: FastfetchService.kernel || unknownValue
        },
        {
            icon: "󰆍",
            label: "SH",
            value: FastfetchService.shellName || unknownValue
        }
    ]
    readonly property bool glass: useBarPalette && ShellSettings.barFrostedGlass
    readonly property var paletteColors: glass
        ? [
            "#f0ffffff", "#c9ffffff", "#a3ffffff",
            "#7dffffff", "#57ffffff", "#31ffffff"
        ] : [
            cardPalette.primary,
            Theme.palette.m3secondary,
            Theme.palette.m3tertiary,
            Theme.palette.m3success,
            Theme.palette.m3surfaceVariant,
            Theme.palette.m3primaryContainer
        ]

    Layout.fillWidth: true
    implicitHeight: content.implicitHeight + Appearance.px(28)
    radius: Appearance.featureRadius
    color: cardPalette.layer3
    border.width: 1
    border.color: Appearance.withAlpha(cardPalette.outline, 0.58)
    clip: true

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Appearance.withAlpha(cardPalette.primary, 0.055) }
            GradientStop { position: 0.58; color: Appearance.withAlpha(cardPalette.primary, 0) }
            GradientStop { position: 1; color: Appearance.withAlpha(cardPalette.tertiary, 0.03) }
        }
    }

    AppText {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: -Math.round(width * 0.21)
        anchors.bottomMargin: -Math.round(height * 0.24)
        text: systemLogo.text
        color: systemLogo.color
        renderType: systemLogo.renderType
        font.family: systemLogo.font.family
        font.weight: Font.Normal
        font.pixelSize: Math.round(root.height * 1.08)
        opacity: root.glass ? 0.075 : 0.09
    }

    ColumnLayout {
        id: content

        anchors {
            fill: parent
            margins: Appearance.px(10)
        }
        spacing: -Appearance.px(1)

        // RowLayout {
        //     Layout.fillWidth: true
        //     spacing: Appearance.px(10)

        //     Rectangle {
        //         Layout.preferredWidth: Appearance.px(34)
        //         Layout.preferredHeight: Appearance.px(34)
        //         radius: Appearance.px(11)
        //         color: cardPalette.primaryContainer

        //         Text {
        //             anchors.centerIn: parent
        //             text: ">"
        //             color: cardPalette.primaryContainerText
        //             font {
        //                 family: Appearance.monospaceFontFamily
        //                 pixelSize: Appearance.px(16)
        //                 weight: Font.Bold
        //             }
        //         }
        //     }

        //     Text {
        //         Layout.fillWidth: true
        //         text: "fastfetch"
        //         color: cardPalette.layer0Text
        //         font {
        //             family: Appearance.monospaceFontFamily
        //             pixelSize: Appearance.px(15)
        //             weight: Font.DemiBold
        //         }
        //     }

        //     Rectangle {
        //         Layout.preferredWidth: Appearance.px(7)
        //         Layout.preferredHeight: Appearance.px(7)
        //         radius: Appearance.fullRadius
        //         color: FastfetchService.errorMessage
        //             ? cardPalette.error
        //             : FastfetchService.loading
        //                 ? cardPalette.tertiary : cardPalette.primary

        //         SequentialAnimation on opacity {
        //             running: FastfetchService.loading
        //             loops: Animation.Infinite
        //             NumberAnimation {
        //                 to: 0.3
        //                 duration: 550
        //             }
        //             NumberAnimation {
        //                 to: 1
        //                 duration: 550
        //             }
        //         }
        //     }
        // }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Appearance.px(170)
            spacing: Appearance.px(16)

            Item {
                id: emblem
                Layout.preferredWidth: Math.min(Appearance.px(112), Math.round(root.width * 0.31))
                Layout.preferredHeight: width
                Layout.alignment: Qt.AlignVCenter

                Shape {
                    width: 112
                    height: width
                    transformOrigin: Item.TopLeft
                    scale: emblem.width / width
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            x1: 18; y1: 6; x2: 92; y2: 106
                            GradientStop {
                                position: 0
                                color: Appearance.mix(cardPalette.primaryContainer,
                                    cardPalette.primary, 0.10)
                            }
                            GradientStop {
                                position: 1
                                color: Appearance.mix(cardPalette.secondaryContainer,
                                    cardPalette.tertiary, 0.24)
                            }
                        }
                        PathSvg {
                            path: `M56 2 C66 2 69 9 76 10 C83 11 89 11 95 17
                                   C101 23 101 29 102 36 C103 43 110 46 110 56
                                   C110 66 103 69 102 76 C101 83 101 89 95 95
                                   C89 101 83 101 76 102 C69 103 66 110 56 110
                                   C46 110 43 103 36 102 C29 101 23 101 17 95
                                   C11 89 11 83 10 76 C9 69 2 66 2 56
                                   C2 46 9 43 10 36 C11 29 11 23 17 17
                                   C23 11 29 11 36 10 C43 9 46 2 56 2Z`
                        }
                    }

                    ShapePath {
                        strokeWidth: -1
                        fillColor: cardPalette.tertiary
                        PathSvg {
                            path: `M94 2 Q95 12 103 13 Q95 14 94 24 Q93 14 85 13 Q93 12 94 2Z
                                   M13 87 Q14 94 19 95 Q14 96 13 103 Q12 96 7 95 Q12 94 13 87Z`
                        }
                    }
                }

                AppText {
                    id: systemLogo
                    anchors.centerIn: parent
                    text: FastfetchService.systemIcon
                    color: cardPalette.primary
                    renderType: Text.CurveRendering
                    font.family: Appearance.iconFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: Math.round(emblem.width * 0.64)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Appearance.spacingTiny

                AppText {
                    Layout.fillWidth: true
                    text: FastfetchService.title
                    color: cardPalette.primary
                    elide: Text.ElideRight
                    font {
                        family: Appearance.monospaceFontFamily
                        pixelSize: Appearance.px(15)
                        weight: Font.DemiBold
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Appearance.withAlpha(
                        cardPalette.outline, 0.75)
                }

                Repeater {
                    model: root.informationRows

                    delegate: RowLayout {
                        id: informationRow

                        required property var modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: Appearance.px(21)
                        spacing: Appearance.px(5)

                        AppText {
                            Layout.preferredWidth: Appearance.px(18)
                            horizontalAlignment: Text.AlignHCenter
                            text: informationRow.modelData.icon
                            color: cardPalette.primary
                            font {
                                family: Appearance.iconFontFamily
                                weight: Font.Normal
                                pixelSize: Appearance.px(15)
                            }
                        }

                        AppText {
                            Layout.preferredWidth: Appearance.px(42)
                            text: informationRow.modelData.label + ":"
                            color: cardPalette.layer1Text
                            font {
                                family: Appearance.monospaceFontFamily
                                pixelSize: Appearance.px(13)
                                weight: Font.DemiBold
                            }
                        }

                        AppText {
                            Layout.fillWidth: true
                            text: informationRow.modelData.value
                            color: cardPalette.layer0Text
                            elide: Text.ElideRight
                            font {
                                family: Appearance.monospaceFontFamily
                                pixelSize: Appearance.px(12)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: Appearance.px(2)
                    spacing: Appearance.px(5)

                    Repeater {
                        model: root.paletteColors

                        delegate: Rectangle {
                            required property color modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: Appearance.px(13)
                            radius: Appearance.px(5)
                            color: modelData
                            border.width: 1
                            border.color: Appearance.withAlpha(
                                cardPalette.layer0Text, 0.08)
                        }
                    }
                }
            }
        }

        AppText {
            Layout.fillWidth: true
            visible: FastfetchService.errorMessage.length > 0
            text: FastfetchService.errorMessage
            color: cardPalette.error
            elide: Text.ElideRight
            font {
                family: Appearance.fontFamily
                pixelSize: Appearance.smallFontSize
            }
        }
    }
}
