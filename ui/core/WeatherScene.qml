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
    readonly property string city: opt("city", "")
    readonly property bool fahrenheit: opt("fahrenheit", true)
    readonly property int weatherOverride: opt("weatherOverride", 0)
    readonly property int hourOverride: opt("hourOverride", -1)
    readonly property bool glassDrops: opt("glassDrops", true)
    property int updateMinutes: 15
    readonly property alias snowCaps: caps

    // ---------------- location + weather state ----------------
    property real lat: NaN
    property real lon: NaN
    property string place: ""
    property var wx: null               // {code, cloud, tempC, hiC, loC, windKmh}
    property var look: Astro.look(0, 5, 8, 15)
    property string status: "Locating…"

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
        if (target === 0) { skyA.scheduleUpdate(); cloudA.scheduleUpdate(); panA = 0; }
        else { skyB.scheduleUpdate(); cloudB.scheduleUpdate(); panB = 0; }
        front = target;
        if (instant) { mixV = 0; mixTarget = 0; }
        else startFade.restart();
    }
    Timer { id: startFade; interval: 120; onTriggered: scene.mixTarget = scene.front }

    // ---------------- network ----------------
    function getJson(url, ok, fail) {
        var x = new XMLHttpRequest();
        x.onreadystatechange = function () {
            if (x.readyState !== XMLHttpRequest.DONE) return;
            if (x.status === 200) {
                try { ok(JSON.parse(x.responseText)); return; } catch (e) {}
            }
            if (fail) fail();
        };
        x.open("GET", url);
        x.send();
    }

    function locate() {
        if (!online) { refreshAstro(); return; }
        var c = city.trim();
        if (c.length > 0) {
            getJson("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&format=json&name=" + encodeURIComponent(c),
                function (j) {
                    if (j.results && j.results.length) {
                        var r = j.results[0];
                        scene.lat = r.latitude; scene.lon = r.longitude; scene.place = r.name;
                        scene.fetchWeather();
                    } else { scene.status = "City not found"; scene.ipLocate(); }
                }, function () { scene.status = "Offline"; scene.retryLater(); });
        } else scene.ipLocate();
    }
    function ipLocate() {
        getJson("https://ipapi.co/json/", function (j) {
            if (j.latitude !== undefined) { scene.lat = j.latitude; scene.lon = j.longitude; scene.place = j.city || ""; scene.fetchWeather(); }
            else scene.ipLocate2();
        }, function () { scene.ipLocate2(); });
    }
    function ipLocate2() {
        getJson("https://get.geojs.io/v1/ip/geo.json", function (j) {
            scene.lat = parseFloat(j.latitude); scene.lon = parseFloat(j.longitude); scene.place = j.city || "";
            scene.fetchWeather();
        }, function () { scene.status = "Offline"; scene.retryLater(); });
    }
    function fetchWeather() {
        if (isNaN(lat)) { locate(); return; }
        getJson("https://api.open-meteo.com/v1/forecast?latitude=" + lat.toFixed(3) + "&longitude=" + lon.toFixed(3)
                + "&current=temperature_2m,weather_code,cloud_cover,wind_speed_10m"
                + "&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1",
            function (j) {
                var c = j.current;
                scene.wx = { code: c.weather_code, cloud: c.cloud_cover, tempC: c.temperature_2m,
                       windKmh: c.wind_speed_10m,
                       hiC: j.daily ? j.daily.temperature_2m_max[0] : NaN,
                       loC: j.daily ? j.daily.temperature_2m_min[0] : NaN };
                scene.status = "";
                scene.applyWeather();
            }, function () { scene.status = "Offline"; scene.retryLater(); });
    }
    function retryLater() { retry.restart(); }
    Timer { id: retry; interval: 120000; onTriggered: scene.locate() }
    Timer {
        interval: Math.max(5, scene.updateMinutes) * 60000; repeat: true; running: scene.online
        onTriggered: scene.fetchWeather()
    }
    onCityChanged: if (ready) { lat = NaN; locate(); }
    onWeatherOverrideChanged: if (ready) { if (weatherOverride === 0) snowDepth = 0; applyWeather(); }
    onHourOverrideChanged: if (ready) bake(false)
    onQualityChanged: if (ready) bake(false)

    function fmtTemp(c) {
        if (c === undefined || isNaN(c)) return "";
        return Math.round(fahrenheit ? c * 9 / 5 + 32 : c) + "°";
    }
    readonly property string weatherLine: {
        if (weatherOverride > 0) return look.text + "  ·  preview";
        if (!wx) return status;
        var s = fmtTemp(wx.tempC) + "  " + look.text;
        if (!isNaN(wx.hiC)) s += "   H:" + fmtTemp(wx.hiC) + "  L:" + fmtTemp(wx.loC);
        return s;
    }

    // ---------------- frame driver ----------------
    property double lastTick: 0
    Timer {
        id: tick
        interval: Math.round(1000 / Math.max(1, scene.fps))
        repeat: true
        running: scene.ready && !scene.paused && scene.visible
        onRunningChanged: scene.lastTick = Date.now()
        onTriggered: {
            var t = Date.now();
            var dt = Math.min(0.5, (t - scene.lastTick) / 1000);
            scene.lastTick = t;
            scene.time = (scene.time + dt) % 7200;  // keep shader math precise on long uptimes
            var lim = scene.widthScale - 1;
            scene.panA = Math.min(lim, scene.panA + dt * scene.panSpeed);
            scene.panB = Math.min(lim, scene.panB + dt * scene.panSpeed);
            if (scene.fading) {
                var step = dt / 4.0;
                scene.mixV = scene.mixTarget > scene.mixV ? Math.min(scene.mixTarget, scene.mixV + step)
                                                          : Math.max(scene.mixTarget, scene.mixV - step);
            } else if (scene.pendingBake || (scene.front === 0 ? scene.panA : scene.panB) > 0.2) {
                scene.bake(false);
            }
        }
    }
    // sun/moon move slowly: re-bake every 6 minutes
    Timer { interval: 360000; repeat: true; running: scene.ready && !scene.paused; onTriggered: scene.bake(false) }
    onPausedChanged: if (!paused && ready) bake(false)

    // snow accumulation on icons
    Timer {
        interval: 5000; repeat: true; running: scene.ready && !scene.paused
        onTriggered: {
            var snowing = scene.snowAmt > 0.05;
            var cold = scene.weatherOverride > 0 || !scene.wx || scene.wx.tempC <= 1.5;
            var rate = scene.weatherOverride > 0 ? 1 / 60 : 1 / 1200;
            if (snowing && cold) scene.snowDepth = Math.min(1, scene.snowDepth + 5 * rate * (0.4 + scene.snowAmt));
            else if (!cold || (!snowing && scene.weatherOverride > 0)) scene.snowDepth = Math.max(0, scene.snowDepth - 5 / 900);
        }
    }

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
    readonly property real bakeScale: quality === 0 ? 0.4 : quality === 1 ? 0.6 : 0.85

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
        property real steps: scene.quality === 0 ? 10 : 14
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
        property real steps: scene.quality === 0 ? 18 : scene.quality === 1 ? 26 : 38
        fragmentShader: Qt.resolvedUrl("../../shaders/clouds.frag.qsb")
    }
    ShaderEffectSource { id: skyA; sourceItem: bakeSky; hideSource: true; live: false; smooth: true
        textureSize: Qt.size(Math.ceil(scene.width * scene.bakeScale), Math.ceil(scene.height * scene.bakeScale)) }
    ShaderEffectSource { id: skyB; sourceItem: bakeSky; hideSource: true; live: false; smooth: true
        textureSize: skyA.textureSize }
    ShaderEffectSource { id: cloudA; sourceItem: bakeClouds; hideSource: true; live: false; smooth: true
        textureSize: Qt.size(Math.ceil(scene.width * scene.widthScale * scene.bakeScale), Math.ceil(scene.height * scene.bakeScale)) }
    ShaderEffectSource { id: cloudB; sourceItem: bakeClouds; hideSource: true; live: false; smooth: true
        textureSize: cloudA.textureSize }

    // ---------------- the visible per-frame composite ----------------
    ShaderEffect {
        id: composite
        anchors.fill: parent
        property real aspect: scene.aspect
        property real tanHalf: scene.tanHalf
        property real pitch: scene.pitch
        property real widthScale: scene.widthScale
        property vector3d sunDir: scene.sunDir
        property vector3d moonDir: scene.moonDir
        property vector3d sunColor: Astro.v3(scene.light.sunColor)
        property vector3d fogColor: Astro.v3(scene.light.fog)
        property point res: Qt.point(scene.width, scene.height)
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
        property real drops: scene.glassDrops ? Math.min(1, scene.rainAmt * 1.3) : 0
        property real stars: scene.starAmt
        property real wind: scene.windAmt
        property real cloudCover: scene.look.cover
        property real scrim: scene.scrim
        property real clockY: 0.5 + scene.clockOffsetY
        property variant skyA: skyA
        property variant skyB: skyB
        property variant cloudA: cloudA
        property variant cloudB: cloudB
        fragmentShader: Qt.resolvedUrl("../../shaders/composite.frag.qsb")
    }

    SnowCaps {
        id: caps
        anchors.fill: parent
        sceneRoot: scene
        depth: scene.snowDepth
        raining: scene.rainAmt > 0.1
        time: scene.time
        paused: scene.paused
        snowEnabled: scene.opt("snowOnIcons", true)
        dripsEnabled: scene.opt("rainDrips", true)
        capOffset: scene.opt("capOffset", 0.12)
    }


    Component.onCompleted: {
        refreshAstro();
        applyWeather();
        ready = true;
        Qt.callLater(function () { scene.bake(true); scene.locate(); });
    }
}
