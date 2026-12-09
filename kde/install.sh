#!/bin/sh
# Live Wallpapers for btogsOS (KDE Plasma 6)
#   ./install.sh          install or update
#   ./install.sh --set    install and switch every desktop to it now
#   ./install.sh --remove uninstall
set -e
ID=com.btogs.livewallpapers
DIR="$(cd "$(dirname "$0")" && pwd)"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"

command -v kpackagetool6 >/dev/null 2>&1 || { echo "kpackagetool6 not found: this needs KDE Plasma 6." >&2; exit 1; }

if [ "$1" = "--remove" ]; then
    kpackagetool6 -t Plasma/Wallpaper -r "$ID" || true
    rm -f "$APPS/btogs-live-wallpapers.desktop"
    echo "Removed Live Wallpapers."
    exit 0
fi

# the older single-purpose weather wallpaper is replaced by this one
kpackagetool6 -t Plasma/Wallpaper -l 2>/dev/null | grep -q com.btogs.weatherwall && \
    kpackagetool6 -t Plasma/Wallpaper -r com.btogs.weatherwall >/dev/null 2>&1 || true

if kpackagetool6 -t Plasma/Wallpaper -l 2>/dev/null | grep -q "$ID"; then
    kpackagetool6 -t Plasma/Wallpaper -u "$DIR/package" && echo "Updated Live Wallpapers."
else
    kpackagetool6 -t Plasma/Wallpaper -i "$DIR/package" && echo "Installed Live Wallpapers."
fi

mkdir -p "$APPS"
cp "$DIR/btogs-live-wallpapers.desktop" "$APPS/"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS" >/dev/null 2>&1 || true
echo "Added 'Live Wallpapers' to the app menu."

if ! ls /usr/lib/*/qt6/qml/QtMultimedia >/dev/null 2>&1 && ! ls /usr/lib/qt6/qml/QtMultimedia >/dev/null 2>&1; then
    echo "Tip: for your own video wallpapers run:  sudo apt install qml6-module-qtmultimedia"
fi

if [ "$1" = "--set" ]; then
    dbus-send --session --dest=org.kde.plasmashell --type=method_call /PlasmaShell \
        org.kde.PlasmaShell.evaluateScript \
        string:"desktops().forEach(function(d){ d.wallpaperPlugin = '$ID'; })" \
        && echo "Set as your wallpaper." \
        || echo "Couldn't switch automatically: right-click the desktop > Desktop and Wallpaper > Wallpaper type > Live Wallpapers."
else
    echo "Now open 'Live Wallpapers' from the app menu, or right-click the desktop > Desktop and Wallpaper."
fi
