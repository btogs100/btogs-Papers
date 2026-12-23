// Water on the glass, simulated: every drop has a position, size and speed.
// Rain adds drops; drops that touch merge (their water adds up); once a drop is heavy
// enough it slides down, stop-and-go, picking up every drop in its way and leaving a
// trail of small ones; small drops slowly evaporate when the rain stops.
// The drops are painted as soft blobs into a small texture ("field"); the shaders turn
// that into metaball water with refraction and highlights.
import QtQuick

Item {
    id: gw
    property real rain: 0            // 0..1: how hard rain is hitting the glass
    property int quality: 0          // 0 Low, 1 Balanced, 2 High
    property real viewW: 1366
    property real viewH: 768

    // simulation / texture size: a third or a quarter of the screen
    readonly property real simScale: quality === 0 ? 0.25 : 0.33
    readonly property int simW: Math.max(32, Math.round(viewW * simScale))
    readonly property int simH: Math.max(32, Math.round(viewH * simScale))
    readonly property int maxDrops: quality === 0 ? 260 : quality === 1 ? 420 : 650
    readonly property real u: simH / 192           // size unit: keeps the look the same at any resolution
    readonly property alias field: field
    readonly property bool busy: rain > 0.01 || drops.length > 0

    property var drops: []
    property real spawnDebt: 0

    // ---- Interactive Mode: a finger wipes the glass from (x0, y0) to (x1, y1), in screen pixels.
    // The water it pushes along gathers at the finger and runs down in heavy drops.
    property bool fogged: false            // also keep a picture of where the fog was wiped
    readonly property alias wipeField: wipeField
    property var strokes: []
    property real carry: 0
    property bool marks: false
    property real fadeAcc: 0
    function wipe(x0, y0, x1, y1) {
        var kx = simW / Math.max(1, viewW), ky = simH / Math.max(1, viewH);
        x0 *= kx; x1 *= kx; y0 *= ky; y1 *= ky;
        var dx = x1 - x0, dy = y1 - y0, L = Math.max(1e-4, dx * dx + dy * dy), R = 6.5 * u, list = drops;
        for (var i = 0; i < list.length; i++) {
            var d = list[i], t = Math.max(0, Math.min(1, ((d.x - x0) * dx + (d.y - y0) * dy) / L));
            var ex = d.x - x0 - dx * t, ey = d.y - y0 - dy * t;
            if (ex * ex + ey * ey < R * R) { carry += d.r * d.r * d.r; d.r = 0; }
        }
        drops = list.filter(function (d) { return d.r > 0; });
        var full = Math.pow(3.7 * u, 3);
        if (carry > full) { shed(x1, y1 + R * 1.1, full); carry -= full; }
        wipeX = x1; wipeY = y1 + R * 1.1;
        if (fogged) { strokes.push([x0, y0, x1, y1]); marks = true; wipeField.requestPaint(); }
        field.requestPaint();
    }
    property real wipeX: 0
    property real wipeY: 0
    function shed(x, y, vol) { drops.push({ x: x, y: y, r: Math.cbrt(vol), vy: 0, pin: 0, dist: 0, s: rnd() * 6.28 }); }
    function wipeEnd() { if (carry > Math.pow(0.8 * u, 3)) shed(wipeX, wipeY, carry); carry = 0; }

    function clear() { drops = []; field.requestPaint(); }

    function rnd() { return Math.random(); }

    function advance(dt) {
        dt = Math.min(0.12, dt);
        // wiped glass slowly fogs up again
        if (marks) { fadeAcc += dt; if (fadeAcc > 1) wipeField.requestPaint(); }
        if (!busy) return;
        var U = u, list = drops, W = simW, H = simH;
        var rSlide = 2.6 * U, g = 46 * U;

        // 1. rain hitting the glass
        spawnDebt += rain * rain * 95 * dt * (W * H) / (340 * 192);
        while (spawnDebt >= 1) {
            spawnDebt -= 1;
            var q = rnd();
            var nr = U * (0.45 + 1.7 * q * q * q);
            if (list.length < maxDrops * 0.85) {
                list.push({ x: rnd() * W, y: rnd() * H, r: nr, vy: 0, pin: 0, dist: 0, s: rnd() * 6.28 });
            } else {
                // crowded glass: the raindrop lands on a drop that's already there and feeds it
                var hit = list[Math.floor(rnd() * list.length)];
                hit.r = Math.cbrt(hit.r * hit.r * hit.r + nr * nr * nr);
            }
        }

        // 2. gravity, friction, wobble and trails
        var born = [];
        for (var i = 0; i < list.length; i++) {
            var d = list[i];
            if (d.pin > 0) { d.pin -= dt; d.vy = 0; continue; }
            if (d.r < rSlide) { d.vy = 0; continue; }          // small drops cling to the glass
            var vmax = 10 * U * (d.r / rSlide);
            d.vy = Math.min(vmax, d.vy + g * dt * (d.r - rSlide) / d.r);
            var dy = d.vy * dt;
            d.y += dy;
            d.x += Math.sin(d.y * 0.3 / U + d.s) * dy * 0.12;   // runs wander a little sideways
            d.dist += dy;
            // leave a little water behind now and then
            if (d.dist > 1.7 * d.r) {
                d.dist = 0;
                if (rnd() < 0.6 && list.length + born.length < maxDrops) {
                    var rt = d.r * (0.2 + 0.16 * rnd());
                    born.push({ x: d.x + (rnd() - 0.5) * d.r * 0.4, y: d.y - d.r * 1.1, r: rt, vy: 0, pin: 0, dist: 0, s: rnd() * 6.28 });
                    d.r = Math.cbrt(Math.max(0.01, d.r * d.r * d.r - rt * rt * rt));
                }
            }
            // stop-and-go: smaller runners catch on the glass for a moment
            if (d.r < rSlide * 1.7 && rnd() < dt * 0.9) d.pin = 0.15 + 0.8 * rnd();
        }
        for (var b = 0; b < born.length; b++) list.push(born[b]);

        // 3. drops that touch become one (volume adds up), found with a coarse grid
        var cs = 8 * U, cols = Math.ceil(W / cs) + 2, grid = {};
        for (var k = 0; k < list.length; k++) {
            var e = list[k];
            if (e.r <= 0) continue;
            var cx = Math.floor(e.x / cs), cy = Math.floor(e.y / cs);
            for (var oy = -1; oy <= 1; oy++) {
                for (var ox = -1; ox <= 1; ox++) {
                    var cell = grid[(cy + oy) * cols + (cx + ox)];
                    if (!cell) continue;
                    for (var m = 0; m < cell.length; m++) {
                        var o = cell[m];
                        if (o.r <= 0 || o === e) continue;
                        var ddx = o.x - e.x, ddy = o.y - e.y, rr = (o.r + e.r) * 0.82;
                        if (ddx * ddx + ddy * ddy < rr * rr) {
                            var ve = e.r * e.r * e.r, vo = o.r * o.r * o.r, vt = ve + vo;
                            // the merged drop sits at the shared centre of mass
                            o.x = (o.x * vo + e.x * ve) / vt;
                            o.y = (o.y * vo + e.y * ve) / vt;
                            o.r = Math.cbrt(vt);
                            o.vy = Math.max(o.vy, e.vy);
                            o.pin = 0;
                            e.r = 0;
                            break;
                        }
                    }
                    if (e.r <= 0) break;
                }
                if (e.r <= 0) break;
            }
            if (e.r <= 0) continue;
            var key = cy * cols + cx;
            (grid[key] || (grid[key] = [])).push(e);
        }

        // 4. evaporation, and drops that ran off the bottom
        var dry = rain < 0.05;
        var out = [];
        for (var n = 0; n < list.length; n++) {
            var f = list[n];
            if (f.r <= 0) continue;
            if (dry) f.r -= (f.r < 1.3 * U ? 0.18 : 0.05) * U * dt;
            else if (f.r < 1.0 * U) f.r -= 0.01 * U * dt;
            if (f.r < 0.3 * U || f.y - f.r * 2 > H) continue;
            out.push(f);
        }
        drops = out;
        field.requestPaint();
    }

    Canvas {
        id: wipeField
        x: -width - 8
        y: gw.simH + 8
        width: gw.fogged ? gw.simW : 1
        height: gw.fogged ? gw.simH : 1
        renderStrategy: Canvas.Immediate
        renderTarget: Canvas.Image
        onPaint: {
            var ctx = getContext("2d");
            if (gw.fadeAcc > 1) {
                ctx.globalCompositeOperation = "destination-out";
                ctx.fillStyle = "rgba(0,0,0," + Math.min(1, gw.fadeAcc * 0.028).toFixed(3) + ")";
                ctx.fillRect(0, 0, width, height);
                gw.fadeAcc = 0;
            }
            ctx.globalCompositeOperation = "source-over";
            ctx.lineCap = "round";
            for (var i = 0; i < gw.strokes.length; i++) {
                var s = gw.strokes[i];
                for (var k = 0; k < 2; k++) {        // a soft-edged fingertip
                    ctx.strokeStyle = k ? "rgba(255,255,255,1)" : "rgba(255,255,255,0.45)";
                    ctx.lineWidth = (k ? 8 : 11.5) * gw.u;
                    ctx.beginPath(); ctx.moveTo(s[0], s[1]); ctx.lineTo(s[2] + 0.01, s[3]); ctx.stroke();
                }
            }
            gw.strokes = [];
        }
    }

    // The field texture. It must be "visible" for its texture to exist, so it sits just
    // outside the screen, where drawing it costs nothing.
    Canvas {
        id: field
        x: -width - 8
        y: 0
        width: gw.simW
        height: gw.simH
        renderStrategy: Canvas.Immediate
        renderTarget: Canvas.Image
        readonly property url blob: Qt.resolvedUrl("waterblob.png")
        Component.onCompleted: loadImage(blob)
        onImageLoaded: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.globalCompositeOperation = "source-over";
            ctx.clearRect(0, 0, width, height);
            if (!isImageLoaded(blob)) return;
            ctx.globalCompositeOperation = "lighter";   // fields add up: touching drops melt together
            var list = gw.drops;
            for (var i = 0; i < list.length; i++) {
                var d = list[i];
                var R = d.r * 1.74;                        // threshold of the falloff lands at radius r
                if (d.vy > 0.5) {
                    // a running drop: heavy round head, tapering tail above it
                    var st = Math.min(0.5, d.vy / (30 * gw.u));
                    ctx.drawImage(blob, d.x - R, d.y - R * (1 + st), R * 2, R * 2 * (1 + st * 0.5));
                    var R1 = R * 0.78, R2 = R * 0.55;
                    ctx.drawImage(blob, d.x - R1, d.y - R * (0.55 + st) - R1, R1 * 2, R1 * 2);
                    ctx.drawImage(blob, d.x - R2, d.y - R * (1.05 + st) - R2, R2 * 2, R2 * 2);
                } else {
                    ctx.drawImage(blob, d.x - R, d.y - R, R * 2, R * 2);
                }
            }
        }
    }
}
