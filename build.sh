#!/bin/sh
# Assemble the KDE and Budgie packages into dist/
set -e
cd "$(dirname "$0")"
rm -rf dist && mkdir -p dist
K=dist/btogs-papers-kde
B=dist/btogs-papers-budgie
# KDE
mkdir -p $K
cp -r kde/package $K/
cp -r ui/core $K/package/contents/ui/core
cp -r shaders previews $K/package/contents/
cp kde/install.sh kde/btogs-live-wallpapers.desktop $K/
cp -r ui/icons $K/icons
# Budgie
mkdir -p $B/ui
cp -r ui/core $B/ui/core
cp budgie/Renderer.qml budgie/BackgroundWindow.qml budgie/GalleryApp.qml $B/ui/
cp -r ui/icons $B/ui/icons
cp -r shaders previews $B/
cp budgie/install.sh budgie/livewall budgie/covered-helper.py $B/
# Ubuntu / GNOME
U=dist/btogs-papers-ubuntu
mkdir -p $U/ui
cp -r ui/core $U/ui/core
cp gnome/ui/Renderer.qml gnome/ui/BackgroundWindow.qml gnome/ui/GalleryApp.qml $U/ui/
cp -r ui/icons $U/ui/icons
cp -r shaders previews $U/
cp -r gnome/extension gnome/look-extension $U/
cp gnome/install.sh gnome/livewall gnome/btogs-look gnome/btogsos-wallpaper.jpg $U/
cp kde/README.md $K/; cp budgie/README.md $B/; cp gnome/README.md $U/
# sources for all
for d in $K $B $U; do mkdir -p $d/source; cp -r shader-src build-shaders.sh $d/source/; done
echo built
