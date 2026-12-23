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
    property bool forceScan: false      // Interactive Mode needs the icons and panels even without weather
    property bool ledgeSnow: true       // false: Interactive Mode draws the snow on the panel itself
    property bool physicsEnabled: true  // clumps fall off deep snow; moving an icon shakes its snow off

    // remembered per icon (by file name): where it was, and when its snow was shaken off
    property var iconState: ({})
    property bool firstScan: true

    property var rects: []
    property var ledges: []             // [{x, y, w}] top edges of panels, in this item's coordinates
    property Item containment: null
    property var grids: []
    property double lastFullScan: 0

    readonly property bool active: ((snowEnabled || taskbarEnabled) && depth > 0.01) || ((dripsEnabled || splashEnabled) && raining) || showOutlines || forceScan

    Timer {
        interval: 700; repeat: true; triggeredOnStart: true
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
        if (!(taskbarEnabled || forceScan) || !containment) return [];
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
        var list = [], newState = {};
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
                var e = { x: Math.round(x), y: Math.round(r.y), w: Math.round(side), h: Math.round(side), shedAt: -1, ox: 0, oy: 0 };
                // Plasma 6 delegates carry the file name, so an icon is recognised after it's moved
                var key = k + ":" + (d.display !== undefined && String(d.display) !== "" ? String(d.display) : "#" + i);
                var prev = caps.iconState[key];
                if (prev) {
                    e.shedAt = prev.shedAt; e.ox = prev.ox; e.oy = prev.oy;
                    if (Math.abs(prev.x - e.x) + Math.abs(prev.y - e.y) > 6 && caps.depth > 0.05) {
                        // dragged somewhere else: its snow falls off where it was, and regrows here
                        e.shedAt = caps.time; e.ox = prev.x; e.oy = prev.y;
                    }
                } else if (!caps.firstScan && caps.depth > 0.05) {
                    e.shedAt = caps.time; e.ox = e.x; e.oy = e.y;      // a new icon starts bare
                    e.fresh = true;
                }
                newState[key] = e;
                list.push(e);
                if (list.length >= 40) break;   // safety cap: effects for at most 40 icons
            }
        }
        caps.iconState = newState;
        caps.firstScan = false;
        if (JSON.stringify(list) !== JSON.stringify(rects)) rects = list;
        var l = computeLedges();
        if (JSON.stringify(l) !== JSON.stringify(ledges)) ledges = l;
    }
    onTaskbarEnabledChanged: scan()
    // ---- Is there something of the desktop's own here: an icon (or its label), a widget, or
    // is it being edited? Looked up at the moment of the press, so it's never out of date.
    function desktopItemAt(x, y) {
        if (!containment) containment = findContainment();
        if (grids.length === 0) { var g = []; findGrids(caps.Window.contentItem, g, 0); grids = g; }
        for (var k = 0; k < grids.length; k++) {
            var grid = grids[k];
            if (!grid || !grid.visible || !grid.contentItem) continue;
            var kids = grid.contentItem.children;
            for (var i = 0; i < kids.length; i++) {
                var d = kids[i];
                if (!d.visible || d.width < 16 || d.blank === true) continue;
                if ((d.display === undefined || String(d.display) === "") && !findIcon(d, 0, null)) continue;
                var r = d.mapToItem(caps, 0, 0, d.width, d.height);
                if (x >= r.x && x < r.x + r.width && y >= r.y && y < r.y + r.height) return true;
            }
        }
        return containment ? widgetAt(containment, x, y, 0) : false;
    }
    function widgetAt(item, x, y, lvl) {
        var ch = item.children;
        for (var i = 0; i < ch.length; i++) {
            var c = ch[i];
            if (!c.visible || c === caps.sceneRoot) continue;
            if (c.editMode === true) return true;                        // desktop or widget in edit mode
            if (c.applet !== undefined && c.editMode !== undefined) {    // a widget's container
                var r = c.mapToItem(caps, 0, 0, c.width, c.height);
                if (x >= r.x && x < r.x + r.width && y >= r.y && y < r.y + r.height) return true;
            } else if (lvl < 7 && !isGrid(c) && widgetAt(c, x, y, lvl + 1)) return true;
        }
        return false;
    }
    // ---- Interactive Mode: how much snow is on icon i, take it in your hand, or knock it off
    function capDepthOf(i) {
        var r = rects[i];
        return !r ? 0 : depth * (r.shedAt < 0 || time < r.shedAt ? 1 : Math.min(1, (time - r.shedAt) / 90));
    }
    function clearCap(i, gone) {
        var r = rects[i];
        if (!r) return;
        r.shedAt = time; r.ox = r.x; r.oy = r.y; r.fresh = gone;
        // the next scan reads iconState, so it has to know too
        for (var k in iconState) { var e = iconState[k]; if (e.x === r.x && e.y === r.y) { e.shedAt = time; e.ox = r.x; e.oy = r.y; } }
        rects = rects.slice();
    }
    function takeSnow(i) { clearCap(i, true); }
    function shake(i) { if (capDepthOf(i) > 0.12) clearCap(i, false); }
    // forget everything and look for icons and panels again
    function refresh() {
        grids = []; rects = []; ledges = []; containment = null; lastFullScan = 0;
        iconState = ({}); firstScan = true;
        scan();
    }

    // The first surface below a point (caps coordinates): the top of an icon (or its snow),
    // the snow on the taskbar, or the bottom of the screen.
    function landingY(gx, gy) {
        var best = caps.height - 2;
        for (var i = 0; i < rects.length; i++) {
            var r = rects[i];
            var top = r.y + r.h * capOffset * 0.6;
            if (gx >= r.x && gx <= r.x + r.w && top > gy + 1 && top < best) best = top;
        }
        if (taskbarEnabled)
            for (var j = 0; j < ledges.length; j++) {
                var l = ledges[j], ly = l.y - taskbarLift;
                if (gx >= l.x && gx <= l.x + l.w && ly > gy + 1 && ly < best) best = ly;
            }
        return best;
    }
    // time to fall from y0 to y1 starting with vertical speed v0 under gravity g
    function fallTime(y0, y1, v0, g) {
        var d = Math.max(0, y1 - y0);
        return (-v0 + Math.sqrt(v0 * v0 + 2 * g * d)) / g;
    }
    readonly property real gravity: Math.max(700, height * 1.6)

    // a lump of snow: a few overlapping soft balls, painted once
    function paintClump(ctx, W, seed) {
        ctx.reset();
        function rnd(i) { var v = Math.sin(seed * 71.3 + i * 19.19) * 43758.5453; return v - Math.floor(v); }
        ctx.beginPath();
        var n = 4;
        for (var i = 0; i < n; i++) {
            var a = i / n * Math.PI * 2 + rnd(i);
            var rr = W * (0.22 + 0.1 * rnd(i + 9));
            var cx = W / 2 + Math.cos(a) * W * 0.16, cy = W / 2 + Math.sin(a) * W * 0.14;
            ctx.moveTo(cx + rr, cy);
            ctx.arc(cx, cy, rr, 0, Math.PI * 2, false);
        }
        var g = ctx.createRadialGradient(W * 0.4, W * 0.35, W * 0.05, W / 2, W / 2, W * 0.5);
        g.addColorStop(0.0, "#ffffff");
        g.addColorStop(0.7, "#eef3fa");
        g.addColorStop(1.0, "#c9d5e8");
        ctx.fillStyle = g;
        ctx.shadowColor = "rgba(20,30,50,0.3)";
        ctx.shadowBlur = Math.max(1, W * 0.12);
        ctx.fill();
    }

    // A clump of snow falling under gravity from (sx, sy) at time t0, tumbling, then bursting
    // into powder where it lands. Everything is worked out from the scene clock: no timers.
    component Clump: Item {
        id: cl
        property real t0: 0
        property real sx: 0
        property real sy: 0
        property real vx: 0
        property real vy: 0
        property real size: 8
        property real spin: 1
        property real seed: 0
        property real gx: 0               // where this clump's coordinates start, in caps coordinates
        property real gy: 0
        readonly property real landY: caps.landingY(gx + sx, gy + sy) - gy
        readonly property real tLand: caps.fallTime(sy, landY, vy, caps.gravity)
        readonly property real t: caps.time - t0
        readonly property bool flying: t >= 0 && t < tLand
        readonly property real tt: Math.min(Math.max(t, 0), tLand)
        readonly property real px: sx + vx * tt
        readonly property real py: sy + vy * tt + 0.5 * caps.gravity * tt * tt
        visible: t >= 0 && t < tLand + 0.55
        Canvas {
            visible: cl.flying
            width: cl.size; height: cl.size
            x: cl.px - width / 2; y: cl.py - height / 2
            rotation: cl.spin * cl.tt * 260
            onWidthChanged: requestPaint()
            onPaint: caps.paintClump(getContext("2d"), width, cl.seed)
        }
        // powder puff where it hit
        Repeater {
            model: cl.visible && cl.t >= cl.tLand ? 6 : 0
            delegate: Rectangle {
                required property int index
                readonly property real k: Math.max(0, cl.t - cl.tLand) / 0.55
                readonly property real ang: Math.PI * (1.05 + index / 5 * 0.9)
                readonly property real dist: cl.size * (0.5 + 1.1 * Math.sqrt(k)) * (0.7 + 0.3 * ((index * 37) % 10) / 10)
                width: Math.max(2, cl.size * (0.22 + 0.12 * (index % 3))) * (1 + k * 0.6)
                height: width; radius: width / 2
                x: cl.px + Math.cos(ang) * dist - width / 2
                y: cl.landY + Math.sin(ang) * dist * 0.6 + k * k * cl.size * 0.4 - height / 2
                color: "#f4f8ff"
                opacity: 0.85 * (1 - k)
            }
        }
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
            // snow regrows from nothing after being shaken off (about a minute and a half)
            readonly property real shedAt: modelData.shedAt
            readonly property real regrow: shedAt < 0 || caps.time < shedAt ? 1 : Math.min(1, (caps.time - shedAt) / 90)
            readonly property real capDepth: caps.depth * regrow

            Rectangle {
                visible: caps.showOutlines
                anchors.fill: parent
                color: "transparent"; border.color: "#00e5ff"; border.width: 1
            }

            // snow cap: soft and low, sitting on the top edge of the icon
            Canvas {
                id: cap
                visible: caps.snowEnabled && cell.capDepth > 0.01
                opacity: Math.min(1, cell.capDepth / 0.06)   // the first dusting fades in
                width: cell.width * 1.12
                height: cell.width * 0.65
                x: -cell.width * 0.06
                y: cell.height * caps.capOffset - height * 0.75
                property real d: Math.round(cell.capDepth * 30) / 30
                onDChanged: requestPaint()
                onWidthChanged: requestPaint()
                renderStrategy: Canvas.Immediate
                onPaint: caps.paintSnow(getContext("2d"), width, height, height * 0.75,
                                        cell.width * (0.1 + 0.3 * d), cell.seed + 1, cell.width * 0.04)
            }

            // the icon was dragged away: its snow tumbles off where it used to be
            Loader {
                active: caps.physicsEnabled && caps.snowEnabled && cell.shedAt >= 0 && !modelData.fresh
                        && caps.time >= cell.shedAt && caps.time - cell.shedAt < 3 && cell.shedAt >= 0
                sourceComponent: Item {
                    x: modelData.ox - cell.x; y: modelData.oy - cell.y
                    width: cell.width; height: cell.height
                    Repeater {
                        model: 6
                        delegate: Clump {
                            required property int index
                            readonly property real r1: ((index * 53 + cell.index * 17) % 97) / 97
                            readonly property real r2: ((index * 29 + cell.index * 41) % 89) / 89
                            gx: modelData.ox; gy: modelData.oy
                            t0: cell.shedAt + index * 0.03
                            sx: cell.width * (0.08 + 0.84 * index / 5)
                            sy: cell.height * caps.capOffset - cell.width * 0.06
                            vx: (r1 - 0.5) * 140
                            vy: -40 - 110 * r2
                            size: cell.width * (0.16 + 0.14 * r2) * Math.sqrt(Math.max(0.2, caps.depth))
                            spin: r1 < 0.5 ? -1 : 1
                            seed: r1 * 10
                        }
                    }
                }
            }

            // deep snow: now and then a clump breaks off the overhanging edge and falls
            Loader {
                id: slide
                readonly property real period: 16 + cell.seed * 26
                readonly property real phase: caps.time + cell.seed * 57
                readonly property int n: Math.floor(phase / period)
                readonly property int side: (n + Math.round(cell.seed * 10)) % 2
                active: caps.physicsEnabled && caps.snowEnabled && cell.capDepth > 0.5
                sourceComponent: Item {
                    width: cell.width; height: cell.height
                    Repeater {
                        model: 3
                        delegate: Clump {
                            required property int index
                            readonly property real dir: slide.side === 1 ? 1 : -1
                            gx: cell.x; gy: cell.y
                            t0: slide.n * slide.period - cell.seed * 57 + index * 0.12
                            sx: slide.side === 1 ? cell.width * (1.01 - index * 0.04) : cell.width * (-0.01 + index * 0.04)
                            sy: cell.height * caps.capOffset - cell.width * 0.05
                            vx: dir * (18 + index * 14)
                            vy: -10
                            size: cell.width * (index === 0 ? 0.17 : 0.08) * Math.sqrt(cell.capDepth)
                            spin: dir
                            seed: slide.n + index
                        }
                    }
                }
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

            // raindrop: swells and wobbles under the icon, lets go, speeds up under gravity
            // (stretching as it goes), and splashes on whatever is below it.
            Item {
                id: drip
                readonly property real size: Math.max(6, cell.width * 0.13)
                readonly property real dx: cell.width * (0.3 + cell.seed * 0.4)
                readonly property real y0: cell.height * 0.97
                readonly property real landY: caps.landingY(cell.x + dx, cell.y + y0 + size) - cell.y
                readonly property real tLand: caps.fallTime(y0, landY, 0, caps.gravity)
                readonly property real hang: 2.0 + cell.seed * 1.6
                readonly property real period: hang + tLand + 0.6 + cell.seed * 2.5
                readonly property real ph: (caps.time + cell.seed * 13) % period
                readonly property real grow: Math.min(1, ph / hang)
                readonly property real tf: Math.max(0, ph - hang)
                readonly property bool hanging: ph < hang
                readonly property bool falling: tf > 0 && tf < tLand
                readonly property real wob: hanging ? 0.09 * Math.sin(ph * 12.0) * grow * (0.4 + 0.6 * grow) : 0
                readonly property real speed: caps.gravity * tf
                readonly property real stretch: falling ? Math.min(0.9, speed / 900) : 0
                visible: caps.dripsEnabled && caps.raining && (hanging || falling)
                width: size; height: size * 1.22
                x: dx - width / 2
                y: y0 + (falling ? 0.5 * caps.gravity * tf * tf : 0)
                transform: Scale {
                    origin.x: drip.width / 2; origin.y: 0
                    xScale: drip.hanging ? (0.35 + 0.65 * drip.grow) * (1 - drip.wob * 0.6) : 1 / Math.sqrt(1 + drip.stretch)
                    yScale: drip.hanging ? (0.3 + 0.7 * drip.grow) * (1 + drip.wob) : 1 + drip.stretch
                }
                Canvas {
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onPaint: caps.paintDrop(getContext("2d"), width, height)
                }
            }
            // ... and its splash
            Item {
                id: splash
                readonly property real k: (drip.tf - drip.tLand) / 0.5
                visible: caps.dripsEnabled && caps.raining && k >= 0 && k < 1
                x: drip.dx; y: drip.landY
                Rectangle {          // the drop flattening out
                    width: drip.size * (1 + 2.2 * Math.sqrt(Math.max(0, splash.k))); height: width * 0.28
                    radius: height / 2
                    x: -width / 2; y: -height / 2
                    color: "transparent"; border.color: "#d8e6f7"; border.width: 1
                    opacity: 0.7 * (1 - splash.k)
                }
                Repeater {
                    model: splash.visible ? 5 : 0
                    delegate: Rectangle {
                        required property int index
                        readonly property real r1: ((index * 31 + cell.index * 7) % 23) / 23
                        readonly property real vx: (index - 2) * 32 + (r1 - 0.5) * 30
                        readonly property real vy: -(90 + 80 * r1)
                        readonly property real t: Math.max(0, splash.k) * 0.5
                        width: 2 + (index % 2); height: width; radius: width / 2
                        x: vx * t - width / 2
                        y: vy * t + 0.5 * caps.gravity * t * t - height / 2
                        color: "#e4eefb"
                        opacity: 0.9 * (1 - splash.k)
                    }
                }
            }
        }
    }

    // snow along the top edge of the taskbar / panels
    Repeater {
        model: caps.taskbarEnabled && caps.ledgeSnow && caps.depth > 0.01 ? caps.ledges : []
        delegate: Canvas {
            required property var modelData
            required property int index
            readonly property real pile: Math.max(4, Math.min(16, caps.height * 0.014)) * (0.3 + 0.7 * caps.depth)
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
