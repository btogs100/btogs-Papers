# Live Wallpapers + btogsOS look for Ubuntu (GNOME 46-49 / Ubuntu 24.04 and newer)

## Install
    ./install.sh              # asks for your password to add ~20 MB of Qt pieces
Then **log out and back in once** (GNOME only loads new extensions at login).
Open **Live Wallpapers** from your apps to pick and customize a wallpaper.

The installer offers the **btogsOS look**: dark mode, cyan accents (Yaru prussian-green on 24.04,
teal accent on newer GNOME), floating bottom dock that hides when a window needs the space,
dark-glass top bar with cyan/orange accents, and the btogsOS wallpaper on the lock screen.

## Commands
    livewall app | start | stop | status
    btogs-look apply | revert        # revert puts every setting back exactly as it was
    ./install.sh --remove            # uninstall everything

## How it works
- A GNOME Shell extension runs the wallpaper engine (a small Qt program) and shows a live
  copy of it inside GNOME's own background, under your windows and desktop icons.
  The engine window is kept minimized and hidden from Alt+Tab, the overview and the dock.
- The wallpaper pauses completely while a maximized or fullscreen window covers the desktop.
- Snow-on-icons is KDE-only (Ubuntu's desktop icons are a separate program).
- Logs: $XDG_RUNTIME_DIR/btogs-livewallpapers/engine.log

Weather data: Open-Meteo.com (CC BY 4.0).
