pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services
import "." as MediaWidgets

MouseArea {
    id: root

    property int verticalTextLimit: 6
    property bool vertical: false
    property bool compact: false
    property bool showTrackText: true
    readonly property int minimumHorizontalWidth: Appearance.px(23) + 2 * Appearance.px(9)
    readonly property string mediaTitle:
        MediaService.cleanTitle(MediaService.activePlayer?.trackTitle) || I18n.tr("noMedia")
    readonly property string mediaArtist: MediaService.activePlayer?.trackArtist || ""
    readonly property string fallbackText: mediaArtist
        ? mediaTitle + "  •  " + mediaArtist : mediaTitle
    readonly property string lyric: MediaService.activeLyric
    readonly property string indicatorIcon: MediaService.isPlaying ? "󰏤" : "󰝚"
    readonly property real indicatorOffsetX: MediaService.isPlaying ? 0 : -0.5
    signal activated

    implicitWidth: vertical ? Appearance.barHeight : Math.min(
        Math.ceil(mediaRow.implicitWidth) + 2 * Appearance.px(9),
        Appearance.px(compact ? 270 : 328))
    implicitHeight: vertical ? Appearance.px(44) + verticalTextLimit * Appearance.px(16) : Appearance.barHeight
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        | Qt.RightButton | Qt.BackButton | Qt.ForwardButton

    onPressed: event => {
        if (event.button === Qt.LeftButton) {
            activated();
        } else if (event.button === Qt.MiddleButton) {
            MediaService.togglePlaying(MediaService.activePlayer);
        } else if (event.button === Qt.BackButton) {
            MediaService.previous(MediaService.activePlayer);
        } else if (event.button === Qt.RightButton
                || event.button === Qt.ForwardButton) {
            MediaService.next(MediaService.activePlayer);
        }
    }

    BarControlSurface {
        control: root
        vertical: root.vertical
        filled: false
    }

    RowLayout {
        id: mediaRow
        visible: !root.vertical

        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: Appearance.px(9)
            rightMargin: Appearance.px(9)
        }
        spacing: Appearance.px(7)

        ProgressDisc {
            implicitSize: Appearance.px(23)
            icon: root.indicatorIcon
            iconOffsetX: root.indicatorOffsetX
            value: MediaService.progress
            animated: false
        }

        MediaWidgets.MediaMarquee {
            visible: root.showTrackText
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: Appearance.px(root.compact ? 200 : 325)
            // Reserve a stable width while the song has lyrics.
            Layout.preferredWidth: MediaService.activeHasLyrics ? Layout.maximumWidth : implicitWidth
            text: (root.lyric || root.fallbackText).replace(/[\r\n]+/g, " ")
            color: MediaService.available
                ? Appearance.barLayer0Text : Appearance.barSubtext
        }
    }
    Column {
        visible: root.vertical
        anchors.centerIn: parent
        spacing: Appearance.px(3)
        ProgressDisc {
            anchors.horizontalCenter: parent.horizontalCenter
            implicitSize: Appearance.px(23)
            icon: root.indicatorIcon
            iconOffsetX: root.indicatorOffsetX
            value: MediaService.progress
            animated: false
        }
        Row {
            visible: root.verticalTextLimit > 0
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Appearance.px(2)
            Repeater {
                model: root.lyric ? [root.lyric] : [root.mediaTitle, root.mediaArtist]
                delegate: MediaWidgets.MediaMarquee {
                    required property string modelData
                    visible: modelData !== ""
                    width: implicitWidth
                    height: Math.min(implicitHeight, root.verticalTextLimit * Appearance.px(16))
                    vertical: true
                    text: modelData.replace(/[\r\n]+/g, " ")
                    color: Appearance.barLayer0Text
                }
            }
        }
    }
}
