// GNOME: an ordinary window per screen. The Live Wallpapers GNOME Shell extension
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

    title: "@btogs-livewallpapers!" + screenIndex
    color: "black"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    width: screen ? screen.width : 1366
    height: screen ? screen.height : 768

    WallpaperHost {
        anchors.fill: parent
        platform: "gnome"
        configJson: win.configJson
        covered: win.covered
        onBattery: win.onBattery
        hold: win.configJson === ""
    }
    visible: true
}
