// Snow that builds up on top of desktop icons, and raindrops that drip off them.
// Icon positions are found by looking through the desktop's own item tree for
// the icon grid, so they follow the icons when you move them (checked every few seconds).
import QtQuick

Item {
    id: caps

    property Item sceneRoot
    property bool snowEnabled: true
    property bool dripsEnabled: true
    property bool splashEnabled: true
    property bool showOutlines: false
    property real capOffset: 0.12       // how far down the icon the snow sits (fraction of icon height)
    property bool taskbarEnabled: true  // snow along the top of the panel (KDE: from Plasma's free screen area)
    property real taskbarLift: 0        // px; nudges the taskbar snow up (+) or down (-)
    property real depth: 0              // 0..1 accumulated snow
    property bool raining: false
    property real time: 0
    property bool paused: false

    property var rects: []
    property var ledges: []             // [{x, y, w}] top edges of panels, in this item's coordinates
    property Item containment: null
    property var grids: []
    property double lastFullScan: 0

    readonly property bool active: ((snowEnabled || taskbarEnabled) && depth > 0.01) || ((dripsEnabled || splashEnabled) && raining) || showOutlines

    Timer {
        interval: 2500; repeat: true; triggeredOnStart: true
        running: caps.active && !caps.paused && caps.visible
        onTriggered: caps.scan()
    }

    function isGrid(o) {
        return o && o.cellWidth !== undefined && o.cellHeight !== undefined
               && o.contentItem !== undefined && o.model !== undefined;
    }
    function findGrids(item, out, lvl) {
        if (!item || lvl > 40 || item === caps.sceneRoot) return;
        if (isGrid(item)) { out.push(item); return; }
        var ch = item.children;
        for (var i = 0; i < ch.length; i++) findGrids(ch[i], out, lvl + 1);
    }
    function isRealIcon(ic) {
        if (!ic.visible || ic.opacity < 0.1) return false;
        if (ic.valid !== undefined && ic.valid === false) return false;
        // the icon must sit inside a visible, opaque chain up to the grid
        for (var p = ic.parent, n = 0; p && n < 6; p = p.parent, n++)
            if (!p.visible || p.opacity < 0.1) return false;
        return true;
    }
    // Plasma 6's desktop icon item is as wide as its cell and iconSize tall, with the
    // picture centred in it; so look for the biggest "Icon" item, of any shape.
    function findIcon(item, lvl, best) {
        if (!item || lvl > 9) return best;
        var ch = item.children;
        for (var i = 0; i < ch.length; i++) {
            var c = ch[i];
            if (!c.visible) continue;
            if (String(c).indexOf("Icon") >= 0 && c.width >= 16 && c.height >= 16
                && (!best || c.height * c.width > best.height * best.width)) best = c;
            best = findIcon(c, lvl + 1, best);
        }
        return best;
    }
    // the desktop containment knows exactly which parts of the screen panels cover
    function findContainment() {
        for (var p = caps.parent, n = 0; p && n < 12; p = p.parent, n++)
            if (p.availableScreenRegion !== undefined) return p;
        return findRegionItem(caps.Window.contentItem, 0);
    }
    function findRegionItem(item, lvl) {
        if (!item || lvl > 12 || item === caps.sceneRoot) return null;
        if (item.availableScreenRegion !== undefined) return item;
        var ch = item.children;
        for (var i = 0; i < ch.length; i++) { var r = findRegionItem(ch[i], lvl + 1); if (r) return r; }
        return null;
    }
    // Top edges of bottom panels: for each column of the screen, the lowest free pixel.
    // Works for full-width, floating and "fit content" panels; auto-hidden panels reserve
    // no space, so they get no snow.
    function computeLedges() {
        if (!taskbarEnabled || !containment) return [];
        var reg = containment.availableScreenRegion;
        if (!reg || reg.length === undefined || reg.length === 0) return [];
        var o = containment.mapToItem(caps, 0, 0);
        var rs = [];
        for (var i = 0; i < reg.length; i++) {
            var r = reg[i];
            if (r && r.width > 0 && r.height > 0) rs.push({ x: r.x + o.x, y: r.y + o.y, w: r.width, h: r.height });
        }
        if (rs.length === 0) return [];
        var H = caps.height, W = caps.width, step = 4, out = [], cur = null;
        for (var x = 2; x < W; x += step) {
            var bottom = -1;
            for (var k = 0; k < rs.length; k++)
                if (x >= rs[k].x && x < rs[k].x + rs[k].w) bottom = Math.max(bottom, rs[k].y + rs[k].h);
            var ok = bottom > H * 0.5 && bottom < H - 6;    // something below this column = a panel
            if (ok && cur && Math.abs(cur.y - bottom) <= 2) { cur.w = x + step - cur.x; continue; }
            if (cur && cur.w >= 40) out.push(cur);
            cur = ok ? { x: x - 2, y: bottom, w: step } : null;
        }
        if (cur && cur.w >= 40) out.push(cur);
        return out;
    }
    function scan() {
        var root = caps.Window.contentItem;
        if (!root) return;
        var t = Date.now();
        if (grids.length === 0 || t - lastFullScan > 30000) {
            var g = [];
            findGrids(root, g, 0);
            grids = g;
            containment = findContainment();
            lastFullScan = t;
        }
        var list = [];
        for (var k = 0; k < grids.length && list.length < 40; k++) {
            var grid = grids[k];
            if (!grid || !grid.visible || !grid.contentItem) continue;
            var kids = grid.contentItem.children;
            for (var i = 0; i < kids.length; i++) {
                var d = kids[i];
                if (!d.visible || d.width < 16 || d.height < 16 || d.opacity < 0.5) continue;
                // Plasma fills free grid spots with placeholder cells and marks them "blank"
                if (d.blank === true) continue;
                var ic = findIcon(d, 0, null);
                if (!ic || !isRealIcon(ic)) continue;
                var r = ic.mapToItem(caps, 0, 0, ic.width, ic.height);
                // the picture is a square, centred in the icon item
                var side = Math.min(r.width, r.height);
                var x = r.x + (r.width - side) / 2;
                if (x + side < 0 || r.y + side < 0 || x > width || r.y > height) continue;
                list.push({ x: Math.round(x), y: Math.round(r.y), w: Math.round(side), h: Math.round(side) });
                if (list.length >= 40) break;   // safety cap: effects for at most 40 icons
            }
        }
        if (JSON.stringify(list) !== JSON.stringify(rects)) rects = list;
        var l = computeLedges();
        if (JSON.stringify(l) !== JSON.stringify(ledges)) ledges = l;
    }
    onTaskbarEnabledChanged: scan()
    // forget everything and look for icons and panels again
    function refresh() {
        grids = []; rects = []; ledges = []; containment = null; lastFullScan = 0;
        scan();
    }

    // A clear water drop: tinted body, dark refracting edge, light caught at the bottom, sharp highlight.
    function paintDrop(ctx, W, H) {
        ctx.reset();
        var r = W / 2 - 0.5, cx = W / 2, cy = H - r - 0.5;
        // a bulb hanging from a short neck that's attached along the edge above
        ctx.beginPath();
        ctx.moveTo(cx - r * 0.7, 0);
        ctx.bezierCurveTo(cx - r * 0.5, H * 0.06, cx - r * 0.5, cy - r * 0.95, cx - r * 0.66, cy - r * 0.75);
        ctx.arc(cx, cy, r, Math.PI + 0.85, -0.85 + Math.PI * 2, true);
        ctx.bezierCurveTo(cx + r * 0.5, cy - r * 0.95, cx + r * 0.5, H * 0.06, cx + r * 0.7, 0);
        ctx.closePath();
        // clear water, with only the round bulb darkening towards its sides
        ctx.fillStyle = "rgba(190,210,235,0.16)";
        ctx.fill();
        ctx.lineWidth = 0.6;
        ctx.strokeStyle = "rgba(10,20,35,0.22)";
        ctx.stroke();
        ctx.save();
        ctx.clip();
        var g = ctx.createRadialGradient(cx - r * 0.1, cy - r * 0.45, r * 0.3, cx, cy - r * 0.45, r * 1.42);
        g.addColorStop(0.0, "rgba(0,0,0,0)");
        g.addColorStop(0.7, "rgba(20,30,50,0.06)");
        g.addColorStop(1.0, "rgba(20,30,50,0.45)");
        ctx.fillStyle = g;
        ctx.beginPath();
        ctx.rect(0, 0, W, H);
        ctx.fill();
        ctx.restore();
        // light gathered just inside the lower edge, fading at both ends
        var c = ctx.createLinearGradient(cx - r, 0, cx + r, 0);
        c.addColorStop(0.0, "rgba(235,245,255,0)");
        c.addColorStop(0.55, "rgba(235,245,255,0.45)");
        c.addColorStop(1.0, "rgba(235,245,255,0)");
        ctx.beginPath();
        ctx.arc(cx, cy, r * 0.78, Math.PI * 0.18, Math.PI * 0.72, false);
        ctx.lineWidth = Math.max(0.7, r * 0.16);
        ctx.strokeStyle = c;
        ctx.stroke();
        // small sharp highlight
        ctx.beginPath();
        ctx.ellipse(cx - r * 0.5, cy - r * 0.55, r * 0.22, r * 0.3);   // bounding box
        ctx.fillStyle = "rgba(255,255,255,0.85)";
        ctx.fill();
    }

    // Natural snow outline: one smooth drift whose top rises and falls (broad waves plus
    // small clumps), tapers off at the ends, and sags over the front edge in a few places.
    function snowPath(ctx, W, base, hh, seed, overhang) {
        function hsh(i) { var v = Math.sin(seed * 91.7 + i * 12.9898) * 43758.5453; return v - Math.floor(v); }
        function noise(x) { var i = Math.floor(x), f = x - i; f = f * f * (3 - 2 * f); return hsh(i) * (1 - f) + hsh(i + 1) * f; }
        var x0 = overhang, x1 = W - overhang, L = x1 - x0;
        var broad = Math.max(hh * 6, Math.min(90, L * 0.35));
        var n = Math.max(10, Math.round(L / 3));
        var pts = [];
        for (var i = 0; i <= n; i++) {
            var f = i / n, x = x0 + f * L;
            var end = Math.min(1, Math.min(x - x0, x1 - x) / Math.max(2, hh * 1.4));
            var taper = Math.sqrt(Math.max(0, 1 - (1 - end) * (1 - end)));   // round ends
            var top = 0.5 + 0.42 * noise(x / broad + 3) + 0.16 * noise(x / Math.max(3, hh * 0.9) + 11) - 0.08;
            pts.push({ x: x, y: base - hh * taper * top });
        }
        ctx.beginPath();
        ctx.moveTo(pts[0].x, base);
        ctx.lineTo(pts[0].x, pts[0].y);
        for (var k = 1; k < pts.length; k++) {
            var mx = (pts[k - 1].x + pts[k].x) / 2, my = (pts[k - 1].y + pts[k].y) / 2;
            ctx.quadraticCurveTo(pts[k - 1].x, pts[k - 1].y, mx, my);
        }
        ctx.lineTo(pts[pts.length - 1].x, base);
        // underside: a few soft lumps sagging over the edge
        var drops = [], nd = 1 + Math.floor(L / Math.max(18, hh * 14)) + Math.floor(hsh(50) * 2);
        for (var j = 0; j < nd; j++)
            drops.push({ c: x0 + hh + hsh(60 + j) * Math.max(1, L - 2 * hh), w: hh * (0.7 + 0.9 * hsh(80 + j)), d: hh * (0.12 + 0.22 * hsh(70 + j)) });
        for (var q = n; q >= 0; q -= 1) {
            var xx = x0 + q / n * L, sag = 0;
            for (var m = 0; m < drops.length; m++) {
                var t = (xx - drops[m].c) / drops[m].w;
                if (Math.abs(t) < 1) sag = Math.max(sag, drops[m].d * Math.sqrt(1 - t * t));
            }
            ctx.lineTo(xx, base + sag);
        }
        ctx.closePath();
    }
    function paintSnow(ctx, W, H, base, hh, seed, overhang) {
        ctx.reset();
        if (hh < 0.5) return;
        snowPath(ctx, W, base, hh, seed, overhang);
        var g = ctx.createLinearGradient(0, base - hh * 1.6, 0, base + hh * 0.4);
        g.addColorStop(0.0, "#ffffff");
        g.addColorStop(0.55, "#f3f6fb");
        g.addColorStop(1.0, "#cdd8ea");
        ctx.fillStyle = g;
        ctx.shadowColor = "rgba(20,30,50,0.32)";
        ctx.shadowBlur = Math.max(2, hh * 0.35);
        ctx.shadowOffsetY = Math.max(1, hh * 0.08);
        ctx.fill();
        ctx.shadowColor = "transparent";
        // powdery sparkle
        function rnd(i) { var v = Math.sin(seed * 51.3 + i * 78.233) * 43758.5453; return v - Math.floor(v); }
        ctx.fillStyle = "rgba(255,255,255,0.95)";
        var sp = Math.round(W / 9);
        for (var i = 0; i < sp; i++) {
            var x = overhang + rnd(i) * (W - 2 * overhang);
            var y = base - hh * (0.3 + 0.9 * rnd(i + 99));
            ctx.fillRect(x, y, 1, 1);
        }
    }

    Repeater {
        model: caps.active ? caps.rects : []
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
            readonly property real seed: ((index * 7919) % 1000) / 1000

            Rectangle {
                visible: caps.showOutlines
                anchors.fill: parent
                color: "transparent"; border.color: "#00e5ff"; border.width: 1
            }

            // snow cap: soft and low, sitting on the top edge of the icon
            Canvas {
                id: cap
                visible: caps.snowEnabled && caps.depth > 0.01
                opacity: Math.min(1, caps.depth / 0.15)   // thin snow fades out instead of looking like a line
                width: cell.width * 1.12
                height: cell.width * 0.65
                x: -cell.width * 0.06
                y: cell.height * caps.capOffset - height * 0.75
                property real d: Math.round(caps.depth * 30) / 30
                onDChanged: requestPaint()
                onWidthChanged: requestPaint()
                renderStrategy: Canvas.Immediate
                onPaint: caps.paintSnow(getContext("2d"), width, height, height * 0.75,
                                        cell.width * 0.34 * Math.max(0.15, d), cell.seed + 1, cell.width * 0.04)
            }

            // raindrops bouncing off the top of the icon (driven by the scene clock)
            Repeater {
                model: caps.splashEnabled && caps.raining ? 4 : 0
                delegate: Item {
                    id: sp
                    required property int index
                    readonly property real h1: ((cell.index * 31 + index * 17) % 97) / 97
                    readonly property real h2: ((cell.index * 13 + index * 41) % 89) / 89
                    readonly property real period: 1.1 + h1 * 1.4
                    readonly property real life: ((caps.time + h2 * 7) % period)
                    readonly property real t: Math.min(life, 0.6)
                    readonly property real sx: cell.width * (0.15 + 0.7 * h2)
                    readonly property real sy: cell.height * caps.capOffset * 0.6
                    visible: life < 0.6
                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            readonly property real vx: (((sp.index * 7 + index * 11 + cell.index * 5) % 13) / 13 - 0.5) * 70
                            readonly property real vy: 95 + (((sp.index * 3 + index * 19) % 7) / 7) * 60
                            width: 3 + index * 0.8; height: width; radius: width / 2
                            x: sp.sx + vx * sp.t - width / 2
                            y: sp.sy - (vy * sp.t - 260 * sp.t * sp.t) - height
                            color: "#dbe8ff"
                            opacity: 0.9 * (1 - sp.t / 0.6)
                        }
                    }
                }
            }

            // raindrop that swells under the icon, stretches and falls (driven by the scene clock).
            // The teardrop is painted once; growing and stretching are just transforms.
            Item {
                id: drip
                readonly property real period: 4.5 + cell.seed * 5
                readonly property real ph: (caps.time + cell.seed * 13) % period
                readonly property real grow: Math.min(1, ph / 2.2)
                readonly property real fall: Math.max(0, (ph - 2.2) / 0.45)
                readonly property real size: Math.max(5, cell.width * 0.1)
                visible: caps.dripsEnabled && caps.raining && fall < 1
                width: size; height: size * 1.22
                x: cell.width * (0.3 + cell.seed * 0.4) - width / 2
                y: cell.height * 0.97 + fall * fall * cell.height * 1.2
                opacity: 1 - fall * fall
                transform: Scale {
                    origin.x: drip.width / 2; origin.y: 0
                    xScale: (0.35 + 0.65 * drip.grow) * (1 - 0.15 * drip.fall)
                    yScale: (0.3 + 0.7 * drip.grow) * (1 + 0.5 * drip.fall)   // stretches as it lets go
                }
                Canvas {
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onPaint: caps.paintDrop(getContext("2d"), width, height)
                }
            }
        }
    }

    // snow along the top edge of the taskbar / panels
    Repeater {
        model: caps.taskbarEnabled && caps.depth > 0.01 ? caps.ledges : []
        delegate: Canvas {
            required property var modelData
            required property int index
            readonly property real pile: Math.max(4, Math.min(16, caps.height * 0.014)) * Math.max(0.2, caps.depth)
            x: modelData.x - 4
            width: modelData.w + 8
            height: 40
            y: modelData.y - caps.taskbarLift - height * 0.72
            opacity: Math.min(1, caps.depth / 0.15)
            property real d: Math.round(caps.depth * 30) / 30
            onDChanged: requestPaint()
            onWidthChanged: requestPaint()
            renderStrategy: Canvas.Immediate
            onPaint: caps.paintSnow(getContext("2d"), width, height, height * 0.72, Math.max(2, pile), index + 7.3, 2)
        }
    }
}
