#!/usr/bin/env python3
"""Tells the Live Wallpapers engine when a maximized or fullscreen window covers
the desktop, so it can pause. Uses libxfce4windowing (already part of Budgie 10.10).
Writes "1" or "0" to the file given as the first argument. Exits quietly if the
libraries aren't available (the wallpaper then simply never pauses)."""
import os
import sys

path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "btogs-livewallpapers-covered")

try:
    import gi
    gi.require_version("Gtk", "3.0")
    gi.require_version("Libxfce4windowing", "0.0")
    from gi.repository import Gtk, GLib, Libxfce4windowing as W
except Exception as e:  # noqa: BLE001
    sys.stderr.write("covered-helper: windowing library not available (%s); pausing disabled\n" % e)
    sys.exit(0)

Gtk.init([])
screen = W.Screen.get_default()
last = [None]


def active_workspace():
    try:
        for group in screen.get_workspace_manager().list_workspace_groups():
            ws = group.get_active_workspace()
            if ws is not None:
                return ws
    except Exception:  # noqa: BLE001
        pass
    return None


def check(*_args):
    covered = False
    current = active_workspace()
    for w in screen.get_windows() or []:
        try:
            if w.is_minimized() or w.is_skip_tasklist():
                continue
            ws = w.get_workspace()
            if current is not None and ws is not None and ws != current:
                continue
            if w.is_maximized() or w.is_fullscreen():
                covered = True
                break
        except Exception:  # noqa: BLE001
            continue
    if covered != last[0]:
        last[0] = covered
        try:
            with open(path, "w") as f:
                f.write("1" if covered else "0")
        except OSError:
            pass
    return False


def watch(win):
    try:
        win.connect("state-changed", lambda *a: GLib.idle_add(check))
        win.connect("workspace-changed", lambda *a: GLib.idle_add(check))
    except Exception:  # noqa: BLE001
        pass


def on_opened(_screen, win):
    watch(win)
    GLib.idle_add(check)


for w in screen.get_windows() or []:
    watch(w)
screen.connect("window-opened", on_opened)
screen.connect("window-closed", lambda *a: GLib.idle_add(check))
screen.connect("active-window-changed", lambda *a: GLib.idle_add(check))
try:
    screen.get_workspace_manager().connect("workspace-activated", lambda *a: GLib.idle_add(check))
except Exception:  # noqa: BLE001
    pass
GLib.timeout_add_seconds(5, lambda: (check(), True)[1])   # safety net
check()
Gtk.main()
