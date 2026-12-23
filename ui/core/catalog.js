.pragma library
// Wallpaper library: built-in scenes, their settings, and the config format.
//
// Config (stored as one JSON string):
// { active: "weather",
//   scenes:  { <id>: { <setting>: value } },
//   library: [ { id, kind: "video"|"image"|"web", name, path, (web:) thumb, desc, props } ],
//   clock:   { ... }, perf: { ... } }

var HOURS = (function () {
    var o = [{ label: "Real time", value: -1 }];
    for (var h = 0; h < 24; h++) o.push({ label: (h % 12 === 0 ? 12 : h % 12) + (h < 12 ? " AM" : " PM"), value: h });
    return o;
})();

var WEATHERS = [{ label: "Clear", value: 1 }, { label: "Partly cloudy", value: 2 }, { label: "Cloudy", value: 3 },
                { label: "Drizzle", value: 4 }, { label: "Rain", value: 5 }, { label: "Thunderstorm", value: 6 },
                { label: "Snow", value: 7 }, { label: "Fog", value: 8 }];

var FIT = [{ label: "Fill (crop)", value: 0 }, { label: "Fit", value: 1 }, { label: "Stretch", value: 2 }];

var BUILTIN = [
    {
        id: "weather", name: "Live Weather", kind: "Live", qml: "WeatherScene.qml", thumb: "weather.png",
        desc: "The real sky outside: sun, clouds, rain, snow, storms and stars.",
        hasWeatherLine: true,
        settings: [
            { key: "city", label: "City", type: "text", def: "", hint: "Empty = detect automatically" },
            { key: "fahrenheit", label: "Temperature in °F", type: "bool", def: true },
            { key: "glassDrops", label: "Raindrops on the glass", type: "bool", def: true },
            { key: "sync", label: "Sync to the real weather in my area", type: "bool", def: true },
            { key: "weatherOverride", label: "Weather", type: "choice", def: 2, when: { key: "sync", is: [false] },
              options: WEATHERS },
            { key: "hourOverride", label: "Preview time of day", type: "choice", def: -1, options: HOURS }
        ]
    },
    {
        id: "aurora", name: "Aurora", kind: "Live", qml: "ShaderScene.qml", shader: "aurora", backdrop: "auroraland", thumb: "aurora.png",
        desc: "Northern lights over mountains and a still lake.", fps: 15, scales: [0.5, 0.7, 1.0],
        settings: [
            { key: "palette", label: "Colors", type: "choice", def: 0, options: ["Emerald", "Violet", "btogsOS cyan & orange", "Rose"] },
            { key: "speed", label: "Speed", type: "slider", def: 1.0, from: 0.2, to: 2.5, step: 0.05 },
            { key: "amount", label: "Brightness", type: "slider", def: 1.0, from: 0.3, to: 1.6, step: 0.05 }
        ]
    },
    {
        id: "fluid", name: "Fluid", kind: "Live", qml: "ShaderScene.qml", shader: "fluid", thumb: "fluid.png",
        desc: "Soft, slowly flowing color gradients. The lightest wallpaper.", fps: 12, scales: [0.35, 0.5, 0.75],
        settings: [
            { key: "palette", label: "Colors", type: "choice", def: 0, options: ["btogsOS", "Sunset", "Ocean", "Lavender", "Midnight"] },
            { key: "speed", label: "Speed", type: "slider", def: 1.0, from: 0.2, to: 3.0, step: 0.05 },
            { key: "amount", label: "Grain", type: "slider", def: 0.5, from: 0.0, to: 1.0, step: 0.05 }
        ]
    },
    {
        id: "rainywindow", name: "Rainy Window", kind: "Live", qml: "ShaderScene.qml", shader: "rainywindow", thumb: "rainywindow.png", water: true,
        desc: "City lights through a rain-covered window at night.", fps: 20, scales: [0.5, 0.75, 1.0],
        settings: [
            { key: "palette", label: "Lights", type: "choice", def: 0, options: ["Warm city", "Neon", "Cool blue"] },
            { key: "amount", label: "Rain", type: "slider", def: 0.7, from: 0.1, to: 1.0, step: 0.05 },
            { key: "speed", label: "Speed", type: "slider", def: 1.0, from: 0.3, to: 2.0, step: 0.05 },
            { key: "detail", label: "Fog on the glass", type: "slider", def: 0.6, from: 0.0, to: 1.0, step: 0.05 }
        ]
    },
    {
        id: "pond", name: "Koi Pond", kind: "Interactive", qml: "PondScene.qml", thumb: "pond.png", interactive: true,
        desc: "Move the pointer to make ripples, click to drop a pebble. The koi come to where you click.",
        settings: [
            { key: "palette", label: "Pond floor", type: "choice", def: 0, options: ["River pebbles", "Slate", "Pale sand"] },
            { key: "koi", label: "Koi", type: "slider", def: 3, from: 0, to: 4, step: 1 },
            { key: "pads", label: "Lily pads", type: "slider", def: 0.45, from: 0.0, to: 1.0, step: 0.05 },
            { key: "drops", label: "Drops from the trees", type: "slider", def: 0.35, from: 0.0, to: 2.0, step: 0.05 }
        ]
    },
    {
        id: "fireflies", name: "Fireflies", kind: "Interactive", qml: "FirefliesScene.qml", thumb: "fireflies.png", interactive: true,
        desc: "A summer night meadow. Fireflies gather around the pointer; click to make them flash and scatter.",
        settings: [
            { key: "palette", label: "Night", type: "choice", def: 0, options: ["Blue hour", "Violet"] },
            { key: "count", label: "Fireflies", type: "slider", def: 1.0, from: 0.3, to: 1.5, step: 0.05, percent: true }
        ]
    },
    {
        id: "sand", name: "Zen Garden", kind: "Interactive", qml: "SandScene.qml", thumb: "sand.png", interactive: true,
        desc: "Raked sand around mossy stones. Drag to rake, click to rake circles. Uses no power while you don't touch it.",
        settings: [
            { key: "palette", label: "Sand", type: "choice", def: 0, options: ["Warm", "White gravel", "Dark slate"] },
            { key: "tool", label: "Tool (Interactive Mode)", type: "choice", def: 0, options: ["Rake", "Smoothing board"] },
            { key: "petals", label: "Cherry petals", type: "slider", def: 0.5, from: 0.0, to: 1.0, step: 0.05 },
            { key: "finger", label: "Pointer draws faint lines", type: "bool", def: true },
            { key: "spacing", label: "Rake width", type: "slider", def: 1.0, from: 0.6, to: 1.6, step: 0.05 }
        ]
    }
];

var USER_SETTINGS = {
    video: [
        { key: "fit", label: "Fit", type: "choice", def: 0, options: FIT },
        { key: "speed", label: "Playback speed", type: "slider", def: 1.0, from: 0.25, to: 2.0, step: 0.05 },
        { key: "dim", label: "Dim", type: "slider", def: 0.0, from: 0.0, to: 0.7, step: 0.05 }
    ],
    image: [
        { key: "fit", label: "Fit", type: "choice", def: 0, options: FIT },
        { key: "slowZoom", label: "Slow zoom (Ken Burns)", type: "bool", def: false },
        { key: "dim", label: "Dim", type: "slider", def: 0.0, from: 0.0, to: 0.7, step: 0.05 }
    ]
};

var CLOCK_STYLES = [
    { id: "lock", name: "Lock screen" },
    { id: "mond", name: "Mond" },
    { id: "analog", name: "Analog" },
    { id: "stacked", name: "Stacked" },
    { id: "minimal", name: "Minimal" },
    { id: "ring", name: "Ring" }
];
var DIGITAL = ["lock", "mond", "stacked", "minimal", "ring"];

var CLOCK = [
    { key: "show", label: "Show clock", type: "bool", def: true },
    { key: "style", label: "Style", type: "clockstyle", def: "lock" },
    { key: "use24h", label: "24-hour time", type: "bool", def: false, when: { key: "style", is: DIGITAL } },
    { key: "showSeconds", label: "Show seconds", type: "bool", def: false, when: { key: "style", is: ["lock", "mond", "minimal"] } },
    { key: "analogSeconds", label: "Second hand", type: "bool", def: true, when: { key: "style", is: ["analog"] } },
    { key: "analogMarks", label: "Dial marks", type: "choice", def: 0, options: ["Ticks", "Numbers", "Dots", "None"], when: { key: "style", is: ["analog"] } },
    { key: "analogFace", label: "Dial background", type: "bool", def: true, when: { key: "style", is: ["analog"] } },
    { key: "showDate", label: "Show date", type: "bool", def: true },
    { key: "showWeather", label: "Show temperature (Live Weather)", type: "bool", def: true, when: { key: "style", is: ["lock", "mond", "stacked", "analog", "ring"] } },
    { key: "shadow", label: "Soft shadow", type: "bool", def: true },
    { key: "font", label: "Font", type: "font", def: "" },
    { key: "weight", label: "Weight", type: "choice", def: 1, options: ["Thin", "Light", "Regular", "Medium", "Semibold", "Bold"], when: { key: "style", is: ["lock", "mond", "stacked", "analog", "ring"] } },
    { key: "size", label: "Size", type: "slider", def: 1.0, from: 0.4, to: 2.0, step: 0.05, percent: true },
    { key: "offsetY", label: "Vertical position", type: "slider", def: -0.08, from: -0.4, to: 0.4, step: 0.01 },
    { key: "opacity", label: "Opacity", type: "slider", def: 0.95, from: 0.2, to: 1.0, step: 0.05, percent: true },
    { key: "color", label: "Color", type: "color", def: "#ffffff" },
    { key: "accent", label: "Accent color", type: "color", def: "#00c4de", when: { key: "style", is: ["analog", "stacked", "ring"] } }
];

// weather effects layered on top of any other wallpaper
var FX = [
    { key: "enabled", label: "Weather effects on top of this wallpaper", type: "bool", def: false },
    { key: "mode", label: "Weather", type: "choice", def: 0, when: { key: "enabled", is: [true] },
      options: [{ label: "Real weather (synced)", value: 0 }, { label: "Drizzle", value: 4 },
                { label: "Rain", value: 5 }, { label: "Thunderstorm", value: 6 }, { label: "Snow", value: 7 },
                { label: "Fog", value: 8 }] },
    { key: "intensity", label: "Strength", type: "slider", def: 1.0, from: 0.3, to: 1.5, step: 0.05, percent: true, when: { key: "enabled", is: [true] } },
    { key: "glass", label: "Raindrops on the glass", type: "bool", def: true, when: { key: "enabled", is: [true] } },
    { key: "dim", label: "Darken the wallpaper in rain and storms", type: "bool", def: true, when: { key: "enabled", is: [true] } }
];

// snow and rain interacting with the clock and desktop icons (any wallpaper with weather)
var PHYSICS = [
    { key: "snowClock", label: "Snow piles up on the clock", type: "bool", def: true },
    { key: "rainClock", label: "Rain splashes off the clock", type: "bool", def: true },
    { key: "snowIcons", label: "Snow piles up on desktop icons", type: "bool", def: true },
    { key: "rainIcons", label: "Rain bounces and drips off desktop icons", type: "bool", def: true },
    { key: "capOffset", label: "Snow height on icons", type: "slider", def: 0.12, from: 0, to: 0.4, step: 0.01 },
    { key: "snowPhysics", label: "Snow falls off (clumps, and when you move an icon)", type: "bool", def: true },
    { key: "snowTaskbar", label: "Snow piles up on the taskbar (KDE)", type: "bool", def: true },
    { key: "taskbarLift", label: "Taskbar snow position", type: "slider", def: -3, from: -12, to: 24, step: 1, unit: "px", when: { key: "snowTaskbar", is: [true] } }
];

// Interactive Mode: hands-on tools for every wallpaper
var INTERACT = [
    { key: "enabled", label: "Interactive Mode", type: "bool", def: false },
    { key: "smooth", label: "Smoother while you play (30 fps)", type: "bool", def: false, when: { key: "enabled", is: [true] } }
];
var PLAY = {
    weather: "When it snows: scoop up snow, roll it bigger, throw it or stack a snowman. When it rains: drag to wipe the glass.",
    aurora: "Hold the pointer in the sky to gather the lights, click for a shooting star.",
    fluid: "Move the pointer to stir the colors, hold to swirl them.",
    rainywindow: "Drag to wipe the window or draw in the fog. The water you push along runs down.",
    pond: "Hold to sprinkle fish food and watch the koi race for it.",
    fireflies: "Hold to catch fireflies in the jar, click to let them out.",
    sand: "Drag to rake (or smooth) the sand, click to rake circles, and drag the stones to move them."
};
function playHint(e) { return !e ? "" : PLAY[e.id] || (e.web ? "Clicks and drags go to the page." : "Turn on snow or rain under Weather effects, then pick up snow or wipe the glass."); }

// What Interactive Mode costs here (from measurements, not guesses). warn = worth a warning.
function playCost(cfg, e) {
    if (!e) return { warn: false, text: "" };
    var smooth = cfg.interact.smooth, sky = e.id === "weather" || cfg.fx.enabled;
    var tail = cfg.perf.quality > 0 ? " Set Quality to Low (Performance tab) if it stutters." : "";
    if (e.web) return { warn: true, text: "Web wallpapers run a whole browser engine: the heaviest kind, not a good idea on a Chromebook." };
    if (sky) return { warn: true, text: "Playing with snow or water uses up to about 15% more on top of weather effects, which are already the heaviest thing here. On a slow computer, turn this off when you're done playing." + tail };
    if (e.id === "sand") return { warn: true, text: "Free while you leave it alone, but raking makes your computer work hard until you stop." + tail };
    if (e.id === "fireflies") return { warn: true, text: "Uses nearly twice as much while you move the jar around, and almost nothing extra when you don't." + tail };
    if (smooth) {
        if (e.id === "pond" || e.id === "rainywindow") return { warn: true, text: "At 30 fps this uses about 60-70% more while the pointer is on the desktop. Turn off \"Smoother while you play\" on a slow computer." };
    }
    if (e.kind === "Video" || e.kind === "GIF" || e.kind === "Image") return { warn: false, text: "Costs nothing until you turn on snow or rain." };
    return { warn: false, text: "No noticeable slowdown with this wallpaper." };
}

var PERF = [
    { key: "quality", label: "Quality", type: "choice", def: 0, options: ["Low (recommended for Chromebooks)", "Balanced", "High"] },
    { key: "maxFps", label: "Max frame rate", type: "choice", def: 15,
      options: [{ label: "12 fps", value: 12 }, { label: "15 fps", value: 15 }, { label: "24 fps", value: 24 }, { label: "30 fps", value: 30 }] },
    { key: "pauseCovered", label: "Pause when a maximized or fullscreen window covers the desktop", type: "bool", def: true },
    { key: "battery", label: "On battery", type: "choice", def: 1,
      options: ["Keep running", "Lower frame rate", "Pause animation"] }
];

function defaultsOf(schema) {
    var o = {};
    for (var i = 0; i < schema.length; i++) o[schema[i].key] = schema[i].def;
    return o;
}
function withDefaults(schema, values) {
    var o = defaultsOf(schema);
    if (values) for (var k in values) o[k] = values[k];
    return o;
}

function defaults() {
    return { version: 2, active: "weather", scenes: {}, library: [], clock: defaultsOf(CLOCK), perf: defaultsOf(PERF), fx: defaultsOf(FX), physics: defaultsOf(PHYSICS), interact: defaultsOf(INTERACT) };
}

function parse(json) {
    var c = null;
    try { c = json ? JSON.parse(json) : null; } catch (e) { c = null; }
    var d = defaults();
    if (!c || typeof c !== "object") return d;
    // version 2 switched to lighter performance defaults: older saved settings get them too
    var perf = (c.version || 1) < 2 ? null : c.perf;
    return {
        version: 2,
        active: c.active || d.active,
        scenes: c.scenes || {},
        library: c.library || [],
        clock: withDefaults(CLOCK, c.clock),
        perf: withDefaults(PERF, perf),
        fx: withDefaults(FX, c.fx),
        physics: withDefaults(PHYSICS, c.physics),
        interact: withDefaults(INTERACT, c.interact)
    };
}

function fileName(path) {
    var s = decodeURIComponent(String(path));
    s = s.substring(s.lastIndexOf("/") + 1);
    var dot = s.lastIndexOf(".");
    return dot > 0 ? s.substring(0, dot) : s;
}
function isAnimated(path) { return /\.(gif|webp|apng)$/i.test(String(path)); }
function kindOfPath(path) {
    if (/(\.html?|livelyinfo\.json)$/i.test(String(path))) return "web";
    return /\.(mp4|webm|mkv|mov|m4v|avi|ogv)$/i.test(String(path)) ? "video" : "image";
}

// Lively's LivelyProperties.json -> our settings rows (values go back to the page unchanged)
function livelyToSettings(props) {
    var out = [];
    for (var key in props) {
        var p = props[key], label = p.text || key, t = String(p.type || "").toLowerCase();
        if (t === "slider") out.push({ key: key, label: label, type: "slider", def: Number(p.value), from: Number(p.min), to: Number(p.max), step: Number(p.step || 1) });
        else if (t === "checkbox") out.push({ key: key, label: label, type: "bool", def: p.value === true });
        else if (t === "dropdown") out.push({ key: key, label: label, type: "choice", def: Number(p.value || 0), options: p.items || [] });
        else if (t === "color") out.push({ key: key, label: label, type: "color", def: String(p.value || "#ffffff") });
        else if (t === "textbox") out.push({ key: key, label: label, type: "text", def: String(p.value || "") });
    }
    return out;
}
var WEB_SETTINGS = [
    { key: "__mute", label: "Mute sound", type: "bool", def: true },
    { key: "__zoom", label: "Zoom", type: "slider", def: 1.0, from: 0.5, to: 2.0, step: 0.05 }
];

// every selectable wallpaper (built-ins first, then the user's own files)
function entries(cfg) {
    var out = BUILTIN.slice();
    var lib = cfg && cfg.library ? cfg.library : [];
    for (var i = 0; i < lib.length; i++) {
        var u = lib[i];
        if (u.kind === "web") {
            out.push({
                id: u.id, name: u.name || "Web wallpaper", kind: "Web", qml: "WebScene.qml",
                path: u.path, user: true, web: true, interactive: true, thumb: u.thumb || "",
                desc: (u.desc ? u.desc + "  " : "") + "(Lively web wallpaper, needs Qt WebEngine; heavier than the built-in ones)",
                settings: (u.props || []).concat(WEB_SETTINGS)
            });
            continue;
        }
        out.push({
            id: u.id, name: u.name || fileName(u.path), kind: u.kind === "video" ? "Video" : (isAnimated(u.path) ? "GIF" : "Image"),
            qml: u.kind === "video" ? "VideoScene.qml" : "ImageScene.qml",
            path: u.path, user: true, video: u.kind === "video",
            thumb: u.kind === "video" ? "" : u.path,
            desc: decodeURIComponent(String(u.path)).replace("file://", ""),
            settings: USER_SETTINGS[u.kind === "video" ? "video" : "image"]
        });
    }
    return out;
}

function entry(cfg, id) {
    var all = entries(cfg);
    for (var i = 0; i < all.length; i++) if (all[i].id === id) return all[i];
    return all[0];
}

function settingsFor(cfg, e) {
    if (!e) return {};
    return withDefaults(e.settings || [], cfg.scenes ? cfg.scenes[e.id] : null);
}

function optionValue(opt, index) {
    return (typeof opt === "object" && opt !== null) ? opt.value : index;
}
function optionLabel(opt) {
    return (typeof opt === "object" && opt !== null) ? opt.label : opt;
}
