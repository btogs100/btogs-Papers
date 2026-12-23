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
    // Interactive Mode: a real rake follows the pointer, and the stones can be carried around
    property bool interactMode: false
    readonly property bool sceneTool: true
    readonly property bool board: opt("tool", 0) === 1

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
    readonly property bool touching: pointerInside || pointerDown || pendingRing !== null || stonesMoving
    property double now: 0
    readonly property int wantFps: !visible || entry === null ? 0 : (touching ? Math.min(maxFps, 30) : 1)
    property real settleAcc: 0

    // ---- stones: [x, y (0..1), size, lift 0..1]
    property var stones: [[0.24, 0.34, 0.075, 0], [0.74, 0.63, 0.1, 0], [0.82, 0.42, 0.045, 0]]
    property int carried: -1
    property var grabAt: [0, 0]
    function stoneAt(x, y) {
        for (var i = 0; i < 3; i++) {
            var s = stones[i], dx = (x / height - s[0] * aspect) / 1.25, dy = y / height - s[1];
            if (Math.sqrt(dx * dx + dy * dy) < s[2] * 1.05) return i;
        }
        return -1;
    }
    onPointerDownChanged: {
        if (pointerDown && interactMode) {
            carried = stoneAt(pointer.x, pointer.y);
            if (carried >= 0) grabAt = [stones[carried][0] - pointer.x / width, stones[carried][1] - pointer.y / height];
        } else carried = -1;
    }
    property bool stonesMoving: false
    function moveStones(dt) {
        var any = false;
        for (var i = 0; i < 3; i++) {
            var s = stones[i], want = i === carried ? 1 : 0;
            if (Math.abs(want - s[3]) > 0.005) { s[3] += (want - s[3]) * Math.min(1, dt * 9); any = true; } else s[3] = want;
            if (i === carried && pointerInside) {
                var nx = Math.max(0.03, Math.min(0.97, pointer.x / width + grabAt[0])), ny = Math.max(0.05, Math.min(0.95, pointer.y / height + grabAt[1]));
                if (Math.abs(nx - s[0]) + Math.abs(ny - s[1]) > 0.0003) { s[0] = nx; s[1] = ny; any = true; }
            }
        }
        stonesMoving = any;
        if (any) {
            render.s0 = vec(0); render.s1 = vec(1); render.s2 = vec(2);
            thingsFx.s0 = vec(0); thingsFx.s1 = vec(1); thingsFx.s2 = vec(2);
            thingsTex.scheduleUpdate();
        }
        return any;
    }
    function vec(i) { var s = stones[i]; return Qt.vector4d(s[0], s[1], s[2], s[3]); }

    // the rake turns to follow the stroke, whichever way round is nearer (you can push or pull)
    property real toolAngle: -28
    function turnTool(dx, dy, dt) {
        if (dx * dx + dy * dy < 4) return;
        var a = Math.atan2(dy, dx) * 180 / Math.PI - 90, d = ((a - toolAngle) % 180 + 270) % 180 - 90;
        toolAngle += d * Math.min(1, dt * 10);
    }
    function tap(x, y) { if (interactMode && stoneAt(x, y) >= 0) return; pendingRing = [x / width, y / height]; }

    function advance(dt) {
        dt = Math.min(0.5, dt);
        time = (time + dt) % 3600;
        var mode = 0, seg = Qt.vector4d(0, 0, 0, 0);
        if (pointerInside && pointer.x >= 0) {
            var x = pointer.x / width, y = pointer.y / height;
            if (lastPointer && interactMode) turnTool((x - lastPointer[0]) * width, (y - lastPointer[1]) * height, dt);
            if (carried < 0 && lastPointer && (Math.abs(lastPointer[0] - x) + Math.abs(lastPointer[1] - y)) > 0.0005) {
                mode = pointerDown ? (interactMode && board ? 3 : 2) : (!interactMode && opt("finger", true) ? 1 : 0);
                seg = Qt.vector4d(lastPointer[0], lastPointer[1], x, y);
            }
            lastPointer = [x, y];
        } else lastPointer = null;
        var ring = Qt.vector4d(0, 0, 0, 0);
        if (pendingRing) { ring = Qt.vector4d(pendingRing[0], pendingRing[1], spacing * 7, 1); pendingRing = null; }
        var moved = moveStones(dt);
        // fading follows real time, whatever the frame rate
        settleAcc += dt;
        if (mode === 0 && ring.w === 0 && settleAcc < 4) {     // nothing to do yet
            if (moved) view.scheduleUpdate();
            return;
        }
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
        id: thingsFx
        width: render.width; height: render.height
        blending: false
        property real aspect: sc.aspect
        property point res: Qt.point(width, height)
        property vector4d s0: Qt.vector4d(0.24, 0.34, 0.075, 0)
        property vector4d s1: Qt.vector4d(0.74, 0.63, 0.1, 0)
        property vector4d s2: Qt.vector4d(0.82, 0.42, 0.045, 0)
        property real petals: sc.opt("petals", 0.5)
        fragmentShader: Qt.resolvedUrl("../../shaders/sandthings.frag.qsb")
        onPetalsChanged: thingsTex.scheduleUpdate()
        onWidthChanged: thingsTex.scheduleUpdate()
        onHeightChanged: thingsTex.scheduleUpdate()
    }
    ShaderEffectSource {
        id: thingsTex
        sourceItem: thingsFx
        hideSource: true; live: false; smooth: true
        textureSize: Qt.size(thingsFx.width, thingsFx.height)
        width: 1; height: 1; visible: false
        Component.onCompleted: scheduleUpdate()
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
        property vector4d s0: Qt.vector4d(0.24, 0.34, 0.075, 0)
        property vector4d s1: Qt.vector4d(0.74, 0.63, 0.1, 0)
        property vector4d s2: Qt.vector4d(0.82, 0.42, 0.045, 0)
        property variant thingsTex: thingsTex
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
    // the tool itself (its picture has the tines 72 px apart, exactly one groove each)
    Image {
        id: tool
        visible: sc.interactMode && sc.pointerInside && sc.carried < 0 && opacity > 0
        readonly property real k: sc.spacing * sc.height / 72
        readonly property real cx: sc.board ? 230 : 200
        readonly property real cy: sc.board ? 80 : 60
        source: !sc.interactMode ? "" : sc.board ? "tool-board.png" : "tool-rake.png"
        width: (sc.board ? 460 : 400) * k; height: (sc.board ? 700 : 900) * k
        smooth: true; mipmap: true
        x: sc.pointer.x - cx * k; y: sc.pointer.y - cy * k - (sc.pointerDown ? 0 : 7 * sc.height / 768)
        transform: Rotation { origin.x: tool.cx * tool.k; origin.y: tool.cy * tool.k; angle: sc.toolAngle }
        opacity: sc.pointerDown ? 1 : 0.94
    }
    onWidthChanged: { state.scheduleUpdate(); view.scheduleUpdate(); }
    onSettingsChanged: view.scheduleUpdate()
    Component.onCompleted: { state.scheduleUpdate(); view.scheduleUpdate(); }
}
