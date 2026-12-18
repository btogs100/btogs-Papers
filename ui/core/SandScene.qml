// Zen Garden (interactive): raked sand around mossy stones.
// Moving the pointer draws a faint finger line that smooths over in ~20 s; dragging
// rakes deep grooves (they settle back over ~15 min); a click rakes circles.
// When nobody touches it, it draws nothing at all: the cheapest wallpaper there is.
import QtQuick

Item {
    id: sc
    // ---- what WallpaperHost sets
    property var settings: ({})
    property var entry: null
    property bool paused: false
    property int maxFps: 24
    property int quality: 1
    property bool online: true
    property real scrim: 1.0
    property real clockOffsetY: -0.08
    readonly property bool interactive: true
    property point pointer: Qt.point(-1, -1)
    property bool pointerInside: false
    property bool pointerDown: false

    function opt(k, d) { return settings && settings[k] !== undefined ? settings[k] : d; }

    property real time: 0
    readonly property real aspect: width / Math.max(1, height)
    readonly property real renderScale: [0.75, 1.0, 1.0][Math.max(0, Math.min(2, quality))]
    readonly property int simW: Math.max(96, Math.round(width / [3, 2.5, 2][Math.max(0, Math.min(2, quality))]))
    readonly property int simH: Math.max(54, Math.round(simW * height / Math.max(1, width)))
    readonly property real spacing: opt("spacing", 1.0) * 0.016

    // busy while the pointer moves or a ring is pending; otherwise a slow "settle" step
    property double lastTouch: 0
    property var lastPointer: null
    property var pendingRing: null
    readonly property bool touching: pointerInside || pointerDown || pendingRing !== null
    property double now: 0
    readonly property int wantFps: !visible || entry === null ? 0 : (touching ? Math.min(maxFps, 30) : 1)
    property real settleAcc: 0

    function tap(x, y) { pendingRing = [x / width, y / height]; }

    function advance(dt) {
        dt = Math.min(0.5, dt);
        time = (time + dt) % 3600;
        var mode = 0, seg = Qt.vector4d(0, 0, 0, 0);
        if (pointerInside && pointer.x >= 0) {
            var x = pointer.x / width, y = pointer.y / height;
            if (lastPointer && (Math.abs(lastPointer[0] - x) + Math.abs(lastPointer[1] - y)) > 0.0005) {
                mode = pointerDown ? 2 : (opt("finger", true) ? 1 : 0);
                seg = Qt.vector4d(lastPointer[0], lastPointer[1], x, y);
            }
            lastPointer = [x, y];
        } else lastPointer = null;
        var ring = Qt.vector4d(0, 0, 0, 0);
        if (pendingRing) { ring = Qt.vector4d(pendingRing[0], pendingRing[1], spacing * 7, 1); pendingRing = null; }
        // fading follows real time, whatever the frame rate
        settleAcc += dt;
        if (mode === 0 && ring.w === 0 && settleAcc < 4) return;     // nothing to do yet
        sim.fadeRake = 1 - Math.exp(-settleAcc / 900);
        sim.fadeFinger = 1 - Math.exp(-settleAcc / 20);
        settleAcc = 0;
        sim.mode = mode; sim.seg = seg; sim.ring = ring;
        state.scheduleUpdate();
        view.scheduleUpdate();
    }

    ShaderEffect {
        id: sim
        width: sc.simW; height: sc.simH
        property variant prev: state
        property real aspect: sc.aspect
        property real mode: 0
        property vector4d seg: Qt.vector4d(0, 0, 0, 0)
        property vector4d ring: Qt.vector4d(0, 0, 0, 0)
        property real fadeRake: 0
        property real fadeFinger: 0
        property real spacing: sc.spacing
        property real reset: 0
        fragmentShader: Qt.resolvedUrl("../../shaders/sandsim.frag.qsb")
    }
    ShaderEffectSource {
        id: state
        sourceItem: sim
        hideSource: true
        recursive: true
        live: false
        smooth: true
        format: ShaderEffectSource.RGBA16F
        textureSize: Qt.size(sc.simW, sc.simH)
        width: 1; height: 1; visible: false
    }
    ShaderEffect {
        id: render
        width: Math.max(1, Math.round(sc.width * sc.renderScale))
        height: Math.max(1, Math.round(sc.height * sc.renderScale))
        property variant marks: state
        property real aspect: sc.aspect
        property point res: Qt.point(width, height)
        property point texel: Qt.point(1 / sc.simW, 1 / sc.simH)
        property real spacing: sc.spacing
        property real palette: sc.opt("palette", 0)
        property real scrim: sc.scrim
        property real clockY: 0.5 + sc.clockOffsetY
        property real time: sc.time
        fragmentShader: Qt.resolvedUrl("../../shaders/sand.frag.qsb")
    }
    ShaderEffectSource {
        id: view
        anchors.fill: parent
        sourceItem: render
        hideSource: true
        live: false
        smooth: true
        textureSize: Qt.size(render.width, render.height)
    }
    onWidthChanged: { state.scheduleUpdate(); view.scheduleUpdate(); }
    onSettingsChanged: view.scheduleUpdate()
    Component.onCompleted: { state.scheduleUpdate(); view.scheduleUpdate(); }
}
