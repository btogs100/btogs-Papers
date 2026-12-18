// One wallpaper surface per screen, on the Wayland background layer
// (below Budgie Desktop View's icons, which live on the bottom layer).
import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import "core"

Window {
    id: win
    property string configJson: ""
    property bool covered: false
    property bool onBattery: false
    property int screenIndex: 0

    color: "black"
    // takes the pointer only where nothing covers it (e.g. with Budgie's desktop icons off)
    flags: Qt.FramelessWindowHint | (host.wantsPointer ? 0 : Qt.WindowTransparentForInput)
    width: screen ? screen.width : 1366
    height: screen ? screen.height : 768

    LayerShell.Window.scope: "btogs-live-wallpaper"
    LayerShell.Window.layer: LayerShell.Window.LayerBackground
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                               | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    WallpaperHost {
        id: host
        anchors.fill: parent
        platform: "budgie"
        configJson: win.configJson
        covered: win.covered
        onBattery: win.onBattery
        hold: win.configJson === ""

        HoverHandler {
            enabled: host.wantsPointer
            onPointChanged: { host.pointerX = point.position.x; host.pointerY = point.position.y; }
            onHoveredChanged: host.pointerInside = hovered
        }
        TapHandler {
            enabled: host.wantsPointer
            onTapped: (ev) => host.pointerTapped(ev.position.x, ev.position.y)
            onPressedChanged: host.pointerDown = pressed
        }
        PointHandler {
            enabled: host.wantsPointer
            acceptedButtons: Qt.LeftButton
            onPointChanged: if (active) { host.pointerX = point.position.x; host.pointerY = point.position.y; }
        }
    }
    visible: true
}
