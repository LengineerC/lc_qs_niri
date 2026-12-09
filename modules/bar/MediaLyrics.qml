pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import qs.common
import qs.services
import "../../services" as MediaServices

Item {
    id: root

    required property MprisPlayer player
    required property bool tracking

    readonly property bool usesActiveLyrics: player === MediaService.activePlayer
    readonly property bool hasLyrics: tracking && (usesActiveLyrics
        ? MediaService.activeHasLyrics : otherTrack.hasLyrics)
    readonly property string text: hasLyrics
        ? (usesActiveLyrics ? MediaService.activeLyric : otherTrack.text) : ""

    property string currentLine: ""
    property string previousLine: ""
    property real rollProgress: 1

    implicitHeight: currentLabel.implicitHeight
    clip: true
    visible: text.length > 0

    onTextChanged: {
        roll.stop();
        previousLine = text ? currentLine : "";
        currentLine = text;
        rollProgress = previousLine ? 0 : 1;
        if (previousLine)
            roll.start();
    }

    AppText {
        width: currentLabel.width
        height: currentLabel.height
        text: root.previousLine
        y: -root.height * root.rollProgress
        opacity: 1 - root.rollProgress
        visible: text.length > 0
        horizontalAlignment: currentLabel.horizontalAlignment
        verticalAlignment: currentLabel.verticalAlignment
        textFormat: currentLabel.textFormat
        elide: currentLabel.elide
        color: currentLabel.color
        font: currentLabel.font
    }

    AppText {
        id: currentLabel
        width: root.width
        height: root.height
        text: root.currentLine
        y: root.height * (1 - root.rollProgress)
        opacity: root.rollProgress
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Appearance.barPrimary
        font.pixelSize: Appearance.fontSize
        font.weight: Font.Medium
    }

    NumberAnimation on rollProgress {
        id: roll
        running: false
        from: 0
        to: 1
        duration: Appearance.fastDuration
        easing.type: Easing.OutCubic
        onFinished: root.previousLine = ""
    }

    MediaServices.TrackLyrics {
        id: otherTrack
        player: root.player
        title: MediaService.cleanTitle(player?.trackTitle)
        tracking: root.tracking && !root.usesActiveLyrics
    }
}
