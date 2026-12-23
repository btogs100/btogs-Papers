// Interactive Mode: hands-on snow and water, on top of any wallpaper.
//  - Snow lies in a bank along the bottom of the screen (on top of the panel, if there is one).
//    Press to scoop it into a ball, drag through the bank to roll it bigger, throw it, or set
//    it down gently and stack balls: two or more make a snowman.
//  - A thrown ball knocks the snow off desktop icons and bursts.
//  - When it rains, dragging wipes the drops (and the fog) off the glass.
// It has no timer of its own: WallpaperHost's frame clock calls advance().
import QtQuick

Item {
    id: play
    property bool on: false
    property real snow: 0                  // how hard it's snowing, 0..1
    property real depth: 0                 // the host's snow depth
    property bool quick: true              // preview weather: snow builds up fast
    property Item caps: null               // SnowCaps: icons and panels
    property var glass: null               // GlassWater, when there's water on the glass
    property bool sceneTool: false         // the wallpaper has a tool of its own (rake, jar, fish food)
    property real px: -1
    property real py: -1
    property bool inside: false

    readonly property real u: height / 768
    readonly property real gravity: 1500 * u
    readonly property real maxBank: 58 * u
    readonly property real maxBall: 62 * u

    // ---- state
    property var bank: []                  // snow height per column
    property var goal: []                  // natural drift shape, 0..1
    property var floorY: []                // what each column lies on
    readonly property real colW: 6 * u
    property real bankMax: 0
    property var held: null                // the ball in your hand
    property bool wiping: false
    readonly property bool holding: held !== null || wiping
    property var balls: []                 // flying and resting balls
    property var bits: []                  // powder
    property var trail: []
    property real lastX: -1
    property real lastY: -1
    property bool dirty: false
    property bool unsettled: false
    property real paintWait: 0
    property int rev: 0                    // bumped every step so the pictures follow

    readonly property bool snowy: on && (snow > 0.05 || bankMax > 1.5 * u || balls.length > 0)
    readonly property bool wet: on && glass !== null && glass !== undefined && glass.busy === true
    // anything here to play with at all?
    readonly property bool playable: snowy || wet
    readonly property int wantFps: !on ? 0 : (held !== null || balls.length > 0 && moving || bits.length > 0 || unsettled || wiping) ? 30 : snowy ? 1 : 0
    property bool moving: false

    function reset() { bank = []; bankMax = 0; balls = []; bits = []; held = null; wiping = false; moving = false; unsettled = false; rev++; paint.requestPaint(); }
    onOnChanged: reset()
    onWidthChanged: reset()
    onHeightChanged: reset()

    function setup() {
        var n = Math.ceil(width / colW) + 1, b = [], g = [];
        var s1 = Math.random() * 9, s2 = Math.random() * 9;
        for (var i = 0; i < n; i++) {
            var x = i / n * width / u;
            var k = 0.62 + 0.22 * Math.sin(x * 0.0071 + s1) + 0.12 * Math.sin(x * 0.019 + s2) + 0.05 * Math.sin(x * 0.053 + s1 * 3);
            g.push(k);
            b.push(k * maxBank * (snow > 0.05 ? Math.max(0.45, depth) : depth));   // start with enough to play with
        }
        goal = g; bank = b;
        floors(); measure();
        dirty = true;
    }
    function floors() {
        var n = goal.length, f = [], L = caps ? caps.ledges : [], lift = caps ? caps.taskbarLift : 0, changed = false;
        for (var i = 0; i < n; i++) {
            var x = i * colW, y = height;
            for (var j = 0; j < L.length; j++) if (x >= L[j].x && x <= L[j].x + L[j].w) y = Math.min(y, L[j].y - lift);
            f.push(y);
            if (floorY[i] !== y) changed = true;
        }
        if (changed) { floorY = f; dirty = true; }
    }
    function measure() { var m = 0; for (var i = 0; i < bank.length; i++) if (bank[i] > m) m = bank[i]; bankMax = m; }
    function col(x) { return Math.max(0, Math.min(bank.length - 1, Math.round(x / colW))); }
    function topAt(x) { return bank.length ? floorY[col(x)] - bank[col(x)] : height; }

    // take snow around x (a scoop of radius r, bottom at y); returns the amount (area)
    function dig(x, y, r) {
        var got = 0, a = col(x - r), b = col(x + r);
        for (var i = a; i <= b; i++) {
            var dx = i * colW - x, under = y + Math.sqrt(Math.max(0, r * r - dx * dx));
            var cut = Math.min(bank[i], under - (floorY[i] - bank[i]));
            if (cut > 0) { bank[i] -= cut; got += cut * colW; }
        }
        if (got > 0) { dirty = true; unsettled = true; }
        return got;
    }
    // drop snow at x: a soft mound with that area
    function heap(x, area, spread) {
        if (!bank.length) return;
        var a = col(x - spread * 2.5), b = col(x + spread * 2.5), w = 0, i;
        for (i = a; i <= b; i++) w += Math.exp(-Math.pow((i * colW - x) / spread, 2));
        for (i = a; i <= b; i++) bank[i] = Math.min(maxBank * 2.2, bank[i] + area / colW * Math.exp(-Math.pow((i * colW - x) / spread, 2)) / Math.max(0.01, w));
        dirty = true; unsettled = true;
    }
    function puff(x, y, r, vx, vy) {
        var n = Math.min(16, Math.round(6 + r / u * 0.35));
        for (var i = 0; i < n && bits.length < 70; i++) {
            var a = Math.random() * 6.283, s = (60 + 240 * Math.random()) * u;
            bits.push({ x: x + Math.cos(a) * r * 0.5, y: y + Math.sin(a) * r * 0.5, vx: Math.cos(a) * s + vx * 0.25,
                        vy: Math.sin(a) * s - 90 * u + vy * 0.12, r: (2 + 5.5 * Math.random()) * u * (0.6 + r / maxBall), life: 1 });
        }
    }
    function burst(b, vx, vy) {
        puff(b.x, b.y, b.r, vx, vy);
        heap(Math.max(0, Math.min(width, b.x)), 3.14 * b.r * b.r * 0.7, b.r * 1.25);
        b.dead = true;
    }

    // ---- the hand
    function iconAt(x, y, r) {
        if (!caps) return -1;
        for (var i = 0; i < caps.rects.length; i++) {
            var q = caps.rects[i];
            if (x > q.x - r && x < q.x + q.w + r && y > q.y - r && y < q.y + q.h + r) return i;
        }
        return -1;
    }
    function capAt(x, y) {
        if (!caps || !caps.snowEnabled) return -1;
        for (var i = 0; i < caps.rects.length; i++) {
            var q = caps.rects[i];
            if (x > q.x - 4 && x < q.x + q.w + 4 && y > q.y - q.h * 0.28 && y < q.y + q.h * 0.16 && caps.capDepthOf(i) > 0.15) return i;
        }
        return -1;
    }
    function ballAt(x, y) {
        for (var i = balls.length - 1; i >= 0; i--) {
            var b = balls[i];
            if ((b.x - x) * (b.x - x) + (b.y - y) * (b.y - y) < b.r * b.r * 1.35) return i;
        }
        return -1;
    }
    // would a press here be ours? (so the desktop doesn't start selecting icons instead)
    function claims(x, y) {
        if (!on) return false;
        if (snowy && (ballAt(x, y) >= 0 || capAt(x, y) >= 0)) return true;
        return playable;
    }
    function press(x, y) {
        if (!on) return false;
        trail = []; lastX = x; lastY = y;
        if (snowy) {
            if (!bank.length) setup();
            var i = ballAt(x, y);
            if (i >= 0) { held = balls[i]; balls.splice(i, 1); held.on = null; moving = true; rev++; return true; }
            i = capAt(x, y);
            if (i >= 0) { held = make(x, y, caps.rects[i].w * 0.2); caps.takeSnow(i); rev++; return true; }
            if (y > topAt(x) - 10 * u && bank[col(x)] > 1) { held = make(x, y, 6 * u); rev++; return true; }
            if (!sceneTool && snow > 0.05) { held = make(x, y, 3 * u); rev++; return true; }        // catch falling flakes
        }
        if (wet) { wiping = true; glass.wipe(x, y, x, y + 1); return true; }
        return false;
    }
    function make(x, y, r) { return { x: x, y: y, r: r, vx: 0, vy: 0, a: Math.random() * 360, va: 0, on: null, rest: false, dead: false }; }
    function release() {
        if (wiping) { wiping = false; if (glass) glass.wipeEnd(); }
        if (!held) return;
        var b = held, t = trail;
        held = null;
        // throwing speed: how the hand moved during the last moment
        if (t.length > 1) {
            var p = t[t.length - 1], q = t[0], dt = Math.max(0.03, (p.t - q.t) / 1000);
            if (Date.now() - p.t < 160) { b.vx = (p.x - q.x) / dt; b.vy = (p.y - q.y) / dt; }
            var s = Math.sqrt(b.vx * b.vx + b.vy * b.vy), lim = 2600 * u;
            if (s > lim) { b.vx *= lim / s; b.vy *= lim / s; }
            if (s < 90 * u) { b.vx = 0; b.vy = 0; }
        }
        b.va = b.vx / Math.max(8 * u, b.r) * 40;
        b.inIcon = iconAt(b.x, b.y, 0);
        balls.push(b);
        while (balls.length > 16) balls.shift();
        moving = true; rev++;
    }

    // ---- one step
    function advance(dt) {
        if (!on) return;
        dt = Math.min(0.12, dt);
        if (snowy && !bank.length) setup();
        if (wiping && inside && glass && (px !== lastX || py !== lastY)) { glass.wipe(lastX, lastY, px, py); }
        if (held) {
            var hx = px, hy = Math.min(height, py);
            trail.push({ x: hx, y: hy, t: Date.now() });
            while (trail.length > 2 && trail[trail.length - 1].t - trail[0].t > 130) trail.shift();
            var steps = Math.max(1, Math.min(12, Math.ceil(Math.abs(hx - lastX) / Math.max(4, held.r)))), got = 0;
            for (var s = 1; s <= steps; s++) got += dig(lastX + (hx - lastX) * s / steps, lastY + (hy - lastY) * s / steps, held.r * 0.92 + 3 * u);
            if (got > 0) held.r = Math.min(maxBall, Math.sqrt(held.r * held.r + Math.min(got, 2600 * u * u) * 0.55 / 3.14));
            else if (snow > 0.05 && held.r < 15 * u) held.r += 2.6 * u * snow * dt;                  // flakes land on it
            held.a += (hx - lastX) / Math.max(6 * u, held.r) * 50;
            held.x = hx; held.y = hy;
        }
        lastX = px; lastY = py;
        if (bank.length) { grow(dt); if (unsettled) settle(); }
        stepBalls(dt);
        stepBits(dt);
        rev++;
        paintWait += dt;
        if (dirty && paintWait > (unsettled || held ? 0.05 : 1.5)) { paintWait = 0; dirty = false; paint.requestPaint(); }
    }
    function grow(dt) {
        var i, n = bank.length, falling = snow > 0.05;
        var rate = maxBank * dt * (falling ? (quick ? 1 / 70 : 1 / 1500) * (0.4 + snow) : 1 / 240);
        for (i = 0; i < n; i++) {
            if (falling) { if (bank[i] < goal[i] * maxBank) bank[i] += rate * goal[i]; }
            else bank[i] = Math.max(0, bank[i] - rate);
        }
        if (!falling) for (i = 0; i < balls.length; i++) { balls[i].r -= 5 * u * dt / 60; if (balls[i].r < 3 * u) balls[i].dead = true; }
        dirty = true;
        floors(); measure();
    }
    // steep edges slump until they hold
    function settle() {
        var lim = colW * 0.85, any = false, n = bank.length;
        for (var pass = 0; pass < 6; pass++) {
            any = false;
            for (var i = 0; i < n - 1; i++) {
                if (floorY[i] !== floorY[i + 1]) continue;
                var d = bank[i] - bank[i + 1];
                if (Math.abs(d) > lim) { var m = (Math.abs(d) - lim) * 0.25 * (d > 0 ? 1 : -1); bank[i] -= m; bank[i + 1] += m; if (Math.abs(m) > 0.08) any = true; }
            }
            if (!any) break;
        }
        dirty = true;
        unsettled = any;
    }
    function stepBalls(dt) {
        var i, j, b, o, mov = false;
        for (i = 0; i < balls.length; i++) {
            b = balls[i];
            if (b.dead) continue;
            if (b.rest) {
                if (b.on) {
                    o = b.on;
                    if (o.dead || !o.rest || Math.abs(o.x - b.bx) > 2 || balls.indexOf(o) < 0) { b.rest = false; b.on = null; b.vy = 0; b.vx = (b.x - o.x) * 1.5; }
                    else b.y += (o.y - Math.sqrt(Math.max(1, Math.pow((o.r + b.r) * 0.86, 2) - Math.pow(o.x - b.x, 2))) - b.y) * Math.min(1, dt * 12);
                } else {
                    var ty = topAt(b.x) - b.r * 0.72;
                    if (ty - b.y > 6 * u) { b.rest = false; b.vy = 0; } else b.y += (ty - b.y) * Math.min(1, dt * 8);
                }
                if (b.rest) continue;
            }
            mov = true;
            var sp = Math.sqrt(b.vx * b.vx + b.vy * b.vy), n = Math.max(1, Math.min(14, Math.ceil(sp * dt / (9 * u)))), h = dt / n;
            for (var k = 0; k < n && !b.dead && !b.rest; k++) {
                b.vy += gravity * h;
                b.x += b.vx * h; b.y += b.vy * h; b.a += b.va * h;
                var v = Math.sqrt(b.vx * b.vx + b.vy * b.vy);
                // the sides of the screen
                if (b.x < b.r * 0.5 && b.vx < 0 || b.x > width - b.r * 0.5 && b.vx > 0) {
                    if (Math.abs(b.vx) > 420 * u) { burst(b, -b.vx * 0.5, b.vy); break; }
                    b.vx *= -0.3;
                }
                // desktop icons: knock their snow off
                var ic = iconAt(b.x, b.y, b.r * 0.35);
                if (ic >= 0 && ic !== b.inIcon) {
                    if (v > 260 * u) { caps.shake(ic); burst(b, -b.vx * 0.3, -Math.abs(b.vy) * 0.2); break; }
                    b.inIcon = ic;
                } else if (ic < 0) b.inIcon = -1;
                // other balls
                for (j = 0; j < balls.length; j++) {
                    o = balls[j];
                    if (o === b || o.dead || !o.rest) continue;
                    var dx = b.x - o.x, dy = b.y - o.y, R = (b.r + o.r) * 0.88;
                    if (dx * dx + dy * dy >= R * R) continue;
                    if (v > 620 * u) {
                        if (o.r < b.r * 1.5) { o.rest = false; o.on = null; o.vx = b.vx * 0.45; o.vy = -Math.abs(b.vy) * 0.25 - 80 * u; o.va = o.vx / o.r * 40; }
                        burst(b, -b.vx * 0.3, -Math.abs(b.vy) * 0.3); break;
                    }
                    if (dy < 0 && Math.abs(dx) < (b.r + o.r) * 0.55 && b.vy > 0) {     // set down on top: it sticks
                        b.x = o.x + dx * 0.45; b.vx = b.vy = b.va = 0; b.rest = true; b.on = o; b.bx = o.x;
                        break;
                    }
                    var l = Math.max(1, Math.sqrt(dx * dx + dy * dy));                // slides off the side
                    b.x = o.x + dx / l * R; b.vx += dx / l * 60 * u; b.vy *= 0.85;
                }
                if (b.dead || b.rest) break;
                // the snow bank
                if (b.y + b.r * 0.72 >= topAt(b.x)) {
                    if (b.vy > 560 * u || v > 900 * u) { burst(b, b.vx * 0.4, -Math.abs(b.vy) * 0.35); break; }
                    if (Math.abs(b.vx) > 60 * u) {                                     // rolls on and gets bigger
                        b.y = topAt(b.x) - b.r * 0.72; b.vy = 0; b.vx *= Math.exp(-2.6 * h); b.va = b.vx / b.r * 57;
                        if (b.r < maxBall && bank[col(b.x)] > 2) { bank[col(b.x)] *= 0.985; b.r += Math.abs(b.vx) * h * 0.012; dirty = true; }
                    } else { b.vx = b.vy = b.va = 0; b.rest = true; b.on = null; }
                }
                if (b.y > height + 200 * u) b.dead = true;
            }
        }
        var keep = [];
        for (i = 0; i < balls.length; i++) if (!balls[i].dead) keep.push(balls[i]);
        balls = keep;
        moving = mov;
    }
    function stepBits(dt) {
        if (!bits.length) return;
        var keep = [], drag = Math.exp(-1.6 * dt);
        for (var i = 0; i < bits.length; i++) {
            var b = bits[i];
            b.vy += gravity * 0.55 * dt; b.vx *= drag; b.vy *= drag;
            b.x += b.vx * dt; b.y += b.vy * dt; b.life -= dt * 1.25;
            if (b.life > 0 && b.y < topAt(b.x)) keep.push(b);
        }
        bits = keep;
    }
    function level(b) { var n = 0; while (b && b.on && n < 8) { b = b.on; n++; } return n; }
    function carries(b) { for (var i = 0; i < balls.length; i++) if (balls[i].on === b) return true; return false; }

    // ---------------------------------------------------------------- pictures
    Canvas {
        id: paint
        visible: play.on && play.bankMax > 0.5
        width: play.width
        height: Math.round(210 * play.u)
        y: play.height - height
        renderStrategy: Canvas.Immediate
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var B = play.bank, F = play.floorY, n = B.length, cw = play.colW, y0 = y, u = play.u;
            if (!n) return;
            var i = 0;
            while (i < n) {
                var j = i;
                while (j + 1 < n && F[j + 1] === F[i]) j++;
                var base = F[i] - y0, ledge = F[i] < play.height - 1;
                if (j - i > 3) {
                    // heights, rounded off at the ends of a panel
                    var pts = [];
                    for (var k = i; k <= j; k++) {
                        var e = ledge ? Math.min(1, (Math.min(k - i, j - k) * cw + 1) / (16 * u)) : 1;
                        pts.push({ x: k * cw, y: base - B[k] * Math.sqrt(1 - (1 - e) * (1 - e)) });
                    }
                    for (var sm = 0; sm < 3; sm++) {          // soft, wind-smoothed surface
                        var last = pts[0].y;
                        for (k = 1; k < pts.length - 1; k++) { var cur = pts[k].y; pts[k].y = (last + 2 * cur + pts[k + 1].y) / 4; last = cur; }
                    }
                    ctx.beginPath();
                    ctx.moveTo(pts[0].x, base + 2);
                    ctx.lineTo(pts[0].x, pts[0].y);
                    for (k = 1; k < pts.length; k++) ctx.quadraticCurveTo(pts[k - 1].x, pts[k - 1].y, (pts[k - 1].x + pts[k].x) / 2, (pts[k - 1].y + pts[k].y) / 2);
                    ctx.lineTo(pts[pts.length - 1].x, base + 2);
                    ctx.closePath();
                    var g = ctx.createLinearGradient(0, base - play.maxBank * 1.3, 0, base);
                    g.addColorStop(0, "#ffffff"); g.addColorStop(0.45, "#eef4fc"); g.addColorStop(1, "#b9cbe4");
                    ctx.fillStyle = g;
                    ctx.fill();
                    // slopes facing right are in shade, slopes facing left catch the light
                    ctx.save(); ctx.clip();
                    for (k = 2; k < pts.length; k += 2) {
                        var sl = (pts[k].y - pts[k - 2].y) / (2 * cw);
                        if (Math.abs(sl) < 0.03) continue;
                        ctx.fillStyle = sl > 0 ? "rgba(98,128,178," + Math.min(0.16, sl * 0.24).toFixed(3) + ")" : "rgba(255,255,255," + Math.min(0.4, -sl * 0.5).toFixed(3) + ")";
                        for (var q = 1; q <= 4; q++) {          // fades out downwards
                            ctx.beginPath(); ctx.moveTo(pts[k - 2].x, pts[k - 2].y - 2); ctx.lineTo(pts[k].x, pts[k].y - 2);
                            ctx.lineTo(pts[k].x, pts[k].y + q * 6 * u); ctx.lineTo(pts[k - 2].x, pts[k - 2].y + q * 6 * u); ctx.closePath(); ctx.fill();
                        }
                    }
                    ctx.restore();
                    // crisp lit crest and a little glitter
                    ctx.strokeStyle = "rgba(255,255,255,0.9)"; ctx.lineWidth = 1.6 * u;
                    ctx.beginPath(); ctx.moveTo(pts[0].x, pts[0].y);
                    for (k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y);
                    ctx.stroke();
                    for (k = 0; k < pts.length; k += 2) {
                        var h1 = Math.sin(k * 12.9898 + i) * 43758.5453; h1 -= Math.floor(h1);
                        var h2 = Math.sin(k * 78.233 + i) * 43758.5453; h2 -= Math.floor(h2);
                        var sy = pts[k].y + 4 * u + h1 * (base - pts[k].y);
                        if (sy < base - 2) { ctx.fillStyle = h2 > 0.6 ? "rgba(255,255,255,0.95)" : "rgba(140,165,205,0.35)"; ctx.fillRect(pts[k].x + h2 * cw * 2, sy, 1.5 * u, 1.5 * u); }
                    }
                }
                i = j + 1;
            }
        }
    }

    component Ball: Item {
        id: bl
        property var b: null
        property bool atHand: false
        readonly property real d: play.rev >= 0 && b ? b.r * 2.13 : 0
        readonly property bool happy: play.rev >= 0 && b !== null && b !== undefined && !atHand && b.rest === true && b.on !== null && !play.carries(b)
        x: play.rev, (b ? (atHand ? play.px : b.x) : 0)
        y: play.rev, (b ? (atHand ? Math.min(play.height, play.py) : b.y) : 0)
        Image {                            // soft shadow on what it rests on
            visible: bl.b !== null && bl.b !== undefined && !bl.atHand && bl.b.rest === true && !bl.b.on
            source: "tool-shadow.png"
            width: bl.d * 1.25; height: bl.d * 0.34; x: -width * 0.44; y: bl.d * 0.24
        }
        Image {
            source: "tool-snowball.png"
            width: bl.d; height: bl.d; x: -bl.d / 2; y: -bl.d / 2
            rotation: play.rev, (bl.b && !bl.b.rest ? bl.b.a : bl.b ? Math.round(bl.b.a / 360) * 360 : 0)
            smooth: true; mipmap: true
        }
        Image {                            // stacked: it's a snowman
            visible: bl.happy
            source: visible ? "tool-snowman.png" : ""
            width: bl.b ? bl.b.r * 3 : 0; height: width * 448 / 384
            x: -width / 2; y: -height * 300 / 448
            smooth: true; mipmap: true
        }
    }
    Repeater {
        model: play.balls.length
        delegate: Ball { required property int index; b: play.rev >= 0 && index < play.balls.length ? play.balls[index] : null }
    }
    Loader { active: play.held !== null; sourceComponent: Ball { b: play.held; atHand: true } }
    Repeater {
        model: play.bits.length
        delegate: Rectangle {
            required property int index
            readonly property var q: play.rev >= 0 && index < play.bits.length ? play.bits[index] : null
            width: q ? q.r * 2 : 0; height: width; radius: width / 2
            x: play.rev, (q ? q.x - width / 2 : 0); y: play.rev, (q ? q.y - height / 2 : 0)
            color: "#f6faff"; opacity: play.rev, (q ? Math.min(1, q.life * 1.6) : 0)
        }
    }
}
