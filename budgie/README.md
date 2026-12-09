# Live Wallpapers for btogsOS Arch edition (Budgie 10.10, Wayland/labwc)

Same wallpapers and gallery as the KDE edition, as a small engine + app.

## Install
    ./install.sh              # adds qt6-declarative, qt6-wayland, layer-shell-qt (asks about video support)
    ./install.sh --remove     # uninstall, brings back the normal wallpaper

Then open **Live Wallpapers** from the Budgie menu. Changes apply instantly. The engine starts at login.

## Commands
    livewall app | start | stop | restart | status

## How it works
- The engine draws on the Wayland *background* layer; Budgie Desktop View's icons sit above it.
- Budgie's normal wallpaper program (swaybg) is paused while Live Wallpapers runs; `livewall stop` brings it back.
- A tiny helper (libxfce4windowing, already part of Budgie) pauses the wallpaper under maximized/fullscreen windows.
- Snow-on-icons is KDE-only for now (Budgie's icons live in a separate program).
- Logs: $XDG_RUNTIME_DIR/btogs-livewallpapers/engine.log

Weather data: Open-Meteo.com (CC BY 4.0).
