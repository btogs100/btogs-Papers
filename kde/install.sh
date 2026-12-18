#!/bin/sh
# btogs Papers for btogsOS (KDE Plasma 6)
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
    rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-workspace/env/btogs-papers.sh"
    rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps/btogs-papers.svg" "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps/btogs-papers.png"
    echo "Removed btogs Papers."
    exit 0
fi

# the older single-purpose weather wallpaper is replaced by this one
kpackagetool6 -t Plasma/Wallpaper -l 2>/dev/null | grep -q com.btogs.weatherwall && \
    kpackagetool6 -t Plasma/Wallpaper -r com.btogs.weatherwall >/dev/null 2>&1 || true

if kpackagetool6 -t Plasma/Wallpaper -l 2>/dev/null | grep -q "$ID"; then
    kpackagetool6 -t Plasma/Wallpaper -u "$DIR/package" && echo "Updated btogs Papers."
else
    kpackagetool6 -t Plasma/Wallpaper -i "$DIR/package" && echo "Installed btogs Papers."
fi

ICONDIR="$DIR/icons"
# app icon (used by the menu entry and the wallpaper chooser)
ICONS="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor"
mkdir -p "$ICONS/scalable/apps" "$ICONS/256x256/apps"
cp "$ICONDIR/btogs-papers.svg" "$ICONS/scalable/apps/btogs-papers.svg"
cp "$ICONDIR/btogs-papers.png" "$ICONS/256x256/apps/btogs-papers.png"
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t "$ICONS" 2>/dev/null || true

mkdir -p "$APPS"
cp "$DIR/btogs-live-wallpapers.desktop" "$APPS/"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS" >/dev/null 2>&1 || true
echo "Added 'btogs Papers' to the app menu."

# Adding a Lively web wallpaper reads its LivelyInfo.json / LivelyProperties.json from the
# settings window; Qt only allows QML to read local files when this is set (from next login).
ENVD="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-workspace/env"
mkdir -p "$ENVD"
printf '%s\n' '# btogs Papers: lets the wallpaper settings read Lively wallpapers'"'"' info files' 'export QML_XHR_ALLOW_FILE_READ=1' > "$ENVD/btogs-papers.sh"

if ! ls /usr/lib/*/qt6/qml/QtWebEngine >/dev/null 2>&1 && ! ls /usr/lib/qt6/qml/QtWebEngine >/dev/null 2>&1; then
    echo "Tip: for Lively web wallpapers run:  sudo apt install qml6-module-qtwebengine   (Arch: sudo pacman -S qt6-webengine)"
fi
if ! ls /usr/lib/*/qt6/qml/QtMultimedia >/dev/null 2>&1 && ! ls /usr/lib/qt6/qml/QtMultimedia >/dev/null 2>&1; then
    echo "Tip: for your own video wallpapers run:  sudo apt install qml6-module-qtmultimedia"
fi

if [ "$1" = "--set" ]; then
    dbus-send --session --dest=org.kde.plasmashell --type=method_call /PlasmaShell \
        org.kde.PlasmaShell.evaluateScript \
        string:"desktops().forEach(function(d){ d.wallpaperPlugin = '$ID'; })" \
        && echo "Set as your wallpaper." \
        || echo "Couldn't switch automatically: right-click the desktop > Desktop and Wallpaper > Wallpaper type > btogs Papers."
else
    echo "Now open 'btogs Papers' from the app menu, or right-click the desktop > Desktop and Wallpaper."
fi
