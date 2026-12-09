#!/bin/sh
# Live Wallpapers for btogsOS Arch edition (Budgie 10.10 / labwc)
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
    echo "Removed Live Wallpapers (your settings in ~/.config/btogs-livewallpapers were kept)."
    exit 0
fi

echo "== Installing the Qt pieces Live Wallpapers needs (about 45 MB) =="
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
Name=Live Wallpapers
GenericName=Wallpaper gallery
Comment=Live weather, aurora, fluid, rainy window, your own videos and GIFs
Exec=$BIN/livewall app
Icon=preferences-desktop-wallpaper
Categories=Settings;DesktopSettings;
Keywords=wallpaper;live;lively;animated;weather;video;gif;
DESK

cat > "$AUTO/btogs-live-wallpapers-engine.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=Live Wallpapers engine
Exec=$BIN/livewall start
NoDisplay=true
X-GNOME-Autostart-enabled=true
DESK

command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS" >/dev/null 2>&1 || true

"$BIN/livewall" start
echo
echo "Done. Open 'Live Wallpapers' from the Budgie menu to pick and customize your wallpaper."
echo "It starts by itself when you log in. To turn it off: livewall stop   (uninstall: ./install.sh --remove)"
