pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

LockCard {
    id: root

    headerIcon: "󰆍"
    headerTitle: FastfetchService.title || "fastfetch"

    readonly property real textScale: Math.min(2,
        Math.max(1.3, height / Appearance.px(150)))
    readonly property int logoGap: Math.max(Appearance.px(16),
        Math.min(Appearance.px(36), Math.round(width * 0.07)))
    readonly property int logoExtent: Math.floor(Math.min(Appearance.px(134),
        width * 0.29, height * 0.42,
        Math.max(Appearance.px(40), width - 2 * padding - logoGap - fontSize(120))))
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
        anchors.leftMargin: Math.max(0, Math.round((root.width - Appearance.px(380)) * 0.16))
        spacing: root.logoGap

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: Appearance.px(14)

            Item {
                Layout.preferredWidth: root.logoExtent
                Layout.preferredHeight: root.logoExtent

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.91
                    height: width
                    radius: width * 0.34
                    rotation: 30
                    color: Appearance.withAlpha(Appearance.barPrimary, 0.22)
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.91
                    height: width
                    radius: width * 0.34
                    rotation: -12
                    color: Appearance.barPrimaryContainer
                }

                AppText {
                    anchors.centerIn: parent
                    text: FastfetchService.systemIcon
                    color: Appearance.barPrimaryContainerText
                    font.family: Appearance.iconFontFamily
                    font.pixelSize: Math.floor(root.logoExtent * 0.60)
                    font.weight: Font.Normal
                }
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
                        height: width
                        radius: width / 2
                        color: modelData
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.max(0, Math.min(Appearance.px(12),
                Math.floor((root.height - Appearance.px(72) - 6 * root.fontSize(13)) / 5)))

            Repeater {
                model: root.informationRows

                delegate: RowLayout {
                    id: informationRow
                    required property var modelData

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
                        Layout.preferredWidth: root.fontSize(root.width >= Appearance.px(380) ? 30 : 25)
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
