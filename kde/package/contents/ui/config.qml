// Settings page = the Live Wallpapers gallery.
import QtQuick
import QtQuick.Layouts
import "core"

ColumnLayout {
    id: root
    property string cfg_Config
    property string cfg_ConfigDefault
    // provided by the wallpaper settings dialogs; declared so both of them can load this page
    property var configDialog
    property var wallpaperConfiguration

    Gallery {
        Layout.fillWidth: true
        Layout.topMargin: 8
        platform: "kde"
        configJson: root.cfg_Config
        onEdited: json => root.cfg_Config = json
    }
}
