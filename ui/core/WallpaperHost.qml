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

    // The pointer, when it's over the desktop (fed by the platform: KDE, GNOME extension...).
    // Interactive wallpapers read these; everything else ignores them.
    property real pointerX: -1
    property real pointerY: -1
    property bool pointerInside: false
    property bool pointerDown: false
    signal pointerTapped(real x, real y)
    readonly property bool wantsPointer: !paused && (interactOn || (scene !== null && scene !== undefined && scene.interactive === true))

    // ---------------- Interactive Mode ----------------
    readonly property bool interactOn: cfg.interact.enabled
    readonly property bool sceneTool: scene !== null && scene !== undefined && (scene.sceneTool === true || entry.web === true)
    // a press either picks up snow / wipes the glass (InteractLayer) or goes to the wallpaper
    property bool scenePointerDown: false
    property bool tookPress: false
    onPointerDownChanged: {
        if (pointerDown) { 
            if (interactOn && !(play.snowy && (play.ballAt(pointerX, pointerY) >= 0 || play.capAt(pointerX, pointerY) >= 0))
                && snowCaps.desktopItemAt(pointerX, pointerY)) { tookPress = true; return; }
            tookPress = interactOn && play.press(pointerX, pointerY);
            scenePointerDown = !tookPress;
        }
        else { if (tookPress) play.release(); scenePointerDown = false; }
    }
    onPointerTapped: (x, y) => { if (!tookPress && scene && scene.tap) scene.tap(x, y); }
    // KDE asks before a press reaches the desktop: true = the wallpaper takes it (Interactive Mode).
    // Icons and widgets always win, except the snow lying on top of an icon.
    function claimsPress(x, y) {
        if (!interactOn || paused) return false;
        if (play.snowy && (play.ballAt(x, y) >= 0 || play.capAt(x, y) >= 0)) return true;
        if (snowCaps.desktopItemAt(x, y)) return false;
        return play.playable || (scene !== null && scene !== undefined && scene.interactive === true);
    }

    readonly property var cfg: Catalog.parse(configJson)
    readonly property var entry: Catalog.entry(cfg, cfg.active)
    readonly property var sceneSettings: Catalog.settingsFor(cfg, entry)
    readonly property bool paused: (cfg.perf.pauseCovered && covered) || (onBattery && cfg.perf.battery === 2)
    readonly property bool playing: interactOn && cfg.interact.smooth && pointerInside && !onBattery
    readonly property int maxFps: playing ? Math.max(30, cfg.perf.maxFps) : (onBattery && cfg.perf.battery === 1) ? Math.min(12, cfg.perf.maxFps) : cfg.perf.maxFps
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
    Binding { target: sceneLoader.item; property: "pointer"; value: Qt.point(host.pointerX, host.pointerY)
              when: sceneLoader.item !== null && sceneLoader.item.interactive === true }
    Binding { target: sceneLoader.item; property: "pointerInside"; value: host.pointerInside
              when: sceneLoader.item !== null && sceneLoader.item.interactive === true }
    Binding { target: sceneLoader.item; property: "pointerDown"; value: host.scenePointerDown
              when: sceneLoader.item !== null && sceneLoader.item.interactive === true }

    Binding { target: sceneLoader.item; property: "interactMode"; value: host.interactOn
              when: sceneLoader.item !== null && ("interactMode" in sceneLoader.item) }

    WeatherFX {
        id: fxLayer
        anchors.fill: parent
        visible: host.fxOn
        service: weatherService
        settings: host.cfg.fx
        paused: host.paused
        maxFps: host.maxFps
        frameScale: host.cfg.perf.quality === 0 ? 0.75 : 1.0
        quality: host.cfg.perf.quality
    }
    Binding {
        target: sceneLoader.item; property: "scrim"; value: host.cfg.clock.show ? 1.0 : 0.0
        when: sceneLoader.item !== null && sceneLoader.item.scrim !== undefined
    }
    Binding {
        target: sceneLoader.item; property: "clockOffsetY"; value: host.cfg.clock.offsetY
        when: sceneLoader.item !== null && sceneLoader.item.clockOffsetY !== undefined
    }

    // ---------------- snow & rain physics (clock letters and desktop icons) ----------------
    readonly property bool weatherActive: entry.id === "weather"
    readonly property real snowNow: weatherActive ? (scene && scene.snowAmt !== undefined ? scene.snowAmt : 0)
                                                  : (fxOn ? fxLayer.snowAmt : 0)
    readonly property real rainNow: weatherActive ? (scene && scene.rainAmt !== undefined ? scene.rainAmt : 0)
                                                  : (fxOn ? fxLayer.rainAmt : 0)
    readonly property bool fixedWeather: weatherActive ? (scene && scene.weatherOverride > 0) : (fxOn && cfg.fx.mode > 0)
    readonly property bool cold: fixedWeather || !weatherService.wx || weatherService.wx.tempC <= 1.5
    readonly property real fxTime: weatherActive ? (scene && scene.time !== undefined ? scene.time : 0) : fxLayer.time
    property real snowDepth: 0

    // Snow on the icons, taskbar and clock belongs to the weather that made it:
    // switching wallpaper or weather effects starts clean instead of slowly melting.
    readonly property string effectsKey: cfg.active + "|" + cfg.fx.enabled + "|" + cfg.fx.mode
    onEffectsKeyChanged: { snowDepth = 0; play.reset(); }
    // the "Clear snow & refresh effects" button stamps physics.clearAt
    readonly property real clearAt: cfg.physics.clearAt || 0
    // only a press from the last minute counts, so a saved old stamp never fires at startup
    onClearAtChanged: if (clearAt > 0 && Math.abs(Date.now() - clearAt) < 60000) clearEffects()
    function clearEffects() {
        snowDepth = 0;
        play.reset();
        snowCaps.refresh();
        if (scene && scene.bake) scene.bake(false);
        else if (scene && scene.redraw) scene.redraw();
    }

    // ---------------- the one shared frame clock ----------------
    // Every animation advances from this single timer, so the frame rate cap really holds
    // (separate timers would each trigger their own redraws).
    readonly property int wantFps: Math.max(scene && scene.wantFps !== undefined ? scene.wantFps : 0,
                                            fxOn ? fxLayer.wantFps : 0,
                                            clockItem.wantFps, play.wantFps)
    readonly property int tickFps: Math.min(maxFps, wantFps)
    property double lastTick: 0
    Timer {
        interval: Math.round(1000 / Math.max(1, host.tickFps)); repeat: true
        running: !host.paused && host.tickFps > 0
        onRunningChanged: host.lastTick = Date.now()
        onTriggered: {
            var t = Date.now();
            var dt = Math.min(0.5, (t - host.lastTick) / 1000);
            host.lastTick = t;
            if (host.scene && host.scene.advance) host.scene.advance(dt);
            if (host.fxOn) fxLayer.advance(dt);
            clockItem.advance(dt);
            if (host.interactOn) play.advance(dt);
        }
    }
    Timer {
        // snow builds up while it snows (fast in fixed/preview weather) and melts otherwise
        interval: 5000; repeat: true; running: !host.paused
        onTriggered: {
            var snowing = host.snowNow > 0.05;
            var rate = host.fixedWeather ? 1 / 25 : 1 / 400;   // preview: ~40 s to full; real snowfall: ~30 min
            if (snowing && host.cold) host.snowDepth = Math.min(1, host.snowDepth + 5 * rate * (0.4 + host.snowNow));
            else host.snowDepth = Math.max(0, host.snowDepth - (host.cold && !host.fixedWeather ? 5 / 3600 : 5 / 600));
        }
    }

    SnowCaps {
        id: snowCaps
        anchors.fill: parent
        sceneRoot: host
        depth: host.snowDepth
        raining: host.rainNow > 0.1
        time: host.fxTime
        paused: host.paused
        snowEnabled: host.cfg.physics.snowIcons
        dripsEnabled: host.cfg.physics.rainIcons
        splashEnabled: host.cfg.physics.rainIcons
        capOffset: host.cfg.physics.capOffset
        taskbarEnabled: host.cfg.physics.snowTaskbar
        physicsEnabled: host.cfg.physics.snowPhysics
        taskbarLift: host.cfg.physics.taskbarLift
        forceScan: host.interactOn
        ledgeSnow: !host.interactOn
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
                  : "Open btogs Papers and pick another one."
        }
    }

    Clock {
        id: clockItem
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
        snowDepth: host.cfg.physics.snowClock ? host.snowDepth : 0
        rainAmt: host.cfg.physics.rainClock ? host.rainNow : 0
        fxTime: host.fxTime
    }

    InteractLayer {
        id: play
        objectName: "play"
        anchors.fill: parent
        on: host.interactOn && !host.hold
        snow: host.cold ? host.snowNow : 0
        depth: host.snowDepth
        quick: host.fixedWeather
        caps: snowCaps
        glass: host.rainNow > 0.02 && !host.weatherActive && host.fxOn ? fxLayer.glass
               : host.scene && host.scene.glass !== undefined ? host.scene.glass : null
        sceneTool: host.sceneTool
        px: host.pointerX; py: host.pointerY
        inside: host.pointerInside
    }
}
