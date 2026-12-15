import QtQuick
import "../ui/core"

Window {
    id: win
    width: 1366; height: 768; visible: true; color: "black"
    property alias host: host

    // Stands in for Plasma's desktop containment: it reports the free screen area
    // (here: everything except a floating, "fit content" panel at the bottom).
    Item {
        id: containment
        anchors.fill: parent
        readonly property rect panel: Qt.rect(383, 714, 600, 46)
        property var availableScreenRegion: showIcons ? [
            Qt.rect(0, 0, 1366, 706),                       // above the panel (incl. its float gap)
            Qt.rect(0, 706, 383, 62),                       // left of it, down to the bottom
            Qt.rect(983, 706, 383, 62)                      // right of it
        ] : [Qt.rect(0, 0, 1366, 768)]

        WallpaperHost {
            id: host
            objectName: "host"
            anchors.fill: parent
            online: false
            configJson: initialConfig
        }
    }
    // The panel itself is its own window in Plasma, drawn above the wallpaper.
    Rectangle {
        visible: showIcons
        x: containment.panel.x; y: containment.panel.y; width: containment.panel.width; height: containment.panel.height
        radius: 12; color: "#e61b1f2a"; border.color: "#33ffffff"
        Row {
            anchors.centerIn: parent; spacing: 14
            Repeater { model: ["#00c4de", "#ff8a2b", "#4aa3ff", "#8e6cff", "#ffc93c", "#ff5f7e", "#00c2d6"]
                Rectangle { required property string modelData; width: 30; height: 30; radius: 8; color: modelData } }
        }
    }
    // Plasma 6 desktop icons: delegates mark free spots "blank"; the icon item is as wide
    // as the cell (minus spacing) and iconSize tall, with the picture centred in it.
    GridView {
        objectName: "icons"
        property var names: ["Home", "", "Trash", "", "", "Notes", "Games", "", "Music", "btogsOS", "", ""]
        x: 12; y: 12; width: 420; height: 690
        cellWidth: 100; cellHeight: 104
        interactive: false
        visible: showIcons
        model: names
        delegate: Item {
            id: dlg
            required property string modelData
            required property int index
            readonly property bool blank: modelData === ""
            readonly property string display: modelData
            width: 100; height: 104
            Item {
                id: iconItem
                objectName: "Kirigami.Icon"
                visible: !dlg.blank
                x: 4; y: 4; width: 92; height: 52
                function toString() { return "Icon_QMLTYPE(" + width + "x" + height + ")"; }
                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    c1: ({ "Home": "#4aa3ff", "Trash": "#8c9bb0", "Notes": "#ffc93c", "Games": "#8e6cff", "Music": "#ff5f7e", "btogsOS": "#00c2d6" })[dlg.modelData] || "#000"
                }
            }
            Text { visible: !dlg.blank; anchors.horizontalCenter: parent.horizontalCenter; y: 62; text: dlg.modelData; color: "white"; font.pixelSize: 13
                   style: Text.Raised; styleColor: "#80000000" }
        }
    }
}
