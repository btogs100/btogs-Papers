// Your own video, looped and silent. Needs the QtMultimedia module.
import QtQuick
import QtMultimedia

Item {
    id: sc
    property var settings: ({})
    property var entry: null
    property bool paused: false
    property int maxFps: 24
    property int quality: 1
    property bool online: true

    function opt(k, d) { return settings && settings[k] !== undefined ? settings[k] : d; }

    MediaPlayer {
        id: player
        source: sc.entry && sc.entry.path ? sc.entry.path : ""
        loops: MediaPlayer.Infinite
        videoOutput: out
        playbackRate: sc.opt("speed", 1.0)
        onSourceChanged: if (!sc.paused) play()
    }
    VideoOutput {
        id: out
        anchors.fill: parent
        fillMode: [VideoOutput.PreserveAspectCrop, VideoOutput.PreserveAspectFit, VideoOutput.Stretch][sc.opt("fit", 0)]
    }
    Rectangle { anchors.fill: parent; color: "black"; opacity: sc.opt("dim", 0) }

    onPausedChanged: paused ? player.pause() : player.play()
    Component.onCompleted: if (!paused) player.play()
}
