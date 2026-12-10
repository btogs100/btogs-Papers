#!/bin/sh
# btogs Papers + btogsOS look for Ubuntu (GNOME 46-49: Ubuntu 24.04 and newer)
#   ./install.sh           install (asks for your password to add the Qt pieces)
#   ./install.sh --remove  uninstall and restore your original look
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
APPDIR="${XDG_DATA_HOME:-$HOME/.local/share}/btogs-livewallpapers"
EXTDIR="${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions"
CFGDIR="${XDG_CONFIG_HOME:-$HOME/.config}/btogs-livewallpapers"
BIN="$HOME/.local/bin"
APPS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
UUID=btogs-live-wallpapers@btogs
LOOK=btogsos-look@btogs

# turn GNOME Shell extensions on/off by talking to the shell directly (works even when
# the gnome-extensions helper isn't available); falls back to gnome-extensions
shell_ext() {   # shell_ext Enable|Disable uuid
    gdbus call --session --dest org.gnome.Shell --object-path /org/gnome/Shell \
        --method "org.gnome.Shell.Extensions.${1}Extension" "$2" 2>/dev/null | grep -q true
}

enable_ext() {
    # a previously turned-off extension sits in disabled-extensions, which wins: clear it
    dis=$(gsettings get org.gnome.shell disabled-extensions 2>/dev/null)
    case "$dis" in *"'$1'"*)
        new=$(printf '%s' "$dis" | sed -e "s/'$1', //" -e "s/, '$1'//" -e "s/'$1'//")
        gsettings set org.gnome.shell disabled-extensions "$new" ;;
    esac
    shell_ext Enable "$1" && return 0
    gnome-extensions enable "$1" 2>/dev/null && return 0
    cur=$(gsettings get org.gnome.shell enabled-extensions)
    case "$cur" in *"$1"*) return 0 ;; esac
    if [ "$cur" = "@as []" ]; then new="['$1']"; else new=$(printf '%s' "$cur" | sed "s/]\$/, '$1']/"); fi
    gsettings set org.gnome.shell enabled-extensions "$new"
}

if [ "$1" = "--remove" ]; then
    shell_ext Disable "$UUID" || gnome-extensions disable "$UUID" 2>/dev/null || true
    [ -x "$BIN/btogs-look" ] && "$BIN/btogs-look" revert || true
    rm -rf "$EXTDIR/$UUID" "$EXTDIR/$LOOK" "$APPDIR" "$BIN/livewall" "$BIN/btogs-look" "$APPS/btogs-live-wallpapers.desktop"
    echo "Removed. (Your wallpaper settings in $CFGDIR were kept.)"
    rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps/btogs-papers.svg" "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps/btogs-papers.png"
    exit 0
fi

major=$(gnome-shell --version 2>/dev/null | sed 's/[^0-9.]//g' | cut -d. -f1)
if [ -z "$major" ] || [ "$major" -lt 46 ]; then
    echo "This needs GNOME 46 or newer (Ubuntu 24.04+). Found: $(gnome-shell --version 2>/dev/null)" >&2
    exit 1
fi

echo "== Installing the Qt pieces btogs Papers needs (about 20 MB download) =="
sudo apt install -y --no-install-recommends qml-qt6 qml6-module-qtquick qml6-module-qtquick-controls \
    qml6-module-qtquick-layouts qml6-module-qtquick-window qml6-module-qtquick-dialogs \
    qml6-module-qtquick-templates qml6-module-qtqml-workerscript qml6-module-qtqml \
    qml6-module-qtqml-models qt6-wayland

printf "Also add support for your own VIDEO wallpapers? (a few MB more) [y/N] "
read -r ans
case "$ans" in y|Y|yes) sudo apt install -y --no-install-recommends qml6-module-qtmultimedia ;; esac

echo "== Copying files =="
rm -rf "$APPDIR" "$EXTDIR/$UUID" "$EXTDIR/$LOOK"
mkdir -p "$APPDIR" "$EXTDIR" "$CFGDIR" "$BIN" "$APPS"
cp -r "$DIR/ui" "$DIR/shaders" "$DIR/previews" "$DIR/btogsos-wallpaper.jpg" "$APPDIR/"
cp -r "$DIR/extension" "$EXTDIR/$UUID"
cp -r "$DIR/look-extension" "$EXTDIR/$LOOK"
cp "$DIR/livewall" "$DIR/btogs-look" "$BIN/"
chmod +x "$BIN/livewall" "$BIN/btogs-look"
[ -s "$CFGDIR/config.json" ] || echo '{"active":"weather"}' > "$CFGDIR/config.json"
rm -f "$CFGDIR/off"

cat > "$APPS/btogs-live-wallpapers.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=btogs Papers
GenericName=Wallpaper gallery
Comment=Live weather, aurora, fluid, rainy window, your own videos and GIFs
Exec=$BIN/livewall app
Icon=btogs-papers
Categories=Settings;DesktopSettings;
Keywords=wallpaper;live;lively;animated;weather;video;gif;btogs;
DESK
ICONDIR="$DIR/ui/icons"
# app icon (used by the menu entry and the wallpaper chooser)
ICONS="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor"
mkdir -p "$ICONS/scalable/apps" "$ICONS/256x256/apps"
cp "$ICONDIR/btogs-papers.svg" "$ICONS/scalable/apps/btogs-papers.svg"
cp "$ICONDIR/btogs-papers.png" "$ICONS/256x256/apps/btogs-papers.png"
command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t "$ICONS" 2>/dev/null || true
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$APPS" >/dev/null 2>&1 || true

gsettings set org.gnome.shell disable-user-extensions false
enable_ext "$UUID"

printf "Apply the btogsOS look too (dark mode, cyan accents, bottom dock, btogsOS top bar)? [Y/n] "
read -r ans
case "$ans" in n|N|no) ;; *) "$BIN/btogs-look" apply ;; esac

echo
echo "Done! Log out and back in once (GNOME only loads new extensions at login)."
echo "Then open 'btogs Papers' from your apps to pick a wallpaper."
echo "Turn it off: livewall stop    Undo the look: btogs-look revert    Uninstall: ./install.sh --remove"
