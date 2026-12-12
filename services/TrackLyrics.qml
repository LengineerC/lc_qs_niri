pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import Quickshell.Services.Mpris

Item {
    id: root

    required property MprisPlayer player
    required property string title
    property bool tracking: true

    readonly property var track: [
        title,
        (player?.trackArtist ?? "").trim(),
        (player?.trackAlbum ?? "").trim(),
        player?.lengthSupported ? Math.max(0, Math.round(player.length)) : 0
    ]
    readonly property bool isSPlayer: player?.dbusName?.startsWith(
        "org.mpris.MediaPlayer2.splayer_next") ?? false
    readonly property string trackKey: JSON.stringify([isSPlayer, ...track])
    readonly property bool canLoad: tracking && track[0] !== ""
        && !!player?.positionSupported
        && player.playbackState !== MprisPlaybackState.Stopped
    readonly property bool hasLyrics: canLoad && loadedTrack === trackKey
        && lines.length > 0
    readonly property string fetcherPath: decodeURIComponent(
        String(Qt.resolvedUrl("../scripts/media_lyrics.py"))
            .replace(/^file:\/\//, ""))
    property string loadedTrack: ""
    property var lines: []

    readonly property string text: hasLyrics ? lineAt(player.position * 1000) : ""

    function lineAt(positionMs) {
        let lower = 0;
        let upper = lines.length;
        while (lower < upper) {
            const middle = Math.floor((lower + upper) / 2);
            if (lines[middle][0] <= positionMs)
                lower = middle + 1;
            else
                upper = middle;
        }
        return lower > 0 ? lines[lower - 1][1] : "";
    }

    function scheduleFetch() {
        if (!request || !debounce)
            return;
        request.active = false;
        debounce.stop();
        if (canLoad && loadedTrack !== trackKey)
            debounce.start();
    }

    onTrackKeyChanged: scheduleFetch()
    onCanLoadChanged: scheduleFetch()
    Component.onCompleted: scheduleFetch()

    Timer {
        id: debounce
        interval: 250
        onTriggered: request.active = root.canLoad
    }

    // Each request owns its collector, so output from a canceled track cannot
    // populate the next track's row.
    Loader {
        id: request
        active: false

        sourceComponent: Process {
            id: fetch
            property string requestedTrack: ""

            Component.onDestruction: running = false

            stdout: StdioCollector {
                waitForEnd: true
                onStreamFinished: {
                    if (!root.canLoad || fetch.requestedTrack !== root.trackKey)
                        return;
                    let result;
                    try {
                        result = JSON.parse(text);
                    } catch (error) {
                        result = [];
                    }
                    root.lines = Array.isArray(result) ? result : [];
                    root.loadedTrack = fetch.requestedTrack;
                }
            }
        }

        onLoaded: {
            item.requestedTrack = root.trackKey;
            const command = ["python3", root.fetcherPath, ...root.track.map(String)];
            if (root.isSPlayer)
                command.push("--splayer");
            item.exec(command);
        }
    }

    Timer {
        interval: 15000
        running: request.item?.running ?? false
        onTriggered: request.active = false
    }
}
