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
    property real depth: 0              // 0..1 accumulated snow
    property bool raining: false
    property real time: 0
    property bool paused: false

    property var rects: []
    property var grids: []
    property double lastFullScan: 0

    readonly property bool active: (snowEnabled && depth > 0.01) || ((dripsEnabled || splashEnabled) && raining) || showOutlines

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
        // Kirigami.Icon: an empty source (or one that failed to load) means a blank cell
        if (ic.source !== undefined && (ic.source === null || String(ic.source) === "")) return false;
        if (ic.valid !== undefined && ic.valid === false) return false;
        // the icon must sit inside a visible, opaque chain up to the grid
        for (var p = ic.parent, n = 0; p && n < 6; p = p.parent, n++)
            if (!p.visible || p.opacity < 0.1) return false;
        return true;
    }
    function findIcon(item, lvl, best) {
        if (!item || lvl > 8) return best;
        var ch = item.children;
        for (var i = 0; i < ch.length; i++) {
            var c = ch[i];
            if (!c.visible) continue;
            if (String(c).indexOf("Icon") >= 0 && c.width >= 16 && Math.abs(c.width - c.height) <= 2
                && (!best || c.width > best.width)) best = c;
            best = findIcon(c, lvl + 1, best);
        }
        return best;
    }
    function scan() {
        var root = caps.Window.contentItem;
        if (!root) return;
        var t = Date.now();
        if (grids.length === 0 || t - lastFullScan > 30000) {
            var g = [];
            findGrids(root, g, 0);
            grids = g;
            lastFullScan = t;
        }
        var list = [];
        for (var k = 0; k < grids.length; k++) {
            var grid = grids[k];
            if (!grid || !grid.visible || !grid.contentItem) continue;
            var kids = grid.contentItem.children;
            for (var i = 0; i < kids.length; i++) {
                var d = kids[i];
                if (!d.visible || d.width < 16 || d.height < 16 || d.opacity < 0.5) continue;
                // Plasma fills free grid spots with empty placeholder cells: only real icons count
                var ic = findIcon(d, 0, null);
                if (!ic || !isRealIcon(ic)) continue;
                var r = ic.mapToItem(caps, 0, 0, ic.width, ic.height);
                if (r.x + r.width < 0 || r.y + r.height < 0 || r.x > width || r.y > height) continue;
                list.push({ x: Math.round(r.x), y: Math.round(r.y), w: Math.round(r.width), h: Math.round(r.height) });
                if (list.length >= 40) break;   // safety cap: effects for at most 40 icons
            }
        }
        if (JSON.stringify(list) !== JSON.stringify(rects)) rects = list;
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

            // snow cap
            Canvas {
                id: cap
                visible: caps.snowEnabled && caps.depth > 0.01
                opacity: Math.min(1, caps.depth / 0.2)   // thin snow fades out instead of looking like a line
                width: cell.width * 1.14
                height: cell.width * 0.42
                x: -cell.width * 0.07
                y: cell.height * caps.capOffset - height
                property real drawn: -1
                property real d: Math.round(caps.depth * 40) / 40
                onDChanged: requestPaint()
                onWidthChanged: requestPaint()
                renderStrategy: Canvas.Immediate
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.reset();
                    var W = width, H = height, dd = Math.max(0.05, d);
                    var hh = H * dd, top = H - hh, s = cell.seed;
                    ctx.beginPath();
                    ctx.moveTo(W * 0.03, H);
                    ctx.bezierCurveTo(-W * 0.01, H - hh * 0.4, W * 0.08, top + hh * 0.15, W * (0.22 + s * 0.06), top + hh * 0.08);
                    ctx.bezierCurveTo(W * 0.36, top - hh * 0.06, W * 0.46, top + hh * (0.12 + s * 0.1), W * 0.6, top + hh * 0.03);
                    ctx.bezierCurveTo(W * 0.74, top - hh * 0.05, W * 0.9, top + hh * 0.1, W * 0.95, top + hh * 0.45);
                    ctx.bezierCurveTo(W * 1.0, top + hh * 0.7, W * 0.99, H - hh * 0.1, W * 0.97, H);
                    ctx.closePath();
                    var g = ctx.createLinearGradient(0, top, 0, H);
                    g.addColorStop(0.0, "#ffffff");
                    g.addColorStop(0.55, "#f1f5fb");
                    g.addColorStop(1.0, "#c9d4e6");
                    ctx.fillStyle = g;
                    ctx.shadowColor = "rgba(20,30,50,0.35)";
                    ctx.shadowBlur = 4;
                    ctx.shadowOffsetY = 1;
                    ctx.fill();
                    ctx.shadowColor = "transparent";
                    ctx.strokeStyle = "rgba(255,255,255,0.9)";
                    ctx.lineWidth = 1;
                    ctx.stroke();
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

            // raindrop that swells under the icon and falls (driven by the scene clock, no extra animations)
            Rectangle {
                id: drip
                readonly property real period: 4.5 + cell.seed * 5
                readonly property real ph: (caps.time + cell.seed * 13) % period
                readonly property real grow: Math.min(1, ph / 2.2)
                readonly property real fall: Math.max(0, (ph - 2.2) / 0.45)
                visible: caps.dripsEnabled && caps.raining && fall < 1
                width: Math.max(3, cell.width * 0.075) * (0.5 + 0.5 * grow)
                height: width * (1.15 + fall * 0.6)
                radius: width / 2
                x: cell.width * (0.3 + cell.seed * 0.4) - width / 2
                y: cell.height * 0.92 + fall * fall * cell.height * 1.2
                opacity: 0.75 * (1 - fall)
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#e8f3ff" }
                    GradientStop { position: 0.6; color: "#8fb3d9" }
                    GradientStop { position: 1.0; color: "#ffffff" }
                }
            }
        }
    }
}
