// Finds your location and fetches the current weather (Open-Meteo, no API key).
// One instance is shared by the Live Weather wallpaper and the weather effects
// that can be layered on any other wallpaper. Only talks to the network while active.
import QtQuick
import "astro.js" as Astro

Item {
    id: svc

    property bool active: false
    property bool online: true
    property string city: ""
    property bool fahrenheit: true
    property int updateMinutes: 15

    property real lat: NaN
    property real lon: NaN
    property string place: ""
    property var wx: null               // {code, cloud, tempC, hiC, loC, windKmh}
    property string status: "Locating…"
    property bool started: false

    // the look (cloud cover, rain, snow, fog, storm...) for the current real weather
    readonly property var look: wx ? Astro.look(wx.code, wx.cloud, wx.windKmh, wx.tempC) : null

    function fmtTemp(c) {
        if (c === undefined || c === null || isNaN(c)) return "";
        return Math.round(fahrenheit ? c * 9 / 5 + 32 : c) + "°";
    }
    readonly property string weatherLine: {
        if (!wx || !look) return status;
        var s = fmtTemp(wx.tempC) + "  " + look.text;
        if (!isNaN(wx.hiC)) s += "   H:" + fmtTemp(wx.hiC) + "  L:" + fmtTemp(wx.loC);
        return s;
    }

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

    function start() {
        if (!active || !online) return;
        started = true;
        locate();
    }
    function locate() {
        var c = city.trim();
        if (c.length > 0) {
            getJson("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&format=json&name=" + encodeURIComponent(c),
                function (j) {
                    if (j.results && j.results.length) {
                        var r = j.results[0];
                        svc.lat = r.latitude; svc.lon = r.longitude; svc.place = r.name;
                        svc.fetchWeather();
                    } else { svc.status = "City not found"; svc.ipLocate(); }
                }, function () { svc.status = "Offline"; svc.retryLater(); });
        } else svc.ipLocate();
    }
    function ipLocate() {
        getJson("https://ipapi.co/json/", function (j) {
            if (j.latitude !== undefined) { svc.lat = j.latitude; svc.lon = j.longitude; svc.place = j.city || ""; svc.fetchWeather(); }
            else svc.ipLocate2();
        }, function () { svc.ipLocate2(); });
    }
    function ipLocate2() {
        getJson("https://get.geojs.io/v1/ip/geo.json", function (j) {
            svc.lat = parseFloat(j.latitude); svc.lon = parseFloat(j.longitude); svc.place = j.city || "";
            svc.fetchWeather();
        }, function () { svc.status = "Offline"; svc.retryLater(); });
    }
    function fetchWeather() {
        if (!active || !online) return;
        if (isNaN(lat)) { locate(); return; }
        getJson("https://api.open-meteo.com/v1/forecast?latitude=" + lat.toFixed(3) + "&longitude=" + lon.toFixed(3)
                + "&current=temperature_2m,weather_code,cloud_cover,wind_speed_10m"
                + "&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1",
            function (j) {
                var c = j.current;
                svc.wx = { code: c.weather_code, cloud: c.cloud_cover, tempC: c.temperature_2m,
                           windKmh: c.wind_speed_10m,
                           hiC: j.daily ? j.daily.temperature_2m_max[0] : NaN,
                           loC: j.daily ? j.daily.temperature_2m_min[0] : NaN };
                svc.status = "";
            }, function () { svc.status = "Offline"; svc.retryLater(); });
    }
    function retryLater() { retry.restart(); }

    Timer { id: retry; interval: 120000; running: false; onTriggered: svc.start() }
    Timer {
        interval: Math.max(5, svc.updateMinutes) * 60000; repeat: true
        running: svc.active && svc.online && svc.started
        onTriggered: svc.fetchWeather()
    }
    onActiveChanged: if (active && !wx) start()
    onCityChanged: if (started) { lat = NaN; wx = null; status = "Locating…"; start(); }
    Component.onCompleted: if (active) start()
}
