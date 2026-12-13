pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.common.widgets
import qs.services

LockCard {
    id: root

    headerIcon: "󰆍"
    headerTitle: FastfetchService.title || "fastfetch"

    headerAccessories: [
        LockStatusPill {
            id: uptime
            visible: root.width >= Appearance.px(244) + implicitWidth
            icon: "󰔟"
            label: UserService.formatUptime()
            Accessible.name: I18n.tr("systemUptime") + " " + label
        }
    ]

    BarPalette { id: palette }

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop {
            position: 0
            color: Appearance.mix(root.color, Appearance.barSecondaryContainer, 0.32)
        }
        GradientStop { position: 0.78; color: root.color }
    }

    readonly property bool wide: width >= Appearance.px(335) && !compact
    readonly property real textScale: Math.min(2,
        Math.max(1.3, height / Appearance.px(150)))
    readonly property int logoGap: Math.max(Appearance.px(16),
        Math.min(Appearance.px(26), Math.round(width * 0.05)))
    readonly property int logoExtent: Math.floor(Math.min(Appearance.px(134),
        width * 0.29, height * 0.42,
        Math.max(Appearance.px(40), width - 2 * padding - logoGap
            - fontSize(120) - 2 * details.inset)))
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
            value: uptime.label,
            inHeader: uptime.visible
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
    readonly property var paletteColors:
        ShellSettings.barFrostedGlass ? [
            "#f0ffffff", "#c9ffffff", "#a3ffffff",
            "#7dffffff", "#57ffffff", "#31ffffff"
        ] : [
            Appearance.barPrimary,
            Theme.palette.m3secondary,
            Theme.palette.m3tertiary,
            Theme.palette.m3success,
            Theme.palette.m3surfaceVariant,
            Theme.palette.m3primaryContainer
        ]

    function fontSize(baseSize) {
        return Math.round(Appearance.px(baseSize) * textScale);
    }

    RowLayout {
        anchors.fill: parent
        spacing: root.logoGap

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: Appearance.px(14)

            DistroEmblem {
                Layout.preferredWidth: root.logoExtent
                Layout.preferredHeight: root.logoExtent
                colors: palette
                icon: FastfetchService.systemIcon
            }

            Row {
                Layout.alignment: Qt.AlignHCenter
                visible: root.logoExtent >= Appearance.px(70)
                spacing: Appearance.px(4)

                Repeater {
                    model: root.paletteColors

                    delegate: Rectangle {
                        required property color modelData
                        width: Math.floor((root.logoExtent - 5 * Appearance.px(4)) / 6)
                        height: Math.round(width * 0.62)
                        radius: width / 2
                        color: modelData
                    }
                }
            }
        }

        Rectangle {
            id: details
            readonly property int inset: root.wide ? Appearance.px(root.width >= Appearance.px(400) ? 14 : 9) : 0
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            implicitHeight: rows.implicitHeight + 2 * inset
            radius: Appearance.panelRadius
            color: !root.wide ? "transparent" : ShellSettings.barFrostedGlass
                ? Appearance.barLayer2 : Appearance.withAlpha(Appearance.barLayer0, 0.72)

            ColumnLayout {
                id: rows
                anchors.fill: parent
                anchors.margins: details.inset
                readonly property int rowCount: root.informationRows.length - (uptime.visible ? 1 : 0)
                spacing: Math.max(0, Math.min(Appearance.px(16),
                    Math.floor((root.height - Appearance.px(74) - 2 * details.inset
                        - rowCount * root.fontSize(13)) / (rowCount - 1))))

                Repeater {
                    model: root.informationRows

                    delegate: RowLayout {
                        id: informationRow
                        required property var modelData

                        visible: !modelData.inHeader
                        Layout.fillWidth: true
                        spacing: Appearance.px(root.compact ? 4 : 7)

                        AppText {
                            Layout.preferredWidth: root.fontSize(12)
                            text: informationRow.modelData.icon
                            color: Appearance.barPrimary
                            horizontalAlignment: Text.AlignHCenter
                            font.family: Appearance.iconFontFamily
                            font.pixelSize: root.fontSize(10)
                            font.weight: Font.Normal
                        }

                        AppText {
                            Layout.preferredWidth: root.fontSize(25)
                            text: informationRow.modelData.label
                            color: Appearance.barLayer1Text
                            font.pixelSize: root.fontSize(8)
                            font.weight: Font.DemiBold
                        }

                        AppText {
                            Layout.fillWidth: true
                            text: informationRow.modelData.value
                            color: Appearance.barLayer0Text
                            elide: Text.ElideRight
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: root.fontSize(8)
                            font.family: Appearance.monospaceFontFamily
                            font.pixelSize: root.fontSize(10)
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }
}
