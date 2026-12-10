import QtQuick
import "../ui/core"

Window {
    id: win
    width: 1366; height: 768; visible: true; color: "black"
    property alias host: host
    WallpaperHost {
        id: host
        objectName: "host"
        anchors.fill: parent
        online: false
        configJson: initialConfig
    }
    GridView {
        x: 12; y: 12; width: 420; height: 700
        cellWidth: 100; cellHeight: 104
        interactive: false
        visible: showIcons
        model: ["Home", "", "Trash", "", "", "Notes", "Games", "", "Music", "btogsOS", "", ""]
        delegate: Item {
            required property string modelData
            required property int index
            width: 100; height: 104
            // empty strings act like Plasma's blank placeholder cells (an icon with no source)
            Icon {
                // blank cells keep a visible icon item with an empty source, like Plasma's
                property string source: parent.modelData !== "" ? "app" : ""
                opacity: parent.modelData !== "" ? 1 : 0.35   // visible enough to pass the opacity test: only the empty source should exclude it
                anchors.horizontalCenter: parent.horizontalCenter; y: 10
                c1: ["#4aa3ff","#000","#8c9bb0","#000","#000","#ffc93c","#8e6cff","#000","#ff5f7e","#00c2d6","#000","#000"][index]
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: 68; text: parent.modelData; color: "white"; font.pixelSize: 13
                   style: Text.Raised; styleColor: "#80000000" }
        }
    }
}
