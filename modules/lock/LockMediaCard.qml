pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs.common
import qs.modules.bar
import qs.services

LockCard {
    id: root

    headerIcon: "󰝚"
    headerTitle: I18n.tr("media")
    headerAccessories: [
        LockStatusPill {
            visible: root.hasMedia
            playing: root.playing
            icon: root.stopped ? "󰓛" : "󰏤"
            label: I18n.tr(playing ? "playbackPlaying"
                : root.stopped ? "playbackStopped" : "playbackPaused")
        }
    ]

    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop {
            position: 0
            color: Appearance.mix(root.color, Appearance.barPrimaryContainer, root.playing ? 0.48 : 0.2)
        }
        GradientStop { position: 0.85; color: root.color }
    }

    readonly property bool spacious: height >= Appearance.px(246)
    readonly property bool playing: hasMedia && MediaService.isPlaying
    readonly property bool stopped: player?.playbackState === MprisPlaybackState.Stopped
    readonly property bool hasTimeline: hasMedia && (player?.lengthSupported ?? false)
        && (player?.length ?? 0) > 0
    readonly property int coverSize: Math.max(Appearance.px(30), Math.floor(Math.min(
        width * 0.22, track.height - Appearance.px(compact ? 1 : 6), Appearance.px(116))))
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
            id: track
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.hasMedia
            spacing: Appearance.px(root.compact ? 10 : root.spacious ? 18 : 13)

            Item {
                Layout.preferredWidth: root.coverSize + Math.round(root.coverSize * 0.27)
                Layout.preferredHeight: 1
                Layout.fillHeight: true

                Rectangle {
                    id: record
                    property real extension: root.playing ? 1 : 0.52
                    width: Math.round(root.coverSize * 0.93)
                    height: width
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    x: (parent.width - width) * extension
                    color: Appearance.mix(Qt.rgba(0.08, 0.08, 0.1, 1), Appearance.barPrimary, 0.14)

                    Behavior on extension {
                        NumberAnimation { duration: Appearance.spatialDuration; easing.type: Easing.OutCubic }
                    }

                    Repeater {
                        model: 4
                        delegate: Rectangle {
                            required property int index
                            anchors.centerIn: parent
                            width: record.width * (0.88 - index * 0.12)
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.color: Qt.rgba(1, 1, 1, 0.18)
                        }
                    }
                }

                ClippingRectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.coverSize
                    height: width
                    radius: width * 0.19
                    color: ShellSettings.barFrostedGlass ? "#404040" : Appearance.barPrimaryContainer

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
                        sourceSize: Qt.size(Appearance.px(160), Appearance.px(160))
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Appearance.px(root.spacious ? 4 : 2)

                AppText {
                    Layout.fillWidth: true
                    text: MediaService.cleanTitle(root.player?.trackTitle)
                        || I18n.tr("unknownTitle")
                    color: Appearance.barLayer0Text
                    elide: Text.ElideRight
                    maximumLineCount: root.height >= Appearance.px(212) ? 2 : 1
                    wrapMode: Text.Wrap
                    font.pixelSize: Appearance.px(root.compact ? 14 : root.spacious ? 21 : 17)
                    font.weight: Font.Bold
                }

                AppText {
                    Layout.fillWidth: true
                    text: root.player?.trackArtist || root.player?.identity || I18n.tr("unknownArtist")
                    color: Appearance.barPrimary
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.px(root.compact ? 12 : root.spacious ? 17 : 15)
                    font.weight: Font.DemiBold
                }

                AppText {
                    Layout.fillWidth: true
                    visible: root.spacious && text.length > 0
                    text: root.player?.trackAlbum || ""
                    color: Appearance.barLayer1Text
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.px(14)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.hasTimeline
            spacing: Appearance.px(7)

            AppText {
                text: MediaService.formatTime(
                    lockSeekBar.displayValue
                        * Math.max(0, root.player?.length ?? 0))
                color: Appearance.barLayer1Text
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
                playing: root.playing
                seekable: root.hasTimeline && (root.player?.canSeek ?? false)
                onSeekRequested: ratio => {
                    if (root.player)
                        root.player.position = Math.max(0.1,
                            ratio * root.player.length);
                }
            }

            AppText {
                text: MediaService.formatTime(
                    root.player?.length ?? 0)
                color: Appearance.barLayer1Text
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
                icon: root.playing ? "󰏤" : "󰐊"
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

        implicitWidth: primary ? Math.round(implicitHeight * 1.86) : implicitHeight
        implicitHeight: Appearance.px(root.compact ? 26 : root.spacious ? 46 : 36)
        radius: primary && root.playing ? height * 0.34 : height / 2
        Behavior on radius {
            NumberAnimation { duration: Appearance.fastDuration }
        }
        color: primary
            ? Appearance.barPrimary
            : Appearance.withAlpha(Appearance.barPrimary, buttonArea.containsMouse ? 0.2 : 0.09)
        opacity: enabled ? 1 : 0.45
        scale: buttonArea.pressed ? 0.94 : 1

        AppText {
            anchors.centerIn: parent
            text: mediaButton.icon
            color: mediaButton.primary
                ? Appearance.barOnPrimary
                : Appearance.barPrimary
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
