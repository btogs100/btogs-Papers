import QtQuick
import "../ui/core"

Window {
    id: win
    width: 1920; height: 1080; visible: true; color: "black"
    property alias host: host
    WallpaperHost {
        id: host
        objectName: "host"
        anchors.fill: parent
        online: false
        configJson: initialConfig
    }
    GridView {
        x: 12; y: 12; width: 220; height: 700
        cellWidth: 100; cellHeight: 104
        interactive: false
        visible: showIcons
        model: ["Home", "Trash", "Notes", "Games", "Music", "btogsOS"]
        delegate: Item {
            required property string modelData
            required property int index
            width: 100; height: 104
            Icon { anchors.horizontalCenter: parent.horizontalCenter; y: 10; c1: ["#4aa3ff","#8c9bb0","#ffc93c","#8e6cff","#ff5f7e","#00c2d6"][index] }
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: 68; text: parent.modelData; color: "white"; font.pixelSize: 13
                   style: Text.Raised; styleColor: "#80000000" }
        }
    }
}
