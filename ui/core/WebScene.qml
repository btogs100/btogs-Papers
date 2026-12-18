// A Lively web wallpaper (a web page: index.html + LivelyInfo/LivelyProperties.json).
// Runs in Qt WebEngine when it's installed; the pointer is passed on to the page as
// normal mouse/pointer events, and settings go to the page's livelyPropertyListener().
import QtQuick

Item {
    id: sc
    property var settings: ({})
    property var entry: null
    property bool paused: false
    property int maxFps: 24
    property int quality: 1
    property bool online: true
    property real scrim: 1.0
    property real clockOffsetY: -0.08
    readonly property bool interactive: true
    property point pointer: Qt.point(-1, -1)
    property bool pointerInside: false
    property bool pointerDown: false
    property real time: 0
    readonly property int wantFps: 0                 // the page animates itself
    function advance(dt) {}
    function opt(k, d) { return settings && settings[k] !== undefined ? settings[k] : d; }
    function tap(x, y) { if (view.item) view.item.tap(x, y); }

    Rectangle { anchors.fill: parent; color: "black" }
    Loader {
        id: view
        anchors.fill: parent
        source: "WebView.qml"                        // a separate file: a missing WebEngine can't break the rest
        onLoaded: item.scene = sc
    }
    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width * 0.7, 640)
        spacing: 10
        visible: view.status === Loader.Error
        Text {
            width: parent.width; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter
            color: "white"; font.pixelSize: 22; text: "This web wallpaper needs Qt WebEngine"
        }
        Text {
            width: parent.width; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter
            color: "#b8c4d6"; font.pixelSize: 15
            text: "btogsOS (Debian) and Ubuntu:  sudo apt install qml6-module-qtwebengine\\nbtogsOS (Arch):  sudo pacman -S qt6-webengine\\nThen log out and back in."
        }
    }
}
