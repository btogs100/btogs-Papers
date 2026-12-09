// Lock-screen style clock: date, large time, weather line.
import QtQuick

Item {
    id: clock

    property bool show: true
    property bool use24h: false
    property bool showSeconds: false
    property bool showDate: true
    property bool showWeather: true
    property bool shadow: true
    property string fontFamily: ""
    property int weight: 1              // 0 thin .. 5 bold
    property real sizeScale: 1.0
    property color color: "#ffffff"
    property real textOpacity: 0.95
    property real offsetY: -0.08        // fraction of screen height
    property string weatherLine: ""
    property bool running: true

    property var nowDate: new Date()
    readonly property var weights: [Font.Thin, Font.Light, Font.Normal, Font.Medium, Font.DemiBold, Font.Bold]
    readonly property string family: fontFamily !== "" ? fontFamily : Qt.application.font.family
    readonly property real timeSize: Math.max(24, height * 0.17 * sizeScale)

    visible: show

    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: clock.running && clock.show
        onTriggered: clock.nowDate = new Date()
    }

    Loader {
        id: shadowLoader
        active: clock.shadow
        anchors.fill: content
        source: "ClockShadow.qml"
        onLoaded: item.source = content
        z: 0
    }

    Column {
        id: content
        z: 1
        anchors.centerIn: parent
        anchors.verticalCenterOffset: clock.offsetY * clock.height
        spacing: clock.timeSize * 0.02
        opacity: clock.textOpacity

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
            text: {
                var d = clock.nowDate, h = d.getHours();
                if (!clock.use24h) h = h % 12 === 0 ? 12 : h % 12;
                var s = (clock.use24h && h < 10 ? "0" : "") + h + ":" + Qt.formatTime(d, "mm");
                return clock.showSeconds ? s + Qt.formatTime(d, ":ss") : s;
            }
            color: clock.color
            font.family: clock.family
            font.pixelSize: clock.timeSize
            font.weight: clock.weights[Math.max(0, Math.min(5, clock.weight))]
            font.letterSpacing: -clock.timeSize * 0.02
            renderType: Text.QtRendering
            lineHeight: 0.9
        }
        Text {
            visible: clock.showWeather && clock.weatherLine !== ""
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
