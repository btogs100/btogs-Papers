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
    // ---- Interactive Mode: the pointer stirs Fluid, gathers the Aurora, wipes Rainy Window
    property bool interactMode: false
    readonly property bool interactive: interactMode
    readonly property bool sceneTool: false
    property point pointer: Qt.point(-1, -1)
    property bool pointerInside: false
    property bool pointerDown: false
    property real stir: 0
    property real swirl: 0
    property real stirX: 0.5
    property real stirY: 0.5
    function tap(x, y) {                     // Aurora: a shooting star
        if (!interactMode || !entry || entry.id !== "aurora" || meteor.life > 0) return;
        meteor.sx = x; meteor.sy = Math.min(y, height * 0.55); meteor.dir = Math.random() < 0.5 ? 1 : -1; meteor.life = 1;
    }
    property real time: 37.0
    property double last: 0

    // driven by WallpaperHost's shared frame clock
    readonly property int wantFps: visible && entry !== null ? fps : 0
    function advance(dt) {
        var d = Math.min(0.25, dt) * opt("speed", 1.0);
        time = (time + d) % 3600;
        if (glass) glass.advance(d);
        if (interactMode) {
            var k = Math.min(1, dt * 5);
            stir += ((pointerInside ? (pointerDown ? 1 : 0.35) : 0) - stir) * k;
            swirl += ((pointerDown ? 3.6 : 0.9) - swirl) * Math.min(1, dt * 1.6);
            if (pointerInside) { stirX += (pointer.x / width - stirX) * k; stirY += (1 - pointer.y / height - stirY) * k; }
            if (meteor.life > 0) meteor.life = Math.max(0, meteor.life - dt * 1.3);
        } else stir = 0;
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
            fogged: true
        }
    }
    onSettingsChanged: view.scheduleUpdate()
    onRenderScaleChanged: view.scheduleUpdate()
    Component.onCompleted: view.scheduleUpdate()

    // parts of the picture that never change are drawn once, in full detail
    ShaderEffect {
        id: backFx
        visible: sc.entry !== null && sc.entry.backdrop !== undefined
        width: visible ? Math.max(1, Math.round(sc.width)) : 1
        height: visible ? Math.max(1, Math.round(sc.height)) : 1
        blending: false
        property real aspect: sc.width / Math.max(1, sc.height)
        property point res: Qt.point(width, height)
        property real palette: sc.opt("palette", 0)
        property real amount: sc.opt("amount", 1.0)
        fragmentShader: sc.entry && sc.entry.backdrop ? Qt.resolvedUrl("../../shaders/" + sc.entry.backdrop + ".frag.qsb") : ""
        onPaletteChanged: backTex.scheduleUpdate()
        onAmountChanged: backTex.scheduleUpdate()
        onWidthChanged: backTex.scheduleUpdate()
        onHeightChanged: backTex.scheduleUpdate()
    }
    ShaderEffectSource {
        id: backTex
        sourceItem: backFx
        hideSource: true; live: false; smooth: true
        textureSize: Qt.size(backFx.width, backFx.height)
        width: 1; height: 1; visible: false
        Component.onCompleted: scheduleUpdate()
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
        property variant water: sc.glass ? sc.glass.field : null
        property variant wipeTex: sc.glass ? sc.glass.wipeField : null
        property variant backTex: backTex
        property vector4d ptr: Qt.vector4d(sc.stirX, sc.stirY, sc.stir, sc.swirl)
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
    Item {
        id: meteor
        property real life: 0
        property real sx: 0
        property real sy: 0
        property int dir: 1
        readonly property real go: (1 - life) * sc.height * 0.62
        visible: life > 0
        x: sx + dir * go * 0.88; y: sy + go * 0.47
        rotation: dir > 0 ? 28 : 152
        opacity: Math.min(1, life * 2.2) * Math.min(1, (1 - life) * 9)
        Rectangle {
            width: sc.height * 0.24 * Math.min(1, (1 - meteor.life) * 3); height: Math.max(1.5, sc.height * 0.0026); radius: height / 2
            x: -width; y: -height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#00bfe8ff" }
                GradientStop { position: 0.8; color: "#a0d6f2ff" }
                GradientStop { position: 1; color: "#ffffff" }
            }
        }
        Image { source: "tool-glow.png"; width: sc.height * 0.03; height: width; x: -width / 2; y: -height / 2 }
    }
}
