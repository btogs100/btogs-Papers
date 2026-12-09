.pragma library

var RAD = Math.PI / 180;

function clamp(x, a, b) { return Math.max(a, Math.min(b, x)); }
function smoothstep(a, b, x) { var t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
function mix(a, b, t) { return a + (b - a) * t; }
function mix3(a, b, t) { return [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)]; }

function daysJ2000(date) { return date.getTime() / 86400000 - 10957.5; }

// ecliptic longitude (rad) -> {alt, az} in degrees (az from north, clockwise)
function eclToHorizon(lambda, d, lat, lon) {
    var e = (23.439 - 0.00000036 * d) * RAD;
    var ra = Math.atan2(Math.cos(e) * Math.sin(lambda), Math.cos(lambda));
    var dec = Math.asin(Math.sin(e) * Math.sin(lambda));
    var gmst = (18.697374558 + 24.06570982441908 * d) % 24;
    var H = (gmst * 15 + lon) * RAD - ra;
    var phi = lat * RAD;
    var alt = Math.asin(Math.sin(phi) * Math.sin(dec) + Math.cos(phi) * Math.cos(dec) * Math.cos(H));
    var az = Math.atan2(-Math.sin(H), Math.tan(dec) * Math.cos(phi) - Math.sin(phi) * Math.cos(H));
    return { alt: alt / RAD, az: ((az / RAD) + 360) % 360 };
}

function sunLongitude(d) {
    var g = (357.529 + 0.98560028 * d) * RAD;
    var q = 280.459 + 0.98564736 * d;
    return (q + 1.915 * Math.sin(g) + 0.020 * Math.sin(2 * g)) * RAD;
}

function sun(date, lat, lon) {
    var d = daysJ2000(date);
    return eclToHorizon(sunLongitude(d), d, lat, lon);
}

// 0 = new, 0.5 = full
function moonPhase(date) {
    var synodic = 29.530588853;
    var ref = Date.UTC(2000, 0, 6, 18, 14) / 86400000;
    var p = ((date.getTime() / 86400000 - ref) / synodic) % 1;
    return p < 0 ? p + 1 : p;
}

function moon(date, lat, lon) {
    var d = daysJ2000(date);
    var phase = moonPhase(date);
    var lambda = sunLongitude(d) + phase * 2 * Math.PI;
    var h = eclToHorizon(lambda, d, lat, lon);
    h.phase = phase;
    h.illum = 0.5 * (1 - Math.cos(phase * 2 * Math.PI));
    return h;
}

// Horizon coords -> camera-world direction. The camera faces the equator
// (south in the north, north in the south); azimuth is compressed so the
// sun usually crosses the screen from morning (left) to evening (right).
function toDir(alt, az, lat) {
    var facing = lat >= 0 ? 180 : 0;
    var rel = ((az - facing + 540) % 360) - 180;
    if (lat < 0) rel = -rel;
    rel *= 0.45;
    var a = alt * RAD, r = rel * RAD;
    return Qt.vector3d(Math.sin(r) * Math.cos(a), Math.sin(a), Math.cos(r) * Math.cos(a));
}

// WMO weather code -> look parameters
function look(code, cloudPct, windKmh, tempC) {
    var c = cloudPct === undefined || cloudPct === null ? -1 : cloudPct / 100;
    var L = { cover: 0.0, dark: 0.0, rain: 0, snow: 0, fog: 0, storm: false, text: "Clear" };
    switch (code) {
    case 0: L.cover = c >= 0 ? Math.min(c * 0.6, 0.08) : 0.03; L.text = "Clear"; break;
    case 1: L.cover = Math.max(c, 0.25); L.text = "Mostly clear"; break;
    case 2: L.cover = Math.min(0.5, Math.max(c * 0.8, 0.36)); L.text = "Partly cloudy"; break;
    case 3: L.cover = 0.97; L.dark = 0.2; L.text = "Cloudy"; break;
    case 45: case 48: L.cover = 0.9; L.fog = 0.75; L.text = "Fog"; break;
    case 51: case 53: case 55: case 56: case 57:
        L.cover = 0.95; L.dark = 0.3; L.rain = code === 51 ? 0.18 : code === 53 ? 0.28 : 0.38;
        L.fog = 0.15; L.text = "Drizzle"; break;
    case 61: case 63: case 65: case 66: case 67:
        L.cover = 1.0; L.dark = code === 61 ? 0.35 : code === 63 ? 0.5 : 0.65;
        L.rain = code === 61 || code === 66 ? 0.45 : code === 63 ? 0.7 : 0.95;
        L.fog = 0.12; L.text = code >= 66 ? "Freezing rain" : code === 61 ? "Light rain" : code === 63 ? "Rain" : "Heavy rain"; break;
    case 71: case 73: case 75: case 77:
        L.cover = 1.0; L.dark = 0.15; L.snow = code === 71 ? 0.4 : code === 73 ? 0.65 : code === 75 ? 0.95 : 0.3;
        L.fog = 0.2; L.text = code === 71 ? "Light snow" : code === 75 ? "Heavy snow" : "Snow"; break;
    case 80: case 81: case 82:
        L.cover = 0.85; L.dark = 0.45; L.rain = code === 80 ? 0.5 : code === 81 ? 0.75 : 1.0; L.text = "Showers"; break;
    case 85: case 86:
        L.cover = 0.9; L.dark = 0.2; L.snow = code === 85 ? 0.6 : 0.9; L.text = "Snow showers"; break;
    case 95: case 96: case 99:
        L.cover = 1.0; L.dark = 0.8; L.rain = 0.9; L.storm = true; L.text = "Thunderstorm"; break;
    default: L.cover = Math.max(c, 0.3); L.text = "";
    }
    L.wind = clamp((windKmh || 8) / 45, 0, 1);
    return L;
}

// Preview presets for the settings page (index matches config combo)
var PRESETS = [null,
    { code: 0, cloud: 5 }, { code: 2, cloud: 45 }, { code: 3, cloud: 100 },
    { code: 53, cloud: 100 }, { code: 63, cloud: 100 }, { code: 95, cloud: 100 },
    { code: 73, cloud: 100 }, { code: 45, cloud: 90 }];

// Lighting palette for the cloud bake + composite, from sun/moon height
function lighting(sunAlt, moonAlt, moonIllum, cover, dark) {
    var day = smoothstep(-7, 6, sunAlt);
    var golden = 1 - smoothstep(3, 22, sunAlt);
    var sunCol = mix3([1.0, 0.95, 0.88], [1.0, 0.55, 0.28], golden);
    if (sunAlt < 1) sunCol = mix3(sunCol, [1.0, 0.35, 0.18], smoothstep(1, -4, sunAlt));
    var sunI = 1.7 * smoothstep(-5, 5, sunAlt);
    var moonI = 0.55 * moonIllum * smoothstep(-2, 10, moonAlt) * (1 - day);
    var useMoon = sunI < 0.05;
    var lightCol = useMoon ? [0.55 * moonI, 0.62 * moonI, 0.82 * moonI]
                           : [sunCol[0] * sunI, sunCol[1] * sunI, sunCol[2] * sunI];
    var ambDay = mix3([0.3, 0.38, 0.54], [0.5, 0.52, 0.57], cover * cover);
    var ambTw = [0.42, 0.36, 0.46];
    var ambNight = [0.1, 0.11, 0.16];
    var amb = mix3(ambNight, mix3(ambTw, ambDay, smoothstep(2, 20, sunAlt)), day);
    var dk = 1 - dark * 0.55;
    var ambTop = [amb[0] * dk, amb[1] * dk, amb[2] * dk];
    var ambBottom = [amb[0] * 0.5 * dk, amb[1] * 0.52 * dk, amb[2] * 0.58 * dk];
    var hazeDay = mix3([0.68, 0.76, 0.86], [0.7, 0.72, 0.75], cover);
    var hazeTw = [0.75, 0.52, 0.42];
    var hazeNight = [0.05, 0.06, 0.1];
    var haze = mix3(hazeNight, mix3(hazeTw, hazeDay, smoothstep(2, 18, sunAlt)), day);
    var fogC = mix3([0.07, 0.08, 0.11], mix3([0.72, 0.6, 0.56], [0.78, 0.8, 0.83], smoothstep(2, 15, sunAlt)), day);
    fogC = mix3(fogC, [fogC[0] * 0.7, fogC[1] * 0.72, fogC[2] * 0.76], dark);
    return {
        day: day, sunColor: sunCol, sunI: sunI, useMoon: useMoon,
        lightColor: lightCol, ambTop: ambTop, ambBottom: ambBottom,
        haze: haze.map(function (v) { return Math.pow(v, 2.2); }),
        fog: fogC
    };
}

function v3(a) { return Qt.vector3d(a[0], a[1], a[2]); }
