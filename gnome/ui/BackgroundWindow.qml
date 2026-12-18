// GNOME: an ordinary window per screen. The btogs Papers GNOME Shell extension
// keeps it minimized and shows a live copy of it as the desktop background.
// The title tag is how the extension recognizes it: don't change it.
import QtQuick
import QtQuick.Window
import "core"

Window {
    id: win
    property string configJson: ""
    property bool covered: false
    property bool onBattery: false
    property int screenIndex: 0
    property var pointer: [-1, -1, 0, 0]     // from the shell extension, in screen coordinates
    readonly property bool wantsPointer: host.wantsPointer
    property bool wasDown: false
    property real downX: 0
    property real downY: 0
    property double downT: 0
    onPointerChanged: {
        var sx = screen ? screen.virtualX : 0, sy = screen ? screen.virtualY : 0;
        var sw = screen ? screen.width : width, sh = screen ? screen.height : height;
        var lx = pointer[0] - sx, ly = pointer[1] - sy;
        var inside = pointer[3] === 1 && lx >= 0 && ly >= 0 && lx < sw && ly < sh;
        var x = lx * width / sw, y = ly * height / sh;
        host.pointerInside = inside;
        if (inside) { host.pointerX = x; host.pointerY = y; }
        var down = inside && pointer[2] === 1;
        host.pointerDown = down;
        if (down && !wasDown) { downX = x; downY = y; downT = Date.now(); }
        if (!down && wasDown && inside && Math.abs(x - downX) + Math.abs(y - downY) < 8 && Date.now() - downT < 450)
            host.pointerTapped(x, y);
        wasDown = down;
    }

    title: "@btogs-livewallpapers!" + screenIndex
    color: "black"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    width: screen ? screen.width : 1366
    height: screen ? screen.height : 768

    WallpaperHost {
        id: host
        anchors.fill: parent
        platform: "gnome"
        configJson: win.configJson
        covered: win.covered
        onBattery: win.onBattery
        hold: win.configJson === ""
    }
    visible: true
}
