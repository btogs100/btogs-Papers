// Procedural shader wallpaper (Aurora, Fluid, Rainy Window ...).
// Renders into a smaller texture (per quality) and scales it up, at a capped frame rate.
import QtQuick

Item {
    id: sc
    property var settings: ({})
    property var entry: null
    property bool paused: false
    property int maxFps: 24
    property int quality: 1
    property bool online: true
    property real scrim: 1.0
    property real clockOffsetY: -0.08

    function opt(k, d) { return settings && settings[k] !== undefined ? settings[k] : d; }
    readonly property real renderScale: entry && entry.scales ? entry.scales[Math.max(0, Math.min(2, quality))] : 0.75
    readonly property int fps: Math.max(1, Math.min(maxFps, entry && entry.fps ? entry.fps : 15))
    property real time: 37.0
    property double last: 0

    // driven by WallpaperHost's shared frame clock
    readonly property int wantFps: visible && entry !== null ? fps : 0
    function advance(dt) {
        var d = Math.min(0.25, dt) * opt("speed", 1.0);
        time = (time + d) % 3600;
        if (glass) glass.advance(d);
        view.scheduleUpdate();
    }
    // wallpapers with water on the glass (Rainy Window) get the drop simulation
    readonly property bool hasWater: entry !== null && entry.water === true
    property Item glass: waterLoader.item
    Loader {
        id: waterLoader
        active: sc.hasWater
        sourceComponent: GlassWater {
            objectName: "glass"
            rain: Math.min(1, sc.opt("amount", 0.7) * 1.1)
            quality: sc.quality
            viewW: sc.width; viewH: sc.height
        }
    }
    onSettingsChanged: view.scheduleUpdate()
    onRenderScaleChanged: view.scheduleUpdate()
    Component.onCompleted: view.scheduleUpdate()

    ShaderEffect {
        id: fx
        width: Math.max(1, Math.round(sc.width * sc.renderScale))
        height: Math.max(1, Math.round(sc.height * sc.renderScale))
        property real time: sc.time
        property real aspect: sc.width / Math.max(1, sc.height)
        property point res: Qt.point(width, height)
        property real palette: sc.opt("palette", 0)
        property real amount: sc.opt("amount", 1.0)
        property real detail: sc.opt("detail", 0.5)
        property real scrim: sc.scrim
        property real clockY: 0.5 + sc.clockOffsetY
        property variant water: sc.glass ? sc.glass.field : null
        property point wsize: sc.glass ? Qt.point(sc.glass.simW, sc.glass.simH) : Qt.point(1, 1)
        property real wk: sc.glass ? sc.glass.simW / Math.max(1, width) : 1
        fragmentShader: sc.entry && sc.entry.shader ? Qt.resolvedUrl("../../shaders/" + sc.entry.shader + ".frag.qsb") : ""
    }
    ShaderEffectSource {
        id: view
        anchors.fill: parent
        sourceItem: fx
        hideSource: true
        live: false
        smooth: true
        textureSize: Qt.size(fx.width, fx.height)
    }
}
