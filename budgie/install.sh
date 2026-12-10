#!/bin/sh
# btogs Papers for btogsOS Arch edition (Budgie 10.10 / labwc)
#   ./install.sh           install (asks for your password to add a few Qt packages)
#   ./install.sh --remove  uninstall and bring back the normal wallpaper
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
APPDIR="${XDG_DATA_HOME:-$HOME/.local/share}/btogs-livewallpapers"
BIN="$HOME/.local/bin"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
AUTO="${XDG_CONFIG_HOME:-$HOME/.config}/autostart"

if [ "$1" = "--remove" ]; then
    [ -x "$BIN/livewall" ] && "$BIN/livewall" stop || true
    rm -rf "$APPDIR" "$BIN/livewall" "$APPS/btogs-live-wallpapers.desktop" "$AUTO/btogs-live-wallpapers-engine.desktop"
    echo "Removed btogs Papers (your settings in ~/.config/btogs-livewallpapers were kept)."
    rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps/btogs-papers.svg" "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps/btogs-papers.png"
    exit 0
fi

echo "== Installing the Qt pieces btogs Papers needs (about 45 MB) =="
sudo pacman -S --needed qt6-declarative qt6-wayland layer-shell-qt

printf "Also add support for your own VIDEO wallpapers? (about 40 MB more) [y/N] "
read -r ans
case "$ans" in
    y|Y|yes) sudo pacman -S --needed qt6-multimedia qt6-multimedia-ffmpeg ;;
esac

echo "== Copying files =="
rm -rf "$APPDIR"
mkdir -p "$APPDIR" "$BIN" "$APPS" "$AUTO"
cp -r "$DIR/ui" "$DIR/shaders" "$DIR/previews" "$APPDIR/"
cp "$DIR/covered-helper.py" "$APPDIR/"
cp "$DIR/livewall" "$BIN/livewall"
chmod +x "$BIN/livewall"

cat > "$APPS/btogs-live-wallpapers.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=btogs Papers
GenericName=Wallpaper gallery
Comment=Live weather, aurora, fluid, rainy window, your own videos and GIFs
Exec=$BIN/livewall app
Icon=btogs-papers
Categories=Settings;DesktopSettings;
Keywords=wallpaper;live;lively;animated;weather;video;gif;
DESK

cat > "$AUTO/btogs-live-wallpapers-engine.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=btogs Papers engine
Exec=$BIN/livewall start
NoDisplay=true
X-GNOME-Autostart-enabled=true
DESK

ICONDIR="$DIR/ui/icons"
# app icon (used by the menu entry and the wallpaper chooser)
ICONS="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor"
mkdir -p "$ICONS/scalable/apps" "$ICONS/256x256/apps"
cp "$ICONDIR/btogs-papers.svg" "$ICONS/scalable/apps/btogs-papers.svg"
cp "$ICONDIR/btogs-papers.png" "$ICONS/256x256/apps/btogs-papers.png"
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t "$ICONS" 2>/dev/null || true
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS" >/dev/null 2>&1 || true

"$BIN/livewall" start
echo
echo "Done. Open 'btogs Papers' from the Budgie menu to pick and customize your wallpaper."
echo "It starts by itself when you log in. To turn it off: livewall stop   (uninstall: ./install.sh --remove)"
