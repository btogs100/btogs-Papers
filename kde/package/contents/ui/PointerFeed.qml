// KDE: lets interactive wallpapers follow the pointer over the desktop.
// A transparent layer goes on top of Plasma's desktop with *passive* handlers only:
// they watch the pointer and clicks but never take them, so icons, rubber-band
// selection, drag and drop and the right-click menu all keep working as before.
import QtQuick

Item {
    id: feed
    property Item target: null          // the WallpaperHost
    property bool enabled: target !== null && target.wantsPointer
    property Item overlay: null

    function findContainment() {
        for (var p = target ? target.parent : null, n = 0; p && n < 14; p = p.parent, n++)
            if (p.availableScreenRegion !== undefined) return p;
        return null;
    }
    function attach() {
        if (overlay || !target) return;
        var c = findContainment();
        if (!c) return;
        overlay = layer.createObject(c, {});
    }
    onEnabledChanged: if (enabled) attach()
    Timer {                               // the desktop may still be loading
        interval: 1500; repeat: true
        running: feed.enabled && feed.overlay === null
        onTriggered: feed.attach()
    }
    Component.onDestruction: if (overlay) overlay.destroy()

    Component {
        id: layer
        Item {
            id: ov
            anchors.fill: parent
            z: 100000
            property real pressX: 0
            property real pressY: 0
            property double pressT: 0

            function toHost(p) { return ov.mapToItem(feed.target, p.x, p.y); }
            function send(p) {
                if (!feed.enabled) return;
                var h = toHost(p);
                feed.target.pointerX = h.x;
                feed.target.pointerY = h.y;
            }

            // Interactive Mode only: a press on free desktop (never on an icon) is kept for the
            // wallpaper, so raking or throwing snow doesn't draw Plasma's selection box.
            MouseArea {
                anchors.fill: parent
                z: -1
                enabled: feed.enabled && feed.target.interactOn === true
                acceptedButtons: Qt.LeftButton
                preventStealing: true
                onPressed: (m) => { var h = ov.toHost(Qt.point(m.x, m.y)); m.accepted = feed.target.claimsPress(h.x, h.y); }
            }

            HoverHandler {
                id: hover
                enabled: feed.enabled
                onPointChanged: ov.send(point.position)
                onHoveredChanged: if (feed.target) feed.target.pointerInside = hovered && feed.enabled
            }
            PointHandler {
                id: press
                enabled: feed.enabled
                acceptedButtons: Qt.LeftButton
                onPointChanged: if (active) ov.send(point.position)
                onActiveChanged: {
                    if (!feed.target) return;
                    var p = point.position;
                    if (active) ov.send(p);          // position first, then the press
                    feed.target.pointerDown = active;
                    if (active) {
                        ov.pressX = p.x; ov.pressY = p.y; ov.pressT = Date.now();
                    } else if (Math.abs(p.x - ov.pressX) + Math.abs(p.y - ov.pressY) < 8 && Date.now() - ov.pressT < 450) {
                        var h = ov.toHost(p);
                        feed.target.pointerTapped(h.x, h.y);
                    }
                }
            }
        }
    }
}
