pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.common
import qs.modules.bar
import qs.services

LockCard {
    id: root

    headerIcon: "󰝚"
    headerTitle: I18n.tr("media")

    readonly property bool spacious: height >= Appearance.px(246)
    readonly property int coverSize: Appearance.px(compact ? 32 : spacious ? 82 : 51)
    readonly property var player: MediaService.activePlayer
    readonly property bool hasMedia: MediaService.available
    readonly property string artSource:
        MediaService.artSource(player)

    ColumnLayout {
        anchors.fill: parent
        spacing: Appearance.px(root.compact ? 4 : 6)

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.hasMedia

            ColumnLayout {
                anchors.centerIn: parent
                spacing: Appearance.px(root.compact ? 6 : 12)

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Appearance.px(10)

                    Loader { sourceComponent: soundBars }
                    Rectangle {
                        implicitWidth: Appearance.px(root.compact ? 38 : root.spacious ? 78 : 60)
                        implicitHeight: implicitWidth
                        radius: width / 2
                        color: Appearance.withAlpha(Appearance.barPrimary, 0.12)

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.77
                            height: width
                            radius: width / 2
                            color: Appearance.barPrimaryContainer

                            AppText {
                                anchors.centerIn: parent
                                text: "󰝚"
                                color: Appearance.barPrimaryContainerText
                                font.family: Appearance.iconFontFamily
                                font.pixelSize: Math.round(parent.width * 0.53)
                                font.weight: Font.Normal
                            }
                        }
                    }
                    Loader { sourceComponent: soundBars; rotation: 180 }
                }

                AppText {
                    Layout.alignment: Qt.AlignHCenter
                    text: I18n.tr("noMediaPlaying")
                    color: Appearance.barLayer1Text
                    font.pixelSize: Appearance.px(root.compact ? 13 : 16)
                    font.weight: Font.Medium
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.hasMedia
            spacing: Appearance.px(root.compact ? 10 : 16)

            ClippingRectangle {
                Layout.preferredWidth: root.coverSize
                Layout.preferredHeight: root.coverSize
                radius: root.coverSize * 0.24
                color: Appearance.barPrimaryContainer

                AppText {
                    anchors.centerIn: parent
                    visible: cover.status !== Image.Ready
                    text: "󰝚"
                    color: Appearance.barPrimaryContainerText
                    font.family: Appearance.iconFontFamily
                    font.pixelSize: Math.round(root.coverSize * 0.46)
                    font.weight: Font.Normal
                }

                Image {
                    id: cover

                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: root.artSource
                    sourceSize: Qt.size(Appearance.px(144), Appearance.px(144))
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.px(2)

                AppText {
                    Layout.fillWidth: true
                    text: MediaService.cleanTitle(root.player?.trackTitle)
                        || I18n.tr("unknownTitle")
                    color: Appearance.barLayer0Text
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.px(root.compact ? 14 : root.spacious ? 21 : 17)
                    font.weight: Font.DemiBold
                }

                AppText {
                    Layout.fillWidth: true
                    text: root.player?.trackArtist || I18n.tr("unknownArtist")
                    color: Appearance.barLayer1Text
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.px(root.compact ? 12 : 15)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.hasMedia
                && (root.player?.lengthSupported ?? false)
                && (root.player?.length ?? 0) > 0
            spacing: Appearance.px(7)

            AppText {
                text: MediaService.formatTime(
                    lockSeekBar.displayValue
                        * Math.max(0, root.player?.length ?? 0))
                color: Appearance.barSubtext
                font {
                    family: Appearance.monospaceFontFamily
                    pixelSize: Appearance.smallFontSize
                }
            }

            WavySeekBar {
                id: lockSeekBar

                useBarPalette: true
                Layout.fillWidth: true
                implicitHeight: Appearance.px(root.compact ? 14 : 18)
                value: MediaService.ratioFor(root.player)
                playing: root.player?.isPlaying ?? false
                seekable: root.hasMedia
                    && (root.player?.canSeek ?? false)
                    && (root.player?.lengthSupported ?? false)
                    && (root.player?.length ?? 0) > 0
                onSeekRequested: ratio => {
                    if (root.player)
                        root.player.position = Math.max(0.1,
                            ratio * root.player.length);
                }
            }

            AppText {
                text: MediaService.formatTime(
                    root.player?.length ?? 0)
                color: Appearance.barSubtext
                font {
                    family: Appearance.monospaceFontFamily
                    pixelSize: Appearance.smallFontSize
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: root.hasMedia
            spacing: Appearance.px(root.compact ? 8 : 14)

            MediaButton {
                icon: "󰒮"
                enabled: root.player?.canGoPrevious ?? false
                onClicked: MediaService.previous(root.player)
            }

            MediaButton {
                primary: true
                icon: MediaService.isPlaying ? "󰏤" : "󰐊"
                enabled: root.player?.canTogglePlaying ?? false
                onClicked: MediaService.togglePlaying(root.player)
            }

            MediaButton {
                icon: "󰒭"
                enabled: root.player?.canGoNext ?? false
                onClicked: MediaService.next(root.player)
            }
        }

    }

    Component {
        id: soundBars
        RowLayout {
            spacing: Appearance.px(3)

            Repeater {
                model: [6, 13, 9, 22, 34, 17, 26, 12]
                delegate: Rectangle {
                    required property int index
                    required property int modelData
                    implicitHeight: Appearance.px(modelData * (root.compact ? 0.6 : 1))
                    implicitWidth: Appearance.px(root.compact ? 3 : 4)
                    radius: width / 2
                    color: Appearance.barPrimary
                    opacity: 0.12 + index * 0.065
                }
            }
        }
    }

    component MediaButton: Rectangle {
        id: mediaButton

        required property string icon
        property bool primary: false
        signal clicked

        implicitWidth: primary ? Math.round(implicitHeight * 1.62) : implicitHeight
        implicitHeight: Appearance.px(root.compact ? 26 : root.spacious ? 46 : 36)
        radius: primary && MediaService.isPlaying ? height * 0.34 : height / 2
        color: primary
            ? Appearance.barPrimary
            : buttonArea.containsMouse ? Appearance.barLayer1Hover : Appearance.barLayer2
        opacity: enabled ? 1 : 0.45
        scale: buttonArea.pressed ? 0.94 : 1

        AppText {
            anchors.centerIn: parent
            text: mediaButton.icon
            color: mediaButton.primary
                ? Appearance.barOnPrimary
                : Appearance.barLayer0Text
            font {
                family: Appearance.iconFontFamily
                weight: Font.Normal
                pixelSize: Appearance.px(root.compact ? 17 : root.spacious ? 24 : 20)
            }
        }

        MouseArea {
            id: buttonArea
            anchors.fill: parent
            enabled: mediaButton.enabled
            hoverEnabled: true
            cursorShape: enabled
                ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: mediaButton.clicked()
        }

        Behavior on scale {
            NumberAnimation {
                duration: Appearance.fastDuration
                easing.type: Easing.OutCubic
            }
        }
    }
}
