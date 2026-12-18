// btogs Papers engine for btogsOS (Budgie / labwc, Wayland).
// Started by `livewall start`. Watches the config file written by the gallery app.
import QtQuick
import QtQuick.Window

// Root is an invisible Window: older Qt `qml` runtimes refuse non-visual roots.
Window {
    id: engine
    visible: false
    width: 1; height: 1

    function arg(name) {
        var a = Qt.application.arguments;
        for (var i = 0; i < a.length; i++) if (String(a[i]).indexOf("--" + name + "=") === 0) return String(a[i]).substring(name.length + 3);
        return "";
    }
    readonly property string configPath: arg("config")
    readonly property string statePath: arg("state")
    // written by the shell extension: "x y buttonDown overDesktop" in screen coordinates
    readonly property string pointerPath: statePath ? statePath.substring(0, statePath.lastIndexOf("/")) + "/pointer" : ""
    property var pointer: [-1, -1, 0, 0]
    property int wantsPointer: 0          // how many screens show an interactive wallpaper

    property string configJson: ""
    property bool covered: false
    property bool onBattery: false
    property string acPath: ""
    property int acProbe: 0
    readonly property var acNames: ["AC", "ACAD", "ADP0", "ADP1", "AC0", "ACA", "AC1"]

    function read(path, done) {
        var x = new XMLHttpRequest();
        x.onreadystatechange = function () { if (x.readyState === XMLHttpRequest.DONE) done(x.status === 200 || x.status === 0 ? (x.responseText || "") : null); };
        x.open("GET", "file://" + path);
        x.send();
    }

    function poll() {
        if (configPath) read(configPath, function (t) { if (t !== null && t !== "" && t !== engine.configJson) engine.configJson = t; });
        if (statePath) read(statePath, function (t) { engine.covered = t !== null && t.trim() === "1"; });
    }
    function pollPower() {
        if (acPath === "") {
            if (acProbe >= acNames.length) return;          // no AC adapter found: treat as plugged in
            var p = "/sys/class/power_supply/" + acNames[acProbe] + "/online";
            read(p, function (t) {
                if (t !== null && t.trim() !== "") { engine.acPath = p; engine.onBattery = t.trim() === "0"; }
                else { engine.acProbe++; engine.pollPower(); }
            });
            return;
        }
        read(acPath, function (t) { if (t !== null) engine.onBattery = t.trim() === "0"; });
    }

    property Timer pollTimer: Timer {
        interval: 1500; repeat: true; running: true; triggeredOnStart: true
        onTriggered: engine.poll()
    }
    property Timer pointerTimer: Timer {
        interval: 33; repeat: true
        running: engine.wantsPointer > 0 && engine.pointerPath !== "" && !engine.covered
        onTriggered: engine.read(engine.pointerPath, function (t) {
            if (!t) return;
            var v = t.trim().split(" ");
            if (v.length < 4) return;
            var n = [Number(v[0]), Number(v[1]), Number(v[2]), Number(v[3])];
            if (n[0] !== engine.pointer[0] || n[1] !== engine.pointer[1] || n[2] !== engine.pointer[2] || n[3] !== engine.pointer[3])
                engine.pointer = n;
        })
    }
    property Timer powerTimer: Timer {
        interval: 20000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: engine.pollPower()
    }

    property Instantiator screens: Instantiator {
        model: Qt.application.screens
        delegate: BackgroundWindow {
            required property var modelData
            required property int index
            screen: modelData
            screenIndex: index
            configJson: engine.configJson
            covered: engine.covered
            onBattery: engine.onBattery
            pointer: engine.pointer
            onWantsPointerChanged: engine.wantsPointer += wantsPointer ? 1 : -1
        }
    }
}
