# btogs Papers

A Lively-style live wallpaper app for **btogsOS** (KDE Plasma and Budgie editions) and **Ubuntu** (GNOME),
built to barely touch performance on a 4 GB, 1.1 GHz Chromebook.

**Website:** https://btogs100.github.io/btogs-Papers/

![Gallery](docs/screenshots/gallery.png)

## Wallpapers
- **Live Weather**: the real sky outside (synced to your area's weather, or pick a fixed weather), following the real sun and moon. Ray-marched clouds,
  rain with drops on the glass, snow, fog, thunderstorms, stars. On KDE, snow piles up on your desktop icons.
- **Aurora**: northern lights over mountains and a still lake
- **Fluid**: soft flowing gradients (includes btogsOS cyan + orange). The lightest one.
- **Rainy Window**: city lights through fogged glass with sliding raindrops
- **Interactive** (they react to your pointer on the desktop, like Lively's):
  - **Koi Pond**: real wave physics. The pointer leaves a wake, a click drops a pebble, koi come to where you click
  - **Fireflies**: a night meadow; fireflies gather around the pointer and scatter in a flash when you click
  - **Zen Garden**: drag to rake the sand, click to rake circles. Draws nothing while you don't touch it
  - **Lively web wallpapers**: unzip one and add its `index.html` or `LivelyInfo.json`. Its settings
    (LivelyProperties.json) show up in the gallery, and the pointer is passed to the page. Needs Qt WebEngine
    (`sudo apt install qml6-module-qtwebengine`, Arch: `sudo pacman -S qt6-webengine`) and is heavier than the built-ins.
  - Pointer support: KDE (always; icons, selection and menus keep working), Ubuntu (through the GNOME extension),
    Budgie (only where Budgie's desktop icons don't cover the wallpaper; otherwise they animate on their own)
- **Interactive Mode** (off by default; the gallery warns you where it costs performance):
  - **Snow**, on any wallpaper with snow: scoop it up, roll it bigger, throw it at your icons to knock their snow off,
    or stack balls into a snowman
  - **Rain**: drag to wipe the drops off the glass; on Rainy Window you can draw in the fog
  - **Zen Garden**: a wooden rake or smoothing board, and stones you can carry around
  - **Koi Pond**: sprinkle fish food. **Fireflies**: catch them in a jar. **Aurora**: gather the lights, shooting stars. **Fluid**: stir the colors
  - On KDE, icons, widgets and menus keep working; dragging on the empty desktop plays instead of selecting
- **Your own**: videos, GIFs, animated WebP, pictures
- **Weather effects on any wallpaper**: rain, snow, fog and lightning layered over Aurora, Fluid, Rainy Window
  or your own videos, either **synced to the real weather in your area** or a fixed weather
- **Snow & rain physics**: snow piles up on the clock's letters and your desktop icons (and melts later);
  rain splashes and bounces off them
- **Clock faces** over any wallpaper: Lock screen, Mond (Rainmeter style), Analog, Stacked, Minimal, Ring,
  each with its own options (font, weight, size, position, color, accent, dial marks, second hand...)

![Interactive wallpapers: Koi Pond, Fireflies, Zen Garden](docs/screenshots/interactive.png)

![Clock faces](docs/screenshots/clocks.png)

![Weather effects](docs/screenshots/weather-effects.png)

![Snow and rain physics](docs/screenshots/physics.png)

## Install
Download the package for your system from [Releases](../../releases) (or build it, below), unpack, and run `./install.sh`.

| System | Package | Notes |
|---|---|---|
| btogsOS KDE (Plasma 6) | `btogs-papers-kde` | `./install.sh --set` installs and switches to it |
| btogsOS Arch (Budgie 10.10) | `btogs-papers-budgie` | adds `qt6-declarative qt6-wayland layer-shell-qt` |
| Ubuntu 24.04+ (GNOME 46-49) | `btogs-papers-ubuntu` | log out/in once; optional btogsOS look (`btogs-look apply/revert`) |

Each package has its own README with details.

![Ubuntu with the btogsOS look](docs/screenshots/ubuntu.png)

## Why it's light
- The expensive sky and clouds are rendered into an image every few minutes; each frame is one cheap pass.
- Frame rate follows the content: 2 fps for a clear sky, up to 24 fps only for rain/snow.
- Everything pauses while a maximized/fullscreen window covers the desktop, and slows down on battery.
- No browser engine. On KDE it runs inside Plasma itself.

## How each edition works
- **KDE**: a Plasma 6 wallpaper plugin; its settings page is the gallery.
- **Budgie (Wayland/labwc)**: an engine drawing on the wlr-layer-shell background layer (below Budgie Desktop View's
  icons), plus a gallery app. swaybg is paused while it runs.
- **GNOME**: a Shell extension launches the engine, keeps its window minimized and shows a live copy of it inside
  GNOME's own background (the approach pioneered by [Hanabi](https://github.com/jeffshee/gnome-ext-hanabi)).

## Repository layout
```
ui/core/         shared QML: wallpapers, clock, gallery, settings (catalog.js = wallpaper list + config format)
shader-src/      GLSL sources  ->  shaders/ (compiled .qsb, built for Qt 6.4+)
kde/ budgie/ gnome/   per-desktop wrappers and installers
test/            render harness used for screenshots and thumbnails
build.sh         assembles dist/ packages      build-shaders.sh   recompiles shaders (needs Qt's qsb)
```

## Build
```sh
./build.sh                     # -> dist/btogs-papers-{kde,budgie,ubuntu}/
./build-shaders.sh             # only after editing shader-src/ (pip install pyside6 gives pyside6-qsb)
```
Publishing a GitHub Release (Releases > Draft a new release > tag `v1.0`) builds the packages and attaches them to it.

![Live Weather](docs/screenshots/weather.png)

Weather data by [Open-Meteo.com](https://open-meteo.com) (CC BY 4.0). License: GPL-3.0 (see LICENSE).
