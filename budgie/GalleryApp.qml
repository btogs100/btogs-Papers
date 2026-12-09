// "Live Wallpapers" app window for btogsOS (Budgie). Changes apply instantly:
// they are written to the config file, and the running wallpaper picks them up.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "core"
import "core/catalog.js" as Catalog

ApplicationWindow {
    id: app
    width: 1000; height: 760
    minimumWidth: 720; minimumHeight: 520
    visible: true
    title: "Live Wallpapers"

    readonly property string configPath: {
        var a = Qt.application.arguments;
        for (var i = 0; i < a.length; i++) if (String(a[i]).indexOf("--config=") === 0) return String(a[i]).substring(9);
        return "";
    }
    property string json: ""

    // Qt's XMLHttpRequest is asynchronous; local file access is enabled by the launcher
    function readFile(path, done) {
        var x = new XMLHttpRequest();
        x.onreadystatechange = function () { if (x.readyState === XMLHttpRequest.DONE) done(x.responseText || ""); };
        x.open("GET", "file://" + path);
        x.send();
    }
    function writeFile(path, text) {
        var x = new XMLHttpRequest();
        x.open("PUT", "file://" + path);
        x.send(text);
    }
    Timer { id: saveLater; interval: 250; onTriggered: if (app.configPath) app.writeFile(app.configPath, app.json) }

    Component.onCompleted: if (configPath) readFile(configPath, function (t) { app.json = t; })

    header: ToolBar {
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18; anchors.rightMargin: 18
            Rectangle {
                width: 26; height: 26; radius: 7
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#00c4de" }
                    GradientStop { position: 1; color: "#ff8a2b" }
                }
            }
            Label { text: "Live Wallpapers"; font.pixelSize: 19; font.weight: Font.DemiBold; Layout.leftMargin: 6 }
            Item { Layout.fillWidth: true }
            Label { text: "Changes apply instantly"; opacity: 0.6 }
        }
    }

    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        Gallery {
            x: 24; y: 18
            width: app.width - 48
            platform: "budgie"
            accent: "#00c4de"
            configJson: app.json
            onEdited: json => { app.json = json; saveLater.restart(); }
        }
    }
}
