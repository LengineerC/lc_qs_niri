pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell.Io
import qs.common
import qs.common.widgets
import qs.services

Item {
    id: root

    signal closeRequested

    property bool visualizerActive: false
    property var visualizerPoints: []
    readonly property string cavaConfigPath: String(
        Qt.resolvedUrl("../../scripts/cava/raw_output_config.txt"))
            .replace(/^file:\/\//, "")

    implicitWidth: Appearance.px(570)
    implicitHeight: Math.min(Appearance.px(630),
        Appearance.px(60)
            + Math.max(Appearance.px(150),
                playerColumn.implicitHeight + Appearance.px(10)))

    ColumnLayout {
        anchors {
            fill: parent
            margins: Appearance.panelPadding
        }
        spacing: Appearance.px(9)

        PopupHeader {
            useBarPalette: true
            icon: "󰝚"
            iconSize: Appearance.px(22)
            title: I18n.tr("media")
            showActions: MediaService.players.length > 0
            showDivider: false
            onCloseClicked: root.closeRequested()

            CountBadge { count: MediaService.players.length }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Appearance.featureRadius
            color: MediaService.players.length ? "transparent" : Appearance.barLayer2

            Flickable {
                id: mediaScroll
                property ScrollWheelHandler scrollWheel: ScrollWheelHandler { flickable: mediaScroll; }
                anchors.fill: parent
                visible: MediaService.players.length > 0
                contentWidth: width
                contentHeight: playerColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: playerColumn

                    width: mediaScroll.width - (mediaScroll.contentHeight > mediaScroll.height ? Appearance.px(8) : 0)
                    spacing: Appearance.spacingSmall

                    Repeater {
                        model: MediaService.players

                        delegate: MediaPlayerCard {
                            required property var modelData

                            Layout.fillWidth: true
                            player: modelData
                            inView: root.visualizerActive && y + height > mediaScroll.contentY
                                && y < mediaScroll.contentY + mediaScroll.height
                            visualizerPoints: inView && player.isPlaying ? root.visualizerPoints : []
                        }
                    }
                }

                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    policy: Controls.ScrollBar.AsNeeded
                }
            }

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - Appearance.spacingLarge * 2
                visible: MediaService.players.length === 0
                spacing: Appearance.spacingSmall

                AppText {
                    Layout.alignment: Qt.AlignHCenter
                    text: "󰝛"
                    color: Appearance.barPrimary
                    font {
                        family: Appearance.iconFontFamily
                        weight: Font.Normal
                        pixelSize: Appearance.px(46)
                    }
                }

                AppText {
                    Layout.alignment: Qt.AlignHCenter
                    text: I18n.tr("noMediaPlaying")
                    color: Appearance.barLayer0Text
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.largeFontSize
                        weight: Font.DemiBold
                    }
                }

                AppText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: I18n.tr("mprisPlayerHint")
                    color: Appearance.barSubtext
                    horizontalAlignment: Text.AlignHCenter
                    font {
                        family: Appearance.fontFamily
                        pixelSize: Appearance.smallFontSize
                    }
                }
            }
        }
    }

    Process {
        id: cavaProcess

        running: root.visualizerActive && MediaService.players.some(
            player => player.isPlaying)
        command: ["cava", "-p", root.cavaConfigPath]

        onRunningChanged: {
            if (!running)
                root.visualizerPoints = [];
        }

        stdout: SplitParser {
            onRead: line => {
                root.visualizerPoints = line.split(";")
                    .map(value => value.trim())
                    .filter(value => value.length > 0)
                    .map(value => Number(value))
                    .filter(value => !isNaN(value));
            }
        }
    }
}
