# Live Wallpapers for btogsOS (KDE Plasma 6)

A Lively-style live wallpaper gallery built into Plasma.

**Built in:** Live Weather (real sky, rain, snow, storms, stars; snow piles on your icons),
Aurora, Fluid, Rainy Window. **Your own:** videos (mp4/webm/mkv/mov), GIFs, animated WebP, pictures.
**Clock:** customizable lock-screen style clock over any wallpaper.

## Install
    ./install.sh --set        # install + switch to it now
    ./install.sh              # install only
    ./install.sh --remove     # uninstall

Open **Live Wallpapers** from the app menu (or right-click the desktop > Desktop and Wallpaper).
Pick a wallpaper, customize it, press Apply.

Video wallpapers need one extra package: `sudo apt install qml6-module-qtmultimedia`
If the wallpaper type doesn't show up: `systemctl --user restart plasma-plasmashell`

## Performance
Pauses completely under maximized/fullscreen windows. On battery it lowers the frame rate (or pauses: see Performance tab).
Lightest to heaviest: Fluid, Live Weather (clear), Aurora, Rainy Window, Live Weather (rain/snow), videos.

Weather data: Open-Meteo.com (CC BY 4.0).
