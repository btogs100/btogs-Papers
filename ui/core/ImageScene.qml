// Your own picture or animated GIF/WebP.
import QtQuick
import "catalog.js" as Catalog

Item {
    id: sc
    property var settings: ({})
    property var entry: null
    property bool paused: false
    property int maxFps: 24
    property int quality: 1
    property bool online: true

    function opt(k, d) { return settings && settings[k] !== undefined ? settings[k] : d; }
    readonly property string path: entry && entry.path ? entry.path : ""
    readonly property int fillMode: [Image.PreserveAspectCrop, Image.PreserveAspectFit, Image.Stretch][opt("fit", 0)]
    readonly property bool zoom: opt("slowZoom", false) && !Catalog.isAnimated(path)
    property real zoomT: 0

    clip: true

    Loader {
        id: img
        width: parent.width; height: parent.height
        sourceComponent: Catalog.isAnimated(sc.path) ? animated : still
        // slow "Ken Burns" drift, driven at a low rate
        scale: sc.zoom ? 1.06 + 0.05 * Math.sin(sc.zoomT * 0.021) : 1.0
        x: sc.zoom ? sc.width * 0.025 * Math.sin(sc.zoomT * 0.013) : 0
        y: sc.zoom ? sc.height * 0.02 * Math.cos(sc.zoomT * 0.017) : 0
    }
    Component {
        id: still
        Image {
            source: sc.path
            fillMode: sc.fillMode
            sourceSize: Qt.size(sc.width * 1.15, sc.height * 1.15)   // decode at screen size, saves memory
            asynchronous: true
            smooth: true
            cache: false
        }
    }
    Component {
        id: animated
        AnimatedImage {
            source: sc.path
            fillMode: sc.fillMode
            playing: !sc.paused
            asynchronous: true
            smooth: true
            cache: false
        }
    }
    // driven by WallpaperHost's shared frame clock
    readonly property int wantFps: zoom ? 12 : 0
    function advance(dt) { zoomT += dt; }
    Rectangle { anchors.fill: parent; color: "black"; opacity: sc.opt("dim", 0) }
}
