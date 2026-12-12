pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs.common
import qs.services

Rectangle {
    id: root

    required property MprisPlayer player

    property var visualizerPoints: []
    property bool inView: visible
    readonly property bool selected: MediaService.activePlayer === player
    readonly property string artwork: MediaService.artSource(player)
    readonly property real progress: seekBar.displayValue
    readonly property int contentInset: Appearance.px(15)

    implicitHeight: Math.max(Appearance.px(196),
        details.implicitHeight + 2 * contentInset)
    radius: Appearance.featureRadius
    color: root.selected ? Appearance.mix(Appearance.barLayer3,
        Appearance.barSecondaryContainer, 0.4) : Appearance.barLayer2

    // Clip the animated background separately so foreground text and controls
    // are rendered directly at the card's final size.
    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"

        Image {
            id: backgroundArt

            anchors.fill: parent
            source: root.artwork
            sourceSize.width: Appearance.px(160)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            opacity: status === Image.Ready
                ? (ShellSettings.barFrostedGlass ? 0.12 : 0.22) : 0
            layer.enabled: opacity > 0
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 0.8
                blurMax: Appearance.px(28)
                saturation: -0.25
            }

            Behavior on opacity {
                NumberAnimation { duration: Appearance.fastDuration }
            }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.54; color: Appearance.withAlpha(
                    ShellSettings.barFrostedGlass ? Appearance.barGlassBaseColor : root.color,
                    ShellSettings.barFrostedGlass ? 0.28 : 0.72) }
            }
        }

        MediaWaveform {
            anchors.fill: parent
            points: root.visualizerPoints
            live: root.inView && root.player.isPlaying
            waveColor: Appearance.barPrimary
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: MediaService.setActivePlayer(root.player)
    }

    RowLayout {
        anchors {
            fill: parent
            margins: root.contentInset
        }
        spacing: Appearance.px(14)

        ClippingRectangle {
            Layout.preferredWidth: Math.min(Appearance.px(166), Math.round(root.width * 0.32))
            Layout.preferredHeight: Layout.preferredWidth
            radius: Appearance.panelRadius
            color: Appearance.barLayer3

            Image {
                id: coverArt

                anchors.fill: parent
                source: root.artwork
                sourceSize.width: Appearance.px(360)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
            }

            AppText {
                anchors.centerIn: parent
                visible: coverArt.status !== Image.Ready
                text: "󰝚"
                color: Appearance.barPrimary
                font {
                    family: Appearance.iconFontFamily
                    weight: Font.Normal
                    pixelSize: Appearance.px(45)
                }
            }
        }

        ColumnLayout {
            id: details

            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Appearance.px(2)

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacingSmall

                AppText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: MediaService.cleanTitle(root.player.trackTitle) || I18n.tr("unknownTitle")
                    textFormat: Text.PlainText
                    color: Appearance.barLayer0Text
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.largeFontSize + Appearance.px(2)
                    font.weight: Font.Bold

                    // Only the first line needs to reserve room for the player badge.
                    onLineLaidOut: line => {
                        if (line.number === 1) {
                            line.width = details.width;
                            line.y = Math.max(line.y, playerBadge.implicitHeight + Appearance.px(1));
                        }
                    }
                }

                Rectangle {
                    id: playerBadge
                    Layout.alignment: Qt.AlignTop | Qt.AlignRight
                    implicitWidth: Math.min(Appearance.px(146),
                        Math.ceil(playerIdentity.implicitWidth) + 2 * Appearance.px(10) + 1)
                    implicitHeight: Math.max(Appearance.px(23), playerIdentity.implicitHeight + Appearance.px(6))
                    radius: height / 2
                    color: root.selected ? Appearance.barPrimary : Appearance.barLayer1

                    AppText {
                        id: playerIdentity
                        anchors.fill: parent
                        anchors.leftMargin: Appearance.px(10)
                        anchors.rightMargin: Appearance.px(10)
                        text: root.player.identity || I18n.tr("media")
                        textFormat: Text.PlainText
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        color: root.selected ? Appearance.barOnPrimary : Appearance.barLayer1Text
                        font.pixelSize: Appearance.smallFontSize
                        font.weight: Font.DemiBold
                    }
                }
            }

            AppText {
                Layout.fillWidth: true
                visible: text.length > 0
                text: (root.player.trackAlbum || "").trim()
                textFormat: Text.PlainText
                color: Appearance.barLayer1Text
                elide: Text.ElideRight
                font.pixelSize: Appearance.smallFontSize
            }

            AppText {
                Layout.fillWidth: true
                text: root.player.trackArtist || I18n.tr("unknownArtist")
                textFormat: Text.PlainText
                color: Appearance.barLayer1Text
                elide: Text.ElideRight
                font.pixelSize: Appearance.fontSize
            }

            Item { Layout.fillHeight: true }

            MediaLyrics {
                id: lyrics

                Layout.fillWidth: true
                Layout.minimumWidth: 0
                player: root.player
                tracking: root.visible
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Appearance.spacingSmall

                AppText {
                    text: MediaService.formatTime(
                        root.progress * Math.max(0, root.player.length))
                    color: Appearance.barLayer1Text
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                    }
                }

                WavySeekBar {
                    useBarPalette: true
                    id: seekBar

                    Layout.fillWidth: true
                    implicitHeight: Appearance.px(18)
                    value: MediaService.ratioFor(root.player)
                    playing: root.inView && root.player.isPlaying
                    seekable: root.player.canSeek
                        && root.player.lengthSupported
                        && root.player.length > 0
                    onSeekRequested: ratio => {
                        root.player.position = Math.max(0.1,
                            ratio * root.player.length);
                    }
                }

                AppText {
                    text: MediaService.formatTime(root.player.length)
                    color: Appearance.barLayer1Text
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Appearance.px(4)
                spacing: Appearance.px(9)

                Item { Layout.fillWidth: true }

                ControlButton {
                    icon: "󰒮"
                    enabled: root.player.canGoPrevious
                    onClicked: MediaService.previous(root.player)
                }

                ControlButton {
                    primary: true
                    icon: root.player.isPlaying ? "󰏤" : "󰐊"
                    enabled: root.player.canTogglePlaying
                    onClicked: {
                        MediaService.setActivePlayer(root.player);
                        MediaService.togglePlaying(root.player);
                    }
                }

                ControlButton {
                    icon: "󰒭"
                    enabled: root.player.canGoNext
                    onClicked: MediaService.next(root.player)
                }

                Item { Layout.fillWidth: true }
            }
        }
    }

    component ControlButton: Rectangle {
        id: button

        required property string icon
        property bool primary: false
        signal clicked

        implicitWidth: Appearance.px(primary ? 66 : 36)
        implicitHeight: Appearance.px(primary ? 40 : 36)
        radius: primary && root.player.isPlaying ? Appearance.cardRadius : height / 2
        color: primary ? Appearance.barPrimary
            : buttonMouse.containsMouse ? Appearance.barLayer1Active : Appearance.barLayer1
        scale: buttonMouse.pressed ? 0.88 : 1
        opacity: enabled ? 1 : 0.35

        AppText {
            anchors.centerIn: parent
            text: button.icon
            color: button.primary
                ? Appearance.barOnPrimary
                : Appearance.barLayer0Text
            font {
                family: Appearance.iconFontFamily
                weight: Font.Normal
                pixelSize: Appearance.px(button.primary ? 21 : 17)
            }
        }

        MouseArea {
            id: buttonMouse

            anchors.fill: parent
            enabled: button.enabled
            hoverEnabled: true
            cursorShape: enabled
                ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: button.clicked()
        }

        Behavior on color {
            ColorAnimation { duration: Appearance.fastDuration }
        }

        Behavior on radius {
            NumberAnimation { duration: Appearance.fastDuration }
        }

        Behavior on scale {
            NumberAnimation {
                duration: Appearance.fastDuration
                easing.type: Easing.OutCubic
            }
        }
    }

    Timer {
        interval: lyrics.hasLyrics ? 100 : 1000
        repeat: true
        running: root.inView && !root.selected && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }
}
