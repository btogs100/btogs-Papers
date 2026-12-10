// Shows the active wallpaper from a config JSON string, plus the clock overlay.
// Used by both the KDE Plasma plugin and the Budgie renderer.
import QtQuick
import "catalog.js" as Catalog

Item {
    id: host

    property string configJson: ""
    property bool covered: false          // a maximized/fullscreen window hides the desktop
    property bool onBattery: false
    property bool online: true
    property string platform: "kde"       // "kde" | "budgie" (for help messages)
    property bool hold: false             // wait (e.g. until the config file has been read)

    readonly property var cfg: Catalog.parse(configJson)
    readonly property var entry: Catalog.entry(cfg, cfg.active)
    readonly property var sceneSettings: Catalog.settingsFor(cfg, entry)
    readonly property bool paused: (cfg.perf.pauseCovered && covered) || (onBattery && cfg.perf.battery === 2)
    readonly property int maxFps: (onBattery && cfg.perf.battery === 1) ? Math.min(12, cfg.perf.maxFps) : cfg.perf.maxFps
    readonly property var scene: sceneLoader.item
    readonly property var weatherSettings: Catalog.settingsFor(cfg, Catalog.entry(cfg, "weather"))
    readonly property bool fxOn: cfg.fx.enabled && entry.id !== "weather"
    readonly property bool fxSync: fxOn && cfg.fx.mode === 0

    // one weather lookup shared by Live Weather and the weather effects
    WeatherService {
        id: weatherService
        objectName: "weatherService"
        online: host.online
        active: host.online && (host.entry.id === "weather" || host.fxSync)
        city: host.weatherSettings.city
        fahrenheit: host.weatherSettings.fahrenheit
    }

    Rectangle { anchors.fill: parent; color: "#05070c" }

    Loader {
        id: sceneLoader
        anchors.fill: parent
        active: !host.hold
        // wallpapers that use the weather (Live Weather) get the shared weather service
        onLoaded: if (item && item.hasOwnProperty("service")) item.service = weatherService
        source: host.entry ? Qt.resolvedUrl(host.entry.qml) : ""
        asynchronous: false
    }
    Binding { target: sceneLoader.item; property: "entry"; value: host.entry; when: sceneLoader.item !== null }
    Binding { target: sceneLoader.item; property: "settings"; value: host.sceneSettings; when: sceneLoader.item !== null }
    Binding { target: sceneLoader.item; property: "paused"; value: host.paused; when: sceneLoader.item !== null }
    Binding { target: sceneLoader.item; property: "maxFps"; value: host.maxFps; when: sceneLoader.item !== null }
    Binding { target: sceneLoader.item; property: "quality"; value: host.cfg.perf.quality; when: sceneLoader.item !== null }
    Binding { target: sceneLoader.item; property: "online"; value: host.online; when: sceneLoader.item !== null }

    WeatherFX {
        anchors.fill: parent
        visible: host.fxOn
        service: weatherService
        settings: host.cfg.fx
        paused: host.paused
        maxFps: host.maxFps
    }
    Binding {
        target: sceneLoader.item; property: "scrim"; value: host.cfg.clock.show ? 1.0 : 0.0
        when: sceneLoader.item !== null && sceneLoader.item.scrim !== undefined
    }
    Binding {
        target: sceneLoader.item; property: "clockOffsetY"; value: host.cfg.clock.offsetY
        when: sceneLoader.item !== null && sceneLoader.item.clockOffsetY !== undefined
    }

    // Shown if a wallpaper can't load (for example video support isn't installed)
    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: parent.height * 0.22
        spacing: 6
        visible: sceneLoader.status === Loader.Error
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#ffffff"; font.pixelSize: 18; font.weight: Font.DemiBold
            text: "This wallpaper couldn't start"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#cfd8e3"; font.pixelSize: 14
            text: host.entry && host.entry.video
                  ? (host.platform === "budgie" ? "Video needs: sudo pacman -S qt6-multimedia qt6-multimedia-ffmpeg"
                                                : "Video needs: sudo apt install qml6-module-qtmultimedia")
                  : "Open Live Wallpapers and pick another one."
        }
    }

    Clock {
        anchors.fill: parent
        show: host.cfg.clock.show
        style: host.cfg.clock.style
        accent: host.cfg.clock.accent
        analogSeconds: host.cfg.clock.analogSeconds
        analogMarks: host.cfg.clock.analogMarks
        analogFace: host.cfg.clock.analogFace
        use24h: host.cfg.clock.use24h
        showSeconds: host.cfg.clock.showSeconds
        showDate: host.cfg.clock.showDate
        showWeather: host.cfg.clock.showWeather
        shadow: host.cfg.clock.shadow
        fontFamily: host.cfg.clock.font
        weight: host.cfg.clock.weight
        sizeScale: host.cfg.clock.size
        color: host.cfg.clock.color
        textOpacity: host.cfg.clock.opacity
        offsetY: host.cfg.clock.offsetY
        weatherLine: host.scene && host.scene.weatherLine !== undefined ? host.scene.weatherLine
                     : host.fxSync ? weatherService.weatherLine : ""
        running: !host.paused
    }
}
