// Fireflies (interactive): a summer night meadow. Fireflies drift and blink on their own;
// they gather and circle around the pointer, and a click startles them: they flash
// and scatter. The grass leans away from the pointer.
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
    // Interactive Mode: a glass jar. Hold to catch fireflies, click to let them out again
    property bool interactMode: false
    readonly property bool sceneTool: true
    readonly property real jarH: height * 0.21
    property real jarX: width * 0.5
    property real jarY: height * 0.7
    property int caught: 0
    property real downFor: 0
    onInteractModeChanged: if (!interactMode) letGo(false)
    function letGo(up) {
        for (var i = 0; i < flies.length; i++) {
            var f = flies[i];
            if (!f.jar) continue;
            f.jar = false; f.free = time;
            if (up) { f.vx = (Math.random() - 0.5) * height * 0.5; f.vy = -height * (0.35 + 0.5 * Math.random()); }
        }
        caught = 0;
    }

    function opt(k, d) { return settings && settings[k] !== undefined ? settings[k] : d; }

    property real time: 0
    readonly property real renderScale: [0.5, 0.7, 1.0][Math.max(0, Math.min(2, quality))]
    readonly property int count: Math.round(opt("count", 1.0) * [40, 65, 100][Math.max(0, Math.min(2, quality))])
    readonly property int wantFps: visible && entry !== null ? Math.min(maxFps, 24) : 0

    property var flies: []
    property real flash: 0          // after a click, everybody lights up for a moment
    property real gathered: 0       // how many are near the pointer (warms the grass a little)

    function makeFlies() {
        var list = [];
        for (var i = 0; i < count; i++) {
            var depth = 0.35 + 0.65 * Math.random();
            list.push({ x: Math.random() * width, y: height * (0.3 + 0.65 * Math.random()), vx: 0, vy: 0,
                        dir: Math.random() * 6.28, depth: depth, phase: Math.random() * 6.28,
                        period: 2.2 + Math.random() * 3.5, orbit: 0.4 + Math.random() * 0.9, spin: Math.random() < 0.5 ? -1 : 1 });
        }
        flies = list;
    }
    onCountChanged: if (width > 0 && height > 0) makeFlies()
    onWidthChanged: if (width > 0 && height > 0 && flies.length === 0) makeFlies()
    onHeightChanged: if (width > 0 && height > 0 && flies.length === 0) makeFlies()

    function tap(x, y) {
        if (interactMode && caught > 0) { flash = 0.8; letGo(true); return; }
        flash = 1;
        for (var i = 0; i < flies.length; i++) {
            var f = flies[i], dx = f.x - x, dy = f.y - y, d = Math.sqrt(dx * dx + dy * dy) + 1;
            var push = 900 * Math.exp(-d / (height * 0.25)) * f.depth;
            f.vx += dx / d * push; f.vy += dy / d * push;
        }
    }

    function advance(dt) {
        dt = Math.min(0.1, dt);
        time = (time + dt) % 3600;
        flash = Math.max(0, flash - dt * 0.8);
        var H = height, W = width, near = 0;
        var px = pointer.x, py = pointer.y, hasP = pointerInside && px >= 0;
        var speed = 30 * (H / 768);
        var jx = 0, jy = 0, JH = jarH, JW = JH * 0.58;
        if (interactMode) {
            if (hasP) { jarX = px; jarY = py; }
            jx = jarX; jy = jarY;
            downFor = pointerDown && hasP ? downFor + dt : 0;
        }
        var catching = downFor > 0.18;
        for (var i = 0; i < flies.length; i++) {
            var f = flies[i], s = speed * f.depth;
            if (interactMode) {
                if (f.jar) {                       // inside: buzz around, bump against the glass, travel along
                    f.lx += f.lvx * dt; f.ly += f.lvy * dt;
                    f.lvx += (Math.random() - 0.5) * JW * 14 * dt; f.lvy += (Math.random() - 0.5) * JW * 14 * dt;
                    f.lvx *= 1 - 0.8 * dt; f.lvy *= 1 - 0.8 * dt;
                    if (Math.abs(f.lx) > JW * 0.5) { f.lx = Math.sign(f.lx) * JW * 0.5; f.lvx *= -0.8; }
                    if (f.ly > JH * 0.40) { f.ly = JH * 0.40; f.lvy = -Math.abs(f.lvy) * 0.8; }
                    if (f.ly < -JH * 0.12) { f.ly = -JH * 0.12; f.lvy = Math.abs(f.lvy) * 0.8; }
                    f.x = jx + f.lx; f.y = jy + f.ly;
                    continue;
                }
                if (catching && !(time - f.free < 1.5)) {
                    var cx = jx - f.x, cy = jy - JH * 0.42 - f.y, cd = Math.sqrt(cx * cx + cy * cy) + 1;
                    if (cd < H * 0.42) { var suck = (1 - cd / (H * 0.42)) * H * 3.4; f.vx += cx / cd * suck * dt; f.vy += cy / cd * suck * dt; }
                    if (Math.abs(f.x - jx) < JW * 0.6 && Math.abs(f.y - jy) < JH * 0.52) {
                        f.jar = true; caught++;
                        f.lx = f.x - jx; f.ly = f.y - jy; f.lvx = f.vx * 0.2; f.lvy = Math.abs(f.vy) * 0.2;
                        continue;
                    }
                }
            }
            // lazy wandering
            f.dir += (Math.sin(time * 0.5 + f.phase * 3) * 1.6 + (Math.random() - 0.5) * 2) * dt;
            var ax = Math.cos(f.dir) * s, ay = Math.sin(f.dir) * s * 0.7;
            // stay over the meadow and the edge of the woods
            if (f.y < H * 0.28) ay += (H * 0.28 - f.y) * 0.6;
            if (f.y > H * 0.97) ay -= (f.y - H * 0.97) * 1.5;
            if (f.x < 0) ax += -f.x * 0.8;
            if (f.x > W) ax -= (f.x - W) * 0.8;
            // drawn to the pointer: circle around it
            if (hasP && !interactMode) {
                var dx = px - f.x, dy = py - f.y, d = Math.sqrt(dx * dx + dy * dy);
                var reach = H * 0.33;
                if (d < reach) {
                    near++;
                    var r = H * 0.05 * f.orbit;
                    var a = time * 0.9 * f.spin + f.phase;
                    var tx = px + Math.cos(a) * r - f.x, ty = py + Math.sin(a) * r * 0.8 - f.y;
                    var pull = (1 - d / reach) * 2.2;
                    ax += tx * pull; ay += ty * pull;
                }
            }
            f.vx += ax * dt; f.vy += ay * dt;
            var damp = Math.exp(-dt * 1.6);
            f.vx *= damp; f.vy *= damp;
            f.x += f.vx * dt; f.y += f.vy * dt;
        }
        if (interactMode) near = caught;
        gathered += (Math.min(1, near / 12) - gathered) * Math.min(1, dt * 2);
        flyList.version++;
        bg.pointer = hasP ? Qt.point(px / W, py / H) : Qt.point(-1, -1);
        view.scheduleUpdate();
    }

    // ---- the night behind them
    ShaderEffect {
        id: backFx
        width: Math.max(1, Math.round(sc.width)); height: Math.max(1, Math.round(sc.height))
        blending: false
        property real aspect: sc.width / Math.max(1, sc.height)
        property point res: Qt.point(width, height)
        property real palette: sc.opt("palette", 0)
        fragmentShader: Qt.resolvedUrl("../../shaders/nightwood.frag.qsb")
        onPaletteChanged: backTex.scheduleUpdate()
        onWidthChanged: backTex.scheduleUpdate()
        onHeightChanged: backTex.scheduleUpdate()
    }
    ShaderEffectSource {                         // drawn once: sky, moon, forest, meadow
        id: backTex
        sourceItem: backFx
        hideSource: true; live: false; smooth: true
        textureSize: Qt.size(backFx.width, backFx.height)
        width: 1; height: 1; visible: false
        Component.onCompleted: scheduleUpdate()
    }
    ShaderEffect {
        id: bg
        property variant backTex: backTex
        width: Math.max(1, Math.round(sc.width * sc.renderScale))
        height: Math.max(1, Math.round(sc.height * sc.renderScale))
        property real time: sc.time
        property real aspect: sc.width / Math.max(1, sc.height)
        property point res: Qt.point(width, height)
        property point pointer: Qt.point(-1, -1)
        property real palette: sc.opt("palette", 0)
        property real glow: sc.gathered
        property real scrim: sc.scrim
        property real clockY: 0.5 + sc.clockOffsetY
        fragmentShader: Qt.resolvedUrl("../../shaders/fireflies.frag.qsb")
    }
    ShaderEffectSource {
        id: view
        anchors.fill: parent
        sourceItem: bg
        hideSource: true
        live: false
        smooth: true
        textureSize: Qt.size(bg.width, bg.height)
    }

    // warm light from the jar
    Image {
        visible: sc.interactMode && sc.caught > 0
        source: "firefly.png"
        width: sc.jarH * 3.4; height: width
        x: sc.jarX - width / 2; y: sc.jarY - height / 2
        opacity: Math.min(0.34, 0.03 * sc.caught) * (0.85 + 0.15 * Math.sin(sc.time * 2.1))
    }
    // ---- the fireflies: one small glow image each (the scene graph batches them)
    Item {
        id: flyList
        anchors.fill: parent
        property int version: 0
        Repeater {
            model: sc.flies.length
            delegate: Image {
                required property int index
                readonly property var f: sc.flies[index]
                readonly property real blink: f ? Math.pow(Math.max(0, Math.sin(sc.time * 6.2832 / f.period + f.phase)), 3) : 0
                source: "firefly.png"
                smooth: true
                width: f ? (22 + 34 * f.depth) * (sc.height / 768) : 0
                height: width
                // (version makes these follow the simulation every frame)
                x: flyList.version, (f ? f.x - width / 2 : 0)
                y: flyList.version, (f ? f.y - height / 2 : 0)
                opacity: f ? Math.min(1, 0.22 + 0.78 * Math.max(blink, sc.flash * f.depth)) * (0.5 + 0.5 * f.depth) : 0
                scale: 0.75 + 0.35 * Math.max(blink, sc.flash)
            }
        }
    }
    Image {
        visible: sc.interactMode && (sc.pointerInside || sc.caught > 0)
        source: sc.interactMode ? "tool-jar.png" : ""
        height: sc.jarH; width: height * 320 / 420
        smooth: true; mipmap: true
        x: (sc.pointerInside ? sc.pointer.x : sc.jarX) - width / 2
        y: (sc.pointerInside ? sc.pointer.y : sc.jarY) - height * 0.55
    }
}
