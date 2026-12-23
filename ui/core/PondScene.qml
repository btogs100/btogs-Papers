// Koi Pond (interactive): clear water over pebbles with koi and lily pads.
// The water surface is a real wave simulation on the GPU (a small half-float texture,
// one step per frame). The pointer leaves a wake, a click drops a pebble, and the koi
// come to where you tap (like feeding them) or dart off when the pointer rushes past.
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
    // Interactive Mode: hold to sprinkle fish food; the koi race for it
    property bool interactMode: false
    readonly property bool sceneTool: true
    property var pellets: []              // [{x, y (screen heights), a, sink}]
    property real sprinkle: 0
    property int rev: 0
    function feed(x, y) {
        if (pellets.length >= 40) return;
        var a = Math.random() * 6.28, r = Math.sqrt(Math.random()) * 0.035;
        pellets.push({ x: x / height + Math.cos(a) * r, y: y / height + Math.sin(a) * r, a: a, age: 0 });
        poke(x / width + Math.cos(a) * r / aspect, y / height + Math.sin(a) * r, 0.006, 0.35);
        rev++;
    }
    function nearest(k) {
        var best = null, bd = 1e9;
        for (var i = 0; i < pellets.length; i++) { var p = pellets[i], d = (p.x - k.x) * (p.x - k.x) + (p.y - k.y) * (p.y - k.y); if (d < bd) { bd = d; best = p; } }
        return best;
    }

    function opt(k, d) { return settings && settings[k] !== undefined ? settings[k] : d; }

    property real time: 0
    readonly property real aspect: width / Math.max(1, height)
    readonly property real renderScale: [0.6, 0.8, 1.0][Math.max(0, Math.min(2, quality))]
    readonly property int simW: Math.max(64, Math.round(width / [7, 5, 4][Math.max(0, Math.min(2, quality))]))
    readonly property int simH: Math.max(36, Math.round(simW * height / Math.max(1, width)))
    readonly property int wantFps: visible && entry !== null ? Math.min(maxFps, 24) : 0

    // ---- pokes waiting for the next wave step: [x, y (0..1), radius (screen heights), strength]
    property var pokes: []
    function poke(x, y, r, s) { if (pokes.length < 4) pokes.push([x, y, r, s]); }
    function tap(x, y) {
        if (interactMode) { for (var i = 0; i < 4; i++) feed(x, y); return; }
        poke(x / width, y / height, 0.03, 1.6);
        food = { x: x / height, y: y / height, until: time + 9 };
    }

    // ---- koi
    property var koi: []
    property var food: null
    property var lastPointer: null
    function makeKoi() {
        var n = Math.round(opt("koi", 3)), list = [];
        for (var i = 0; i < n; i++)
            list.push({ x: 0.3 + Math.random() * (aspect - 0.6), y: 0.25 + Math.random() * 0.5, a: Math.random() * 6.28,
                        v: 0.04, tx: 0, ty: 0, retarget: 0, size: 0.115 + 0.035 * Math.random(), flee: 0 });
        koi = list;
    }
    onSettingsChanged: if (koi.length !== Math.round(opt("koi", 3))) makeKoi()
    Component.onCompleted: makeKoi()

    function angleTo(a, b) { var d = b - a; while (d > Math.PI) d -= 2 * Math.PI; while (d < -Math.PI) d += 2 * Math.PI; return d; }

    function stepKoi(dt, px, py, pspeed) {
        for (var i = 0; i < koi.length; i++) {
            var k = koi[i];
            var tx = k.tx, ty = k.ty, want = 0.045;
            var pel = pellets.length ? nearest(k) : null;
            if (pel) {
                tx = pel.x; ty = pel.y; want = 0.17;
                // the mouth is at the front of the fish
                var mx = k.x + Math.cos(k.a) * k.size * 0.5 - pel.x, my = k.y + Math.sin(k.a) * k.size * 0.5 - pel.y;
                if (mx * mx + my * my < 0.0009) { pellets.splice(pellets.indexOf(pel), 1); rev++; poke(pel.x / aspect, pel.y, 0.010, 0.5); }
            } else if (food && time < food.until) {
                tx = food.x + Math.cos(i * 2.1 + time) * 0.04; ty = food.y + Math.sin(i * 2.1 + time) * 0.04;
                want = 0.11;
                // nibbling at the surface
                if (Math.abs(k.x - food.x) + Math.abs(k.y - food.y) < 0.06 && Math.random() < dt * 1.5)
                    poke(k.x / aspect, k.y, 0.008, 0.25);
            } else if (time > k.retarget || Math.abs(k.x - tx) + Math.abs(k.y - ty) < 0.05) {
                k.tx = 0.12 + Math.random() * (aspect - 0.24); k.ty = 0.12 + Math.random() * 0.76;
                k.retarget = time + 6 + Math.random() * 10;
                tx = k.tx; ty = k.ty;
            }
            // startled by a fast pointer close by
            if (px >= 0 && pspeed > 0.6 && Math.abs(k.x - px) + Math.abs(k.y - py) < 0.16) k.flee = 1.2;
            var turn = pel ? 2.6 : 1.2;
            var goal = Math.atan2(ty - k.y, tx - k.x);
            if (k.flee > 0) {
                goal = Math.atan2(k.y - py, k.x - px); want = 0.28; turn = 4; k.flee -= dt;
            }
            k.a += Math.max(-turn * dt, Math.min(turn * dt, angleTo(k.a, goal))) + Math.sin(time * 0.7 + i) * 0.15 * dt;
            k.v += (want - k.v) * Math.min(1, dt * 1.5);
            k.x += Math.cos(k.a) * k.v * dt;
            k.y += Math.sin(k.a) * k.v * dt;
            k.x = Math.max(0.03, Math.min(aspect - 0.03, k.x));
            k.y = Math.max(0.03, Math.min(0.97, k.y));
        }
    }
    function koiVec(i) { var k = koi[i]; return k ? Qt.vector4d(k.x, k.y, k.a, k.size) : Qt.vector4d(0, 0, 0, 0); }

    function advance(dt) {
        dt = Math.min(0.1, dt);
        time = (time + dt) % 3600;
        // the pointer's wake
        var px = -1, py = -1, pspeed = 0;
        if (pointerInside && pointer.x >= 0) {
            px = pointer.x / height; py = pointer.y / height;
            if (lastPointer) {
                var dx = pointer.x - lastPointer.x, dy = pointer.y - lastPointer.y;
                var dist = Math.sqrt(dx * dx + dy * dy);
                pspeed = dist / Math.max(dt, 0.001) / height;
                if (dist > 1.5) poke(pointer.x / width, pointer.y / height, 0.012, Math.min(0.5, 0.06 + dist * 0.01));
            }
            lastPointer = { x: pointer.x, y: pointer.y };
        } else lastPointer = null;
        if (interactMode && pointerDown && pointerInside) {
            sprinkle += dt * 9;
            while (sprinkle >= 1) { sprinkle -= 1; feed(pointer.x, pointer.y); }
        } else if (pointerDown && pointerInside) poke(pointer.x / width, pointer.y / height, 0.016, 0.25);
        // drops from the trees now and then
        if (Math.random() < dt * opt("drops", 0.35)) poke(Math.random(), Math.random(), 0.005 + Math.random() * 0.006, 0.4 + Math.random() * 0.8);
        stepKoi(dt, px, py, interactMode && pointerDown ? 0 : pspeed);
        for (var q = pellets.length - 1; q >= 0; q--) {            // uneaten food drifts, then sinks
            var pl = pellets[q]; pl.age += dt;
            pl.x += Math.cos(pl.a + pl.age * 0.3) * 0.003 * dt; pl.y += Math.sin(pl.a + pl.age * 0.3) * 0.003 * dt;
            if (pl.age > 25) { pellets.splice(q, 1); }
        }
        if (pellets.length) rev++;

        var z = Qt.vector4d(0, 0, 0, 0), d = [];
        for (var i = 0; i < 4; i++) d.push(i < pokes.length ? Qt.vector4d(pokes[i][0], pokes[i][1], pokes[i][2], pokes[i][3]) : z);
        sim.d0 = d[0]; sim.d1 = d[1]; sim.d2 = d[2]; sim.d3 = d[3];
        pokes = [];
        state.scheduleUpdate();
        render.k0 = koiVec(0); render.k1 = koiVec(1); render.k2 = koiVec(2); render.k3 = koiVec(3);
        view.scheduleUpdate();
    }

    // ---- wave simulation: renders its next step from its own last output
    ShaderEffect {
        id: sim
        width: sc.simW; height: sc.simH
        property variant prev: state
        property point texel: Qt.point(1 / sc.simW, 1 / sc.simH)
        property real aspect: sc.aspect
        property real damping: 0.986
        property vector4d d0: Qt.vector4d(0, 0, 0, 0)
        property vector4d d1: Qt.vector4d(0, 0, 0, 0)
        property vector4d d2: Qt.vector4d(0, 0, 0, 0)
        property vector4d d3: Qt.vector4d(0, 0, 0, 0)
        property real reset: 0
        fragmentShader: Qt.resolvedUrl("../../shaders/pondsim.frag.qsb")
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

    // the pebble floor: drawn once (and again only if the size or colours change)
    ShaderEffect {
        id: floorFx
        width: Math.max(1, Math.round(sc.width * sc.renderScale))
        height: Math.max(1, Math.round(sc.height * sc.renderScale))
        property real aspect: sc.aspect
        property real palette: sc.opt("palette", 0)
        fragmentShader: Qt.resolvedUrl("../../shaders/pondfloor.frag.qsb")
        onPaletteChanged: floorTex.scheduleUpdate()
        onWidthChanged: floorTex.scheduleUpdate()
    }
    ShaderEffectSource {
        id: floorTex
        sourceItem: floorFx
        hideSource: true
        live: false
        smooth: true
        textureSize: Qt.size(floorFx.width, floorFx.height)
        width: 1; height: 1; visible: false
        Component.onCompleted: scheduleUpdate()
    }

    ShaderEffect {
        id: render
        width: Math.max(1, Math.round(sc.width * sc.renderScale))
        height: Math.max(1, Math.round(sc.height * sc.renderScale))
        property variant wave: state
        property variant floorTex: floorTex
        property real time: sc.time
        property real aspect: sc.aspect
        property point res: Qt.point(width, height)
        property point texel: Qt.point(1 / sc.simW, 1 / sc.simH)
        property vector4d k0: Qt.vector4d(0, 0, 0, 0)
        property vector4d k1: Qt.vector4d(0, 0, 0, 0)
        property vector4d k2: Qt.vector4d(0, 0, 0, 0)
        property vector4d k3: Qt.vector4d(0, 0, 0, 0)
        property real palette: sc.opt("palette", 0)
        property real pads: sc.opt("pads", 0.45)
        property real scrim: sc.scrim
        property real clockY: 0.5 + sc.clockOffsetY
        fragmentShader: Qt.resolvedUrl("../../shaders/pond.frag.qsb")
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
    Repeater {
        model: sc.rev >= 0 ? sc.pellets.length : 0
        delegate: Rectangle {
            required property int index
            readonly property var q: sc.rev >= 0 && index < sc.pellets.length ? sc.pellets[index] : null
            width: sc.height * 0.0085; height: width * 0.9; radius: width / 2
            x: sc.rev, (q ? q.x * sc.height - width / 2 : 0); y: sc.rev, (q ? q.y * sc.height - height / 2 : 0)
            color: index % 3 ? "#b06a2c" : "#c98a45"; border.width: 1; border.color: "#6b3a14"
            opacity: sc.rev, (q ? Math.min(1, (25 - q.age) / 4) : 0)
        }
    }
    onWidthChanged: view.scheduleUpdate()
}
