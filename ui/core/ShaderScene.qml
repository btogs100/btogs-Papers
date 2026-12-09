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

    Timer {
        interval: Math.round(1000 / sc.fps); repeat: true
        running: !sc.paused && sc.visible && sc.entry !== null
        onRunningChanged: sc.last = Date.now()
        onTriggered: {
            var t = Date.now();
            var dt = Math.min(0.25, (t - sc.last) / 1000);
            sc.last = t;
            sc.time = (sc.time + dt * sc.opt("speed", 1.0)) % 3600;
        }
    }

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
        fragmentShader: sc.entry && sc.entry.shader ? Qt.resolvedUrl("../../shaders/" + sc.entry.shader + ".frag.qsb") : ""
    }
    ShaderEffectSource {
        anchors.fill: parent
        sourceItem: fx
        hideSource: true
        live: true
        smooth: true
        textureSize: Qt.size(fx.width, fx.height)
    }
}
