// Weather effects on top of any wallpaper: synced to the real weather in your area,
// or a fixed weather. Costs nothing when the weather is clear (the layer is hidden).
import QtQuick
import "astro.js" as Astro

Item {
    id: fx
    property var service: null
    property var settings: ({})
    property bool paused: false
    property int maxFps: 24
    property bool preview: false
    property int quality: 0
    property real frameScale: 1.0      // 0.75 on Low quality (set by the host)        // force effects even without network (thumbnails/tests)

    function opt(k, d) { return settings && settings[k] !== undefined ? settings[k] : d; }
    readonly property int mode: opt("mode", 0)            // 0 = sync, else Astro.PRESETS index
    readonly property real k: opt("intensity", 1.0)
    readonly property var look: {
        if (mode > 0 && Astro.PRESETS[mode]) {
            var p = Astro.PRESETS[mode];
            return Astro.look(p.code, p.cloud, 14, p.code >= 71 && p.code <= 86 ? -3 : 12);
        }
        return service && service.look ? service.look : null;
    }

    property real rainAmt: look ? Math.min(1.0, look.rain * k) : 0
    property real snowAmt: look ? Math.min(1.0, look.snow * k) : 0
    property real fogAmt: look ? Math.min(0.9, look.fog * 0.85 * k) : 0
    property real dimAmt: look && opt("dim", true) ? Math.min(0.45, (look.rain + look.snow * 0.4) * look.dark * 0.45 * k) : 0
    readonly property bool storm: look ? look.storm : false
    readonly property real windAmt: look ? look.wind : 0.2
    Behavior on rainAmt { NumberAnimation { duration: 5000 } }
    Behavior on snowAmt { NumberAnimation { duration: 5000 } }
    Behavior on fogAmt { NumberAnimation { duration: 5000 } }
    Behavior on dimAmt { NumberAnimation { duration: 5000 } }

    readonly property bool moving: rainAmt > 0.01 || snowAmt > 0.01 || storm
    readonly property bool anything: moving || fogAmt > 0.01 || dimAmt > 0.01 || glass.busy
    readonly property int fps: moving ? Math.min(maxFps, 24) : glass.busy ? Math.min(maxFps, 12) : (fogAmt > 0.01 ? 8 : 1)

    property alias glass: glass
    // water running down the glass (simulated)
    GlassWater {
        id: glass
        objectName: "glass"
        rain: fx.opt("glass", true) ? Math.min(1, fx.rainAmt * 1.3) : 0
        quality: fx.quality
        viewW: fx.width; viewH: fx.height
    }

    property real time: 0
    property real flash: 0
    property double last: 0

    // driven by WallpaperHost's shared frame clock
    readonly property int wantFps: visible && anything ? fps : 0
    function advance(dt) { time = (time + dt) % 3600; glass.advance(dt); view.scheduleUpdate(); }
    onAnythingChanged: if (anything) view.scheduleUpdate()
    Timer {
        interval: 5000; repeat: true
        running: fx.visible && fx.storm && !fx.paused
        onTriggered: { interval = 3500 + Math.random() * 9000; flashAnim.restart(); }
    }
    SequentialAnimation {
        id: flashAnim
        NumberAnimation { target: fx; property: "flash"; to: 1.0; duration: 60 }
        NumberAnimation { target: fx; property: "flash"; to: 0.15; duration: 110 }
        NumberAnimation { target: fx; property: "flash"; to: 0.8; duration: 50 }
        NumberAnimation { target: fx; property: "flash"; to: 0.0; duration: 650; easing.type: Easing.OutQuad }
    }

    // fog tint follows the time of day
    readonly property real dayness: {
        var h = new Date().getHours() + new Date().getMinutes() / 60;
        return Math.max(0, Math.min(1, (Math.min(h - 6, 19 - h) + 1) / 2));
    }

    // rendered into a cache once per tick (see WeatherScene.redraw for why)
    ShaderEffectSource {
        id: view
        anchors.fill: parent
        visible: fx.anything
        sourceItem: fxShader
        hideSource: true
        live: false
        textureSize: Qt.size(Math.max(1, fxShader.width), Math.max(1, fxShader.height))
        smooth: true
    }
    ShaderEffect {
        id: fxShader
        width: Math.max(1, Math.round(fx.width * fx.frameScale)); height: Math.max(1, Math.round(fx.height * fx.frameScale))
        property real time: fx.time
        property real aspect: fx.width / Math.max(1, fx.height)
        property point res: Qt.point(width, height)
        property real rain: fx.rainAmt
        property real snow: fx.snowAmt
        property real fog: fx.fogAmt
        property real flash: fx.flash
        property real drops: glass.busy ? 1 : 0
        property variant water: glass.field
        property point wsize: Qt.point(glass.simW, glass.simH)
        property real wk: glass.simW / Math.max(1, width)
        property real dim: fx.dimAmt
        property real wind: fx.windAmt
        property vector3d fogColor: Qt.vector3d(0.12 + 0.62 * fx.dayness, 0.13 + 0.63 * fx.dayness, 0.17 + 0.62 * fx.dayness)
        fragmentShader: Qt.resolvedUrl("../../shaders/weatherfx.frag.qsb")
    }
}
