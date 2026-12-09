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
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput
    width: screen ? screen.width : 1366
    height: screen ? screen.height : 768

    LayerShell.Window.scope: "btogs-live-wallpaper"
    LayerShell.Window.layer: LayerShell.Window.LayerBackground
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                               | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    WallpaperHost {
        anchors.fill: parent
        platform: "budgie"
        configJson: win.configJson
        covered: win.covered
        onBattery: win.onBattery
        hold: win.configJson === ""
    }
    visible: true
}
