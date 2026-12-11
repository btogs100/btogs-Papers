// Settings page = the btogs Papers gallery.
// It scrolls by itself: Plasma's wallpaper dialogs don't always add a scroll area.
import QtQuick
import "core"

Item {
    id: root
    property string cfg_Config
    property string cfg_ConfigDefault
    // provided by the wallpaper settings dialogs; declared so both of them can load this page
    property var configDialog
    property var wallpaperConfiguration

    implicitWidth: 760
    implicitHeight: scroller.implicitHeight

    ScrollPage {
        id: scroller
        anchors.fill: parent
        sideMargin: 4; topMargin: 8; bottomMargin: 16
        Gallery {
            width: parent.width
            platform: "kde"
            configJson: root.cfg_Config
            onEdited: json => root.cfg_Config = json
        }
    }
}
