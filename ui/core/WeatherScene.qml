// Weather Wallpaper core scene. Pure QtQuick: no Plasma imports here, so the
// same scene can be reused by a stand-alone wrapper on other desktops.
import QtQuick
import "astro.js" as Astro

Item {
    id: scene

    // ---------------- interface used by WallpaperHost ----------------
    property var settings: ({})
    property var entry: null
    property bool paused: false
    property int maxFps: 24
    property int quality: 1
    property bool online: true

    function opt(k, d) { return settings && settings[k] !== undefined ? settings[k] : d; }
    readonly property bool fahrenheit: opt("fahrenheit", true)
    // "Sync to the real weather in my area" (default), or a fixed weather of your choice
    readonly property bool sync: opt("sync", true)
    readonly property int weatherOverride: sync ? 0 : Math.max(1, opt("weatherOverride", 2))
    readonly property int hourOverride: opt("hourOverride", -1)
    readonly property bool glassDrops: opt("glassDrops", true)

    // ---------------- location + weather (from the shared WeatherService) ----------------
    property var service: null
    readonly property real lat: service ? service.lat : NaN
    readonly property real lon: service ? service.lon : NaN
    readonly property var wx: service ? service.wx : null
    readonly property string status: service ? service.status : "Locating…"
    property var look: Astro.look(0, 5, 8, 15)
    onWxChanged: if (ready) applyWeather()
    onLatChanged: if (ready) bake(false)

    property real rainAmt: 0
    property real snowAmt: 0
    property real fogAmt: 0
    property real windAmt: 0.2
    property bool storm: false
    Behavior on rainAmt { NumberAnimation { duration: 6000 } }
    Behavior on snowAmt { NumberAnimation { duration: 6000 } }
    Behavior on fogAmt { NumberAnimation { duration: 6000 } }

    // ---------------- astronomy ----------------
    property real sunAlt: 30
    property real moonAlt: -10
    property real moonPhaseV: 0.5
    property real moonIllum: 1
    property vector3d sunDir: Qt.vector3d(0, 0.5, 0.86)
    property vector3d moonDir: Qt.vector3d(0, -0.5, 0.86)
    property var light: Astro.lighting(30, -10, 1, 0, 0)

    // ---------------- camera ----------------
    // set by the host so the shader can darken a little behind the clock
    property real scrim: 1.0
    property real clockOffsetY: -0.08

    readonly property real tanHalf: Math.tan(32 * Math.PI / 180)
    readonly property real pitch: 31 * Math.PI / 180
    readonly property real widthScale: 1.25
    readonly property real aspect: width / Math.max(1, height)

    // ---------------- animation state ----------------
    property real time: 0
    property real panA: 0
    property real panB: 0
    property real mixV: 0                // 0 shows A, 1 shows B
    property real mixTarget: 0
    property int front: 0                // which buffer is (becoming) visible
    property real flash: 0
    property real windOffX: 0
    property real windOffZ: 0
    property real evolve: 0
    property real snowDepth: 0
    property bool ready: false
    readonly property real panSpeed: 0.25 / 360 * (0.6 + windAmt * 1.4)
    readonly property bool fading: Math.abs(mixV - mixTarget) > 0.001
    readonly property real starAmt: (1 - light.day) * (1 - Math.min(1, look.cover * 1.1)) * (1 - fogAmt)
    readonly property int fps: (rainAmt > 0.01 || snowAmt > 0.01 || storm) ? maxFps
                               : fading ? 20 : fogAmt > 0.05 ? 10 : starAmt > 0.05 ? 5 : 2

    function now() {
        var d = new Date();
        if (hourOverride >= 0) d.setHours(hourOverride);
        return d;
    }
    function effLat() { return isNaN(lat) ? 35 : lat; }
    function effLon() { return isNaN(lon) ? -new Date().getTimezoneOffset() / 4 : lon; }

    function refreshAstro() {
        var d = now();
        var s = Astro.sun(d, effLat(), effLon());
        var m = Astro.moon(d, effLat(), effLon());
        sunAlt = s.alt; moonAlt = m.alt; moonPhaseV = m.phase; moonIllum = m.illum;
        sunDir = Astro.toDir(s.alt, s.az, effLat());
        moonDir = Astro.toDir(m.alt, m.az, effLat());
        light = Astro.lighting(s.alt, m.alt, m.illum, look.cover, look.dark);
    }

    function applyWeather() {
        var src = weatherOverride > 0 ? Astro.PRESETS[weatherOverride] : null;
        var L;
        if (src) L = Astro.look(src.code, src.cloud, 12, src.code >= 71 && src.code <= 86 ? -3 : 12);
        else if (wx) L = Astro.look(wx.code, wx.cloud, wx.windKmh, wx.tempC);
        else L = Astro.look(1, 25, 8, 15);
        var changed = !look || L.cover !== look.cover || L.dark !== look.dark || L.text !== look.text;
        look = L;
        rainAmt = L.rain; snowAmt = L.snow; fogAmt = L.fog; storm = L.storm; windAmt = L.wind;
        if (src && L.snow > 0 && snowDepth < 0.05) snowDepth = 0.05;
        if (changed && ready) bake(false);
    }

    // ---------------- baking (expensive passes, rarely) ----------------
    property bool pendingBake: false
    function bake(instant) {
        if (!instant && fading) { pendingBake = true; return; }
        pendingBake = false;
        refreshAstro();
        var target = instant ? 0 : 1 - front;
        if (!instant) {
            var pan = front === 0 ? panA : panB;
            windOffX += 3.5 * (pan / 0.2);
            evolve += 0.12;
        }
        bakeSky.update(); bakeClouds.update();
        if (target === 0) { skyA.scheduleUpdate(); panA = 0; }
        else { skyB.scheduleUpdate(); panB = 0; }
        cloudLater.target = target;
        cloudLater.restart();
        front = target;
        if (instant) { mixV = 0; mixTarget = 0; }
        else startFade.restart();
    }
    Timer {
        id: cloudLater
        property int target: 0
        interval: 150
        onTriggered: (target === 0 ? cloudA : cloudB).scheduleUpdate()
    }
    Timer { id: startFade; interval: 400; onTriggered: scene.mixTarget = scene.front }

    onWeatherOverrideChanged: if (ready) { if (weatherOverride === 0) snowDepth = 0; applyWeather(); }
    onHourOverrideChanged: if (ready) bake(false)
    onQualityChanged: if (ready) bake(false)

    function fmtTemp(c) {
        if (c === undefined || isNaN(c)) return "";
        return Math.round(fahrenheit ? c * 9 / 5 + 32 : c) + "°";
    }
    readonly property string weatherLine: {
        if (weatherOverride > 0) return look.text;
        if (!wx) return status;
        var s = fmtTemp(wx.tempC) + "  " + look.text;
        if (!isNaN(wx.hiC)) s += "   H:" + fmtTemp(wx.hiC) + "  L:" + fmtTemp(wx.loC);
        return s;
    }

    // ---------------- frame driver ----------------
    property double lastTick: 0
    // Driven by WallpaperHost's single shared frame clock (one timer for everything,
    // so separate animations never add up to extra redraws).
    readonly property int wantFps: ready && visible ? fps : 0

    property alias glass: glass
    // water running down the glass (simulated)
    GlassWater {
        id: glass
        objectName: "glass"
        rain: scene.glassDrops ? Math.min(1, scene.rainAmt * 1.3) : 0
        quality: scene.quality
        viewW: scene.width; viewH: scene.height
    }
    // Qt draws one extra frame after any cached texture updates. The expensive composite is
    // therefore rendered into a cache once per tick, so that extra frame is just a cheap copy.
    function redraw() { compositeView.scheduleUpdate(); }
    readonly property real frameScale: quality === 0 ? 0.75 : 1.0
    function advance(dt) {
        time = (time + dt) % 7200;  // keep shader math precise on long uptimes
        glass.advance(dt);
        redraw();
        var lim = widthScale - 1;
        panA = Math.min(lim, panA + dt * panSpeed);
        panB = Math.min(lim, panB + dt * panSpeed);
        if (fading) {
            var step = dt / 4.0;
            mixV = mixTarget > mixV ? Math.min(mixTarget, mixV + step) : Math.max(mixTarget, mixV - step);
        } else if (pendingBake || (front === 0 ? panA : panB) > 0.2) {
            bake(false);
        }
    }
    // sun/moon move slowly: re-bake every 6 minutes
    Timer { interval: 360000; repeat: true; running: scene.ready && !scene.paused; onTriggered: scene.bake(false) }
    onPausedChanged: if (!paused && ready) bake(false)

    // lightning
    Timer {
        id: bolt
        interval: 4000; repeat: true; running: scene.storm && !scene.paused
        onTriggered: { interval = 3500 + Math.random() * 9000; flashAnim.restart(); }
    }
    SequentialAnimation {
        id: flashAnim
        NumberAnimation { target: scene; property: "flash"; to: 1.0; duration: 60 }
        NumberAnimation { target: scene; property: "flash"; to: 0.15; duration: 110 }
        NumberAnimation { target: scene; property: "flash"; to: 0.8; duration: 50 }
        NumberAnimation { target: scene; property: "flash"; to: 0.0; duration: 650; easing.type: Easing.OutQuad }
    }

    // ---------------- hidden bake passes ----------------
    // render the expensive sky/clouds small (they're soft) and cap the size so one bake
    // never keeps a small GPU busy for long
    readonly property real bakeScale: quality === 0 ? 0.32 : quality === 1 ? 0.5 : 0.8
    readonly property int bakeMaxW: quality === 0 ? 520 : quality === 1 ? 820 : 1400
    function bakeSize(w, h) { var k = Math.min(bakeScale, bakeMaxW / Math.max(1, w)); return Qt.size(Math.ceil(w * k), Math.ceil(h * k)); }

    ShaderEffect {
        id: bakeSky
        width: scene.width; height: scene.height
        property real aspect: scene.aspect
        property real tanHalf: scene.tanHalf
        property real pitch: scene.pitch
        property vector3d sunDir: scene.sunDir
        property vector3d moonDir: scene.moonDir
        property real sunPower: 22 * Astro.smoothstep(-18, -2, scene.sunAlt)
        property real moonPower: scene.sunAlt < -6 ? 0.12 * scene.moonIllum * Astro.smoothstep(-2, 10, scene.moonAlt) : 0
        property real haze: Math.min(1, scene.look.cover * scene.look.cover * 0.5 + scene.look.fog)
        property real overcast: Astro.smoothstep(0.75, 1.0, scene.look.cover)
        property real night: 1 - scene.light.day
        property real steps: scene.quality === 0 ? 8 : 12
        fragmentShader: Qt.resolvedUrl("../../shaders/sky.frag.qsb")
    }
    ShaderEffect {
        id: bakeClouds
        width: scene.width * scene.widthScale; height: scene.height
        property real aspect: scene.aspect
        property real tanHalf: scene.tanHalf
        property real pitch: scene.pitch
        property real widthScale: scene.widthScale
        property vector3d lightDir: scene.light.useMoon ? scene.moonDir : scene.sunDir
        property vector3d lightColor: Astro.v3(scene.light.lightColor)
        property vector3d ambTop: Astro.v3(scene.light.ambTop)
        property vector3d ambBottom: Astro.v3(scene.light.ambBottom)
        property vector3d hazeColor: Astro.v3(scene.light.haze)
        property real coverage: scene.look.cover
        property real thickness: 1.0 + scene.look.dark * 1.5
        property real darkness: scene.look.dark
        property point wind: Qt.point(scene.windOffX, scene.windOffZ)
        property real evolve: scene.evolve
        property real steps: scene.quality === 0 ? 14 : scene.quality === 1 ? 22 : 36
        property real octaves: scene.quality === 0 ? 3 : 4
        property real lightSteps: scene.quality === 0 ? 2 : scene.quality === 1 ? 3 : 4
        fragmentShader: Qt.resolvedUrl("../../shaders/clouds.frag.qsb")
    }
    ShaderEffectSource { id: skyA; sourceItem: bakeSky; hideSource: true; live: false; smooth: true
        textureSize: scene.bakeSize(scene.width, scene.height) }
    ShaderEffectSource { id: skyB; sourceItem: bakeSky; hideSource: true; live: false; smooth: true
        textureSize: skyA.textureSize }
    ShaderEffectSource { id: cloudA; sourceItem: bakeClouds; hideSource: true; live: false; smooth: true
        textureSize: scene.bakeSize(scene.width * scene.widthScale, scene.height) }
    ShaderEffectSource { id: cloudB; sourceItem: bakeClouds; hideSource: true; live: false; smooth: true
        textureSize: cloudA.textureSize }

    // ---------------- the visible per-frame composite ----------------
    ShaderEffectSource {
        id: compositeView
        anchors.fill: parent
        sourceItem: composite
        hideSource: true
        live: false
        // Low quality draws the per-frame composite at 75% size
        textureSize: Qt.size(Math.max(1, Math.round(scene.width * scene.frameScale)), Math.max(1, Math.round(scene.height * scene.frameScale)))
        smooth: true
        z: -1
    }
    onWidthChanged: if (ready) redraw()
    onHeightChanged: if (ready) redraw()
    ShaderEffect {
        id: composite
        width: Math.max(1, Math.round(scene.width * scene.frameScale)); height: Math.max(1, Math.round(scene.height * scene.frameScale))
        z: -2
        property real aspect: scene.aspect
        property real tanHalf: scene.tanHalf
        property real pitch: scene.pitch
        property real widthScale: scene.widthScale
        property vector3d sunDir: scene.sunDir
        property vector3d moonDir: scene.moonDir
        property vector3d sunColor: Astro.v3(scene.light.sunColor)
        property vector3d fogColor: Astro.v3(scene.light.fog)
        property point res: Qt.point(width, height)
        property real sunVis: Astro.smoothstep(-1.5, 1.5, scene.sunAlt) * (1 - Astro.smoothstep(0.5, 0.95, scene.look.cover))
        property real moonVis: (1 - scene.light.day) * Astro.smoothstep(-1, 3, scene.moonAlt) * (scene.moonIllum > 0.03 ? 1 : 0)
        property real moonPhase: scene.moonPhaseV
        property real skyMix: scene.mixV
        property real cloudMix: scene.mixV
        property real panA: scene.panA
        property real panB: scene.panB
        property real time: scene.time
        property real rain: scene.rainAmt
        property real snow: scene.snowAmt
        property real fog: scene.fogAmt
        property real flash: scene.flash
        property real drops: glass.busy ? 1 : 0
        property variant water: glass.field
        property point wsize: Qt.point(glass.simW, glass.simH)
        property real wk: glass.simW / Math.max(1, width)
        property real stars: scene.starAmt
        property real wind: scene.windAmt
        property real cloudCover: scene.look.cover
        property real lowq: scene.quality === 0 ? 1.0 : 0.0
        property real scrim: scene.scrim
        property real clockY: 0.5 + scene.clockOffsetY
        property variant skyA: skyA
        property variant skyB: skyB
        property variant cloudA: cloudA
        property variant cloudB: cloudB
        fragmentShader: Qt.resolvedUrl("../../shaders/composite.frag.qsb")
    }



    Component.onCompleted: {
        refreshAstro();
        applyWeather();
        ready = true;
        Qt.callLater(function () { scene.bake(true); scene.redraw(); });
    }
}
