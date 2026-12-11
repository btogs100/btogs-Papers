// Clock overlay with several faces:
//   lock     iOS lock-screen style (date, big time, weather)
//   mond     Rainmeter "Mond" style: huge spaced-out day name, date, - time -
//   analog   clean analog dial
//   stacked  big hours over minutes, minutes in the accent color
//   minimal  just the time, thin and large
//   ring     time inside a ring that fills with the seconds
import QtQuick

Item {
    id: clock

    property bool show: true
    property string style: "lock"
    property bool use24h: false
    property bool showSeconds: false
    property bool showDate: true
    property bool showWeather: true
    property bool shadow: true
    property string fontFamily: ""
    property int weight: 1              // 0 thin .. 5 bold
    property real sizeScale: 1.0
    property color color: "#ffffff"
    property color accent: "#00c4de"
    property real textOpacity: 0.95
    property real offsetY: -0.08        // fraction of screen height
    property bool analogSeconds: true
    property int analogMarks: 0         // 0 ticks, 1 numbers, 2 dots, 3 none
    property bool analogFace: true
    property string weatherLine: ""
    property bool running: true
    // weather physics on the letters (set by the host)
    property real snowDepth: 0
    property real rainAmt: 0
    property real fxTime: 0
    readonly property int wantFps: show ? surface.wantFps : 0
    function advance(dt) { if (show) surface.advance(dt); }

    property var nowDate: new Date()
    readonly property var weights: [Font.Thin, Font.Light, Font.Normal, Font.Medium, Font.DemiBold, Font.Bold]
    readonly property int fontWeight: weights[Math.max(0, Math.min(5, weight))]
    readonly property string family: fontFamily !== "" ? fontFamily : Qt.application.font.family
    readonly property real timeSize: Math.max(24, height * 0.17 * sizeScale)
    readonly property bool hasWeather: showWeather && weatherLine !== ""

    function hours() {
        var h = nowDate.getHours();
        if (!use24h) h = h % 12 === 0 ? 12 : h % 12;
        return (use24h && h < 10 ? "0" : "") + h;
    }
    function timeText() {
        var s = hours() + ":" + Qt.formatTime(nowDate, "mm");
        return showSeconds ? s + Qt.formatTime(nowDate, ":ss") : s;
    }

    visible: show

    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: clock.running && clock.show
        onTriggered: clock.nowDate = new Date()
    }

    Loader {
        id: shadowLoader
        active: clock.shadow
        anchors.fill: faceLoader
        source: "ClockShadow.qml"
        onLoaded: item.source = faceLoader
        z: 0
    }

    Loader {
        id: faceLoader
        z: 1
        anchors.centerIn: parent
        anchors.verticalCenterOffset: clock.offsetY * clock.height
        opacity: clock.textOpacity
        sourceComponent: clock.style === "mond" ? mond
                       : clock.style === "analog" ? analog
                       : clock.style === "stacked" ? stacked
                       : clock.style === "minimal" ? minimal
                       : clock.style === "ring" ? ring
                       : lock
    }

    ClockSurface {
        id: surface
        z: 2
        face: faceLoader.item ? faceLoader : null
        anchors.fill: faceLoader
        anchors.margins: -pad
        pad: Math.max(20, clock.timeSize * 0.25)
        maxSnow: Math.max(4, Math.min(14, faceLoader.height * 0.04))
        depth: clock.snowDepth
        rain: clock.rainAmt
        time: clock.fxTime
        opacity: clock.textOpacity
    }

    // ---------------- lock screen ----------------
    Component {
        id: lock
        Column {
            spacing: clock.timeSize * 0.02
            Text {
                visible: clock.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(clock.nowDate, "dddd, MMMM d")
                color: clock.color
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.17
                font.weight: Font.DemiBold
                font.letterSpacing: 0.5
                renderType: Text.QtRendering
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: clock.timeText()
                color: clock.color
                font.family: clock.family
                font.pixelSize: clock.timeSize
                font.weight: clock.fontWeight
                font.letterSpacing: -clock.timeSize * 0.02
                renderType: Text.QtRendering
                lineHeight: 0.9
            }
            Text {
                visible: clock.hasWeather
                anchors.horizontalCenter: parent.horizontalCenter
                text: clock.weatherLine
                color: clock.color
                opacity: 0.9
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.15
                font.weight: Font.Medium
                renderType: Text.QtRendering
            }
        }
    }

    // ---------------- Mond (Rainmeter) ----------------
    Component {
        id: mond
        Column {
            spacing: clock.timeSize * 0.06
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(clock.nowDate, "dddd").toUpperCase()
                color: clock.color
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.78
                font.weight: clock.fontWeight
                font.letterSpacing: clock.timeSize * 0.22
                renderType: Text.QtRendering
            }
            Text {
                visible: clock.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(clock.nowDate, "MMMM d, yyyy").toUpperCase()
                color: clock.color
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.15
                font.weight: Font.Normal
                font.letterSpacing: clock.timeSize * 0.06
                renderType: Text.QtRendering
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "-  " + clock.timeText() + "  -"
                color: clock.color
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.17
                font.weight: Font.Normal
                font.letterSpacing: clock.timeSize * 0.05
                renderType: Text.QtRendering
            }
            Text {
                visible: clock.hasWeather
                anchors.horizontalCenter: parent.horizontalCenter
                text: clock.weatherLine.toUpperCase()
                color: clock.color
                opacity: 0.8
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.11
                font.letterSpacing: clock.timeSize * 0.03
                renderType: Text.QtRendering
            }
        }
    }

    // ---------------- stacked ----------------
    Component {
        id: stacked
        Column {
            spacing: -clock.timeSize * 0.32
            Text {
                visible: clock.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                bottomPadding: clock.timeSize * 0.34
                text: Qt.formatDate(clock.nowDate, "ddd d MMM").toUpperCase()
                color: clock.color
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.16
                font.weight: Font.DemiBold
                font.letterSpacing: clock.timeSize * 0.04
                renderType: Text.QtRendering
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: clock.hours().length < 2 ? "0" + clock.hours() : clock.hours()
                color: clock.color
                font.family: clock.family
                font.pixelSize: clock.timeSize * 1.25
                font.weight: Math.max(clock.fontWeight, Font.DemiBold)
                renderType: Text.QtRendering
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(clock.nowDate, "mm")
                color: clock.accent
                font.family: clock.family
                font.pixelSize: clock.timeSize * 1.25
                font.weight: Math.max(clock.fontWeight, Font.DemiBold)
                renderType: Text.QtRendering
            }
            Text {
                visible: clock.hasWeather
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: clock.timeSize * 0.34
                text: clock.weatherLine
                color: clock.color
                opacity: 0.9
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.13
                font.weight: Font.Medium
                renderType: Text.QtRendering
            }
        }
    }

    // ---------------- minimal ----------------
    Component {
        id: minimal
        Column {
            spacing: clock.timeSize * 0.04
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: clock.timeText()
                color: clock.color
                font.family: clock.family
                font.pixelSize: clock.timeSize * 1.35
                font.weight: Font.Thin
                font.letterSpacing: clock.timeSize * 0.02
                renderType: Text.QtRendering
            }
            Text {
                visible: clock.showDate
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(clock.nowDate, "dddd  ·  MMMM d").toLowerCase()
                color: clock.color
                opacity: 0.75
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.13
                font.weight: Font.Light
                font.letterSpacing: clock.timeSize * 0.02
                renderType: Text.QtRendering
            }
        }
    }

    // ---------------- analog ----------------
    Component {
        id: analog
        Column {
            spacing: clock.timeSize * 0.12
            Item {
                id: dial
                readonly property real d: clock.timeSize * 2.5
                readonly property real r: d / 2
                anchors.horizontalCenter: parent.horizontalCenter
                width: d; height: d

                Rectangle {
                    visible: clock.analogFace
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.rgba(0, 0, 0, 0.18)
                    border.width: Math.max(1, dial.d * 0.006)
                    border.color: Qt.rgba(clock.color.r, clock.color.g, clock.color.b, 0.35)
                }
                // ticks / dots
                Repeater {
                    model: clock.analogMarks === 0 ? 60 : clock.analogMarks === 2 ? 12 : 0
                    delegate: Item {
                        required property int index
                        readonly property bool major: index % 5 === 0
                        width: dial.d; height: dial.d
                        rotation: (clock.analogMarks === 2 ? index * 30 : index * 6)
                        Rectangle {
                            visible: clock.analogMarks === 0
                            x: dial.r - width / 2
                            y: dial.d * 0.035
                            width: parent.major ? dial.d * 0.012 : dial.d * 0.005
                            height: parent.major ? dial.d * 0.07 : dial.d * 0.03
                            radius: width / 2
                            color: clock.color
                            opacity: parent.major ? 0.95 : 0.5
                        }
                        Rectangle {
                            visible: clock.analogMarks === 2
                            x: dial.r - width / 2
                            y: dial.d * 0.05
                            width: index % 3 === 0 ? dial.d * 0.03 : dial.d * 0.018
                            height: width
                            radius: width / 2
                            color: clock.color
                        }
                    }
                }
                // numbers
                Repeater {
                    model: clock.analogMarks === 1 ? 12 : 0
                    delegate: Text {
                        required property int index
                        readonly property real a: (index + 1) * Math.PI / 6
                        x: dial.r + Math.sin(a) * dial.r * 0.78 - width / 2
                        y: dial.r - Math.cos(a) * dial.r * 0.78 - height / 2
                        text: index + 1
                        color: clock.color
                        font.family: clock.family
                        font.pixelSize: dial.d * 0.085
                        font.weight: clock.fontWeight
                        renderType: Text.QtRendering
                    }
                }
                // date window
                Text {
                    visible: clock.showDate
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: dial.d * 0.64
                    text: Qt.formatDate(clock.nowDate, "ddd d").toUpperCase()
                    color: clock.color
                    opacity: 0.7
                    font.family: clock.family
                    font.pixelSize: dial.d * 0.045
                    font.weight: Font.DemiBold
                    font.letterSpacing: dial.d * 0.008
                    renderType: Text.QtRendering
                }
                // hands
                Rectangle {   // hour
                    x: dial.r - width / 2; y: dial.r - height + width / 2
                    width: dial.d * 0.034; height: dial.r * 0.55
                    radius: width / 2
                    color: clock.color
                    antialiasing: true
                    transformOrigin: Item.Bottom
                    rotation: (clock.nowDate.getHours() % 12 + clock.nowDate.getMinutes() / 60) * 30
                }
                Rectangle {   // minute
                    x: dial.r - width / 2; y: dial.r - height + width / 2
                    width: dial.d * 0.022; height: dial.r * 0.82
                    radius: width / 2
                    color: clock.color
                    antialiasing: true
                    transformOrigin: Item.Bottom
                    rotation: (clock.nowDate.getMinutes() + clock.nowDate.getSeconds() / 60) * 6
                }
                Item {        // second, with a short tail
                    visible: clock.analogSeconds
                    x: dial.r - width / 2; y: dial.r - dial.r * 0.88
                    width: dial.d * 0.01; height: dial.r * 0.88 + dial.r * 0.16
                    // rotate around the dial center, not the item center
                    transform: Rotation {
                        origin.x: dial.d * 0.005
                        origin.y: dial.r * 0.88
                        angle: clock.nowDate.getSeconds() * 6
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: clock.accent
                        antialiasing: true
                    }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: dial.d * 0.05; height: width; radius: width / 2
                    color: clock.analogSeconds ? clock.accent : clock.color
                    Rectangle { anchors.centerIn: parent; width: parent.width * 0.4; height: width; radius: width / 2; color: "#10141c" }
                }
            }
            Text {
                visible: clock.hasWeather
                anchors.horizontalCenter: parent.horizontalCenter
                text: clock.weatherLine
                color: clock.color
                opacity: 0.9
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.14
                font.weight: Font.Medium
                renderType: Text.QtRendering
            }
        }
    }

    // ---------------- ring ----------------
    Component {
        id: ring
        Item {
            readonly property real d: clock.timeSize * 2.2
            width: d; height: d + (clock.hasWeather ? clock.timeSize * 0.4 : 0)
            Canvas {
                id: arc
                width: parent.d; height: parent.d
                property int sec: clock.nowDate.getSeconds()
                onSecChanged: requestPaint()
                onWidthChanged: requestPaint()
                renderStrategy: Canvas.Immediate
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.reset();
                    var c = width / 2, r = c - width * 0.03, lw = width * 0.022;
                    ctx.lineCap = "round";
                    ctx.lineWidth = lw;
                    ctx.strokeStyle = Qt.rgba(clock.color.r, clock.color.g, clock.color.b, 0.18);
                    ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke();
                    ctx.strokeStyle = clock.accent;
                    ctx.beginPath();
                    ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.005, (sec + 1) / 60));
                    ctx.stroke();
                }
            }
            Column {
                anchors.centerIn: arc
                spacing: clock.timeSize * 0.02
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: clock.hours() + ":" + Qt.formatTime(clock.nowDate, "mm")
                    color: clock.color
                    font.family: clock.family
                    font.pixelSize: clock.timeSize * 0.62
                    font.weight: clock.fontWeight
                    renderType: Text.QtRendering
                }
                Text {
                    visible: clock.showDate
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(clock.nowDate, "dddd").toUpperCase()
                    color: clock.accent
                    font.family: clock.family
                    font.pixelSize: clock.timeSize * 0.12
                    font.weight: Font.DemiBold
                    font.letterSpacing: clock.timeSize * 0.04
                    renderType: Text.QtRendering
                }
                Text {
                    visible: clock.showDate
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDate(clock.nowDate, "MMMM d")
                    color: clock.color
                    opacity: 0.75
                    font.family: clock.family
                    font.pixelSize: clock.timeSize * 0.11
                    renderType: Text.QtRendering
                }
            }
            Text {
                visible: clock.hasWeather
                anchors.horizontalCenter: arc.horizontalCenter
                anchors.top: arc.bottom
                anchors.topMargin: clock.timeSize * 0.12
                text: clock.weatherLine
                color: clock.color
                opacity: 0.9
                font.family: clock.family
                font.pixelSize: clock.timeSize * 0.13
                font.weight: Font.Medium
                renderType: Text.QtRendering
            }
        }
    }
}
