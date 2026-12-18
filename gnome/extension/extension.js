// btogs Papers for btogsOS: GNOME Shell 46-49.
//
// How it works: the wallpaper engine (a small Qt program) runs as a normal Wayland
// window that this extension launches and keeps minimized. A live copy
// (Clutter.Clone) of that window is placed inside GNOME's own background actors,
// so it sits under every window and under the desktop icons. The engine window
// is filtered out of Alt+Tab, the overview and the dock.
// The approach follows the one pioneered by the Hanabi extension.

import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Meta from 'gi://Meta';
import Shell from 'gi://Shell';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as Background from 'resource:///org/gnome/shell/ui/background.js';
import * as Workspace from 'resource:///org/gnome/shell/ui/workspace.js';
import * as WorkspaceThumbnail from 'resource:///org/gnome/shell/ui/workspaceThumbnail.js';
import * as Config from 'resource:///org/gnome/shell/misc/config.js';
import {Extension, InjectionManager} from 'resource:///org/gnome/shell/extensions/extension.js';

const TAG = '@btogs-livewallpapers!';
const SHELL_MAJOR = parseInt(Config.PACKAGE_VERSION.split('.')[0]);
const MAX_RESTARTS = 5;

const isEngineWindow = w => {
    try {
        return !!w && typeof w.title === 'string' && w.title.startsWith(TAG);
    } catch (e) {
        return false;
    }
};
const engineIndex = w => {
    const n = parseInt(String(w.title).substring(TAG.length));
    return isNaN(n) ? 0 : n;
};
const log = msg => console.log(`[btogs-livewallpapers] ${msg}`);

function findQml() {
    for (const p of ['qml6', 'qml']) {
        const found = GLib.find_program_in_path(p);
        if (found)
            return found;
    }
    for (const p of ['/usr/lib/qt6/bin/qml', '/usr/lib/x86_64-linux-gnu/qt6/bin/qml', '/usr/lib64/qt6/bin/qml']) {
        if (GLib.file_test(p, GLib.FileTest.IS_EXECUTABLE))
            return p;
    }
    return null;
}

// ---------------------------------------------------------------- engine process
class Engine {
    constructor(argv, env, logPath) {
        this._argv = argv;
        this._env = env;
        this._logPath = logPath;
        this._client = null;
        this._proc = null;
        this._stopping = false;
        this._restarts = 0;
        this._restartId = 0;
    }

    start() {
        this._stopping = false;
        try {
            const launcher = new Gio.SubprocessLauncher({flags: Gio.SubprocessFlags.NONE});
            for (const [k, v] of Object.entries(this._env))
                launcher.setenv(k, v, true);
            launcher.set_stdout_file_path(this._logPath);
            launcher.set_stderr_file_path(this._logPath);

            if (!Meta.is_wayland_compositor()) {
                this._proc = launcher.spawnv(this._argv);
            } else if (SHELL_MAJOR >= 49) {
                this._client = Meta.WaylandClient.new_subprocess(global.context, launcher, this._argv);
                this._proc = this._client.get_subprocess();
            } else {
                this._client = Meta.WaylandClient.new(global.context, launcher);
                this._proc = this._client.spawnv(global.display, this._argv);
            }
            if (launcher.close)
                launcher.close();
        } catch (e) {
            log(`could not start the engine: ${e}`);
            this._proc = null;
            return;
        }
        log('engine started');
        const proc = this._proc;
        proc.wait_async(null, () => {
            if (this._proc !== proc)
                return;
            this._proc = null;
            if (!this._stopping)
                this._scheduleRestart();
        });
    }

    _scheduleRestart() {
        if (this._restarts >= MAX_RESTARTS) {
            log('engine keeps stopping; giving up until the extension is re-enabled');
            return;
        }
        this._restarts++;
        this._restartId = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 3 * this._restarts, () => {
            this._restartId = 0;
            this.start();
            return GLib.SOURCE_REMOVE;
        });
    }

    owns(window) {
        try {
            return !!this._client && this._client.owns_window(window);
        } catch (e) {
            return false;
        }
    }

    hideFromLists(window) {
        try {
            if (this._client && this._client.hide_from_window_list)
                this._client.hide_from_window_list(window);
        } catch (e) {
            // not available on this GNOME version: the JS filters below cover it
        }
    }

    stop() {
        log(`stopping engine (running: ${!!this._proc})`);
        this._stopping = true;
        if (this._restartId) {
            GLib.source_remove(this._restartId);
            this._restartId = 0;
        }
        try {
            this._proc?.force_exit();
        } catch (e) {
            // already gone
        }
        this._proc = null;
        this._client = null;
    }
}

// ---------------------------------------------------------------- wallpaper actor
const LiveWallpaper = GObject.registerClass(
class LiveWallpaper extends St.Widget {
    _init(backgroundActor, findEngineActor) {
        super._init({
            layout_manager: new Clutter.BinLayout(),
            x_expand: true,
            y_expand: true,
            opacity: 0,
        });
        this._bg = backgroundActor;
        this._find = findEngineActor;
        this._clone = null;
        this._pollId = 0;
        this._sourceDestroyId = 0;
        this._source = null;

        backgroundActor.layout_manager = new Clutter.BinLayout();
        backgroundActor.add_child(this);
        this.connect('destroy', () => this._cleanup());
        this._attach();
    }

    _attach() {
        const tryOnce = () => {
            const source = this._find(this._bg.monitor);
            if (!source)
                return GLib.SOURCE_CONTINUE;
            this._pollId = 0;
            this._source = source;
            this._clone = new Clutter.Clone({
                source,
                x_expand: true,
                y_expand: true,
                x_align: Clutter.ActorAlign.FILL,
                y_align: Clutter.ActorAlign.FILL,
            });
            this.add_child(this._clone);
            this._sourceDestroyId = source.connect('destroy', () => {
                this._sourceDestroyId = 0;
                this._source = null;
                if (this._clone) {
                    this._clone.destroy();
                    this._clone = null;
                }
                this.opacity = 0;
                this._pollId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 1000, tryOnce);
            });
            this.ease({opacity: 255, duration: 800, mode: Clutter.AnimationMode.EASE_OUT_QUAD});
            return GLib.SOURCE_REMOVE;
        };
        if (tryOnce() === GLib.SOURCE_CONTINUE)
            this._pollId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 1000, tryOnce);
    }

    _cleanup() {
        if (this._pollId) {
            GLib.source_remove(this._pollId);
            this._pollId = 0;
        }
        if (this._source && this._sourceDestroyId)
            this._source.disconnect(this._sourceDestroyId);
        this._sourceDestroyId = 0;
        this._source = null;
        if (this._clone) {
            this._clone.set_source(null);
            this._clone = null;
        }
    }
});

// ---------------------------------------------------------------- extension
export default class LiveWallpapersExtension extends Extension {
    enable() {
        this._injections = new InjectionManager();
        this._wallpapers = new Set();
        this._signals = [];
        this._windowSignals = new Map();
        this._allWindowActors = () => global.get_window_actors();
        this._coveredState = null;
        this._timers = [];

        const runtime = GLib.get_user_runtime_dir() || '/tmp';
        this._runDir = GLib.build_filenamev([runtime, 'btogs-livewallpapers']);
        GLib.mkdir_with_parents(this._runDir, 0o700);
        this._statePath = GLib.build_filenamev([this._runDir, 'covered']);
        this._writeCovered(false);

        try {
            this._installOverrides();
        } catch (e) {
            log(`could not hook into the shell: ${e}`);
        }

        // keep the engine window minimized and track cover state
        this._connect(global.window_manager, 'map', (_wm, actor) => this._onMap(actor));
        for (const actor of this._allWindowActors())
            this._onMap(actor);
        for (const [obj, sig] of [[global.display, 'restacked'], [global.workspace_manager, 'active-workspace-changed'],
            [global.window_manager, 'size-changed'], [global.window_manager, 'minimize'],
            [global.window_manager, 'unminimize'], [global.window_manager, 'destroy']])
            this._connect(obj, sig, () => this._queueCoverCheck());
        this._timers.push(GLib.timeout_add_seconds(GLib.PRIORITY_LOW, 3, () => {
            this._checkCovered();
            return GLib.SOURCE_CONTINUE;
        }));

        // interactive wallpapers: tell the engine where the pointer is when it's over the
        // desktop (not over a window, the top bar or the dock). Only reads, never takes input.
        this._ptrPath = GLib.build_filenamev([this._runDir, 'pointer']);
        this._ptrLast = '';
        this._ptrSeen = [NaN, NaN, -1];
        this._timers.push(GLib.timeout_add(GLib.PRIORITY_DEFAULT, 33, () => {
            this._feedPointer();
            return GLib.SOURCE_CONTINUE;
        }));

        // `livewall stop` / `livewall start` create/remove this file (a pause switch that
        // doesn't depend on toggling the extension itself)
        const cfgDir = GLib.build_filenamev([GLib.get_user_config_dir(), 'btogs-livewallpapers']);
        GLib.mkdir_with_parents(cfgDir, 0o755);
        this._offFile = Gio.File.new_for_path(GLib.build_filenamev([cfgDir, 'off']));
        this._monitor = Gio.File.new_for_path(cfgDir).monitor_directory(Gio.FileMonitorFlags.NONE, null);
        this._monitorId = this._monitor.connect('changed', () => this._syncOnOff());

        this._syncOnOff();
        this._reloadBackgrounds();
    }

    _syncOnOff() {
        const off = this._offFile.query_exists(null);
        if (off && this._engine) {
            log('turned off');
            this._engine.stop();
            this._engine = null;
        } else if (!off && !this._engine) {
            this._startEngine();
        }
    }

    disable() {
        log('disabling');
        for (const id of this._timers)
            GLib.source_remove(id);
        this._timers = [];
        if (this._coverLater) {
            GLib.source_remove(this._coverLater);
            this._coverLater = 0;
        }
        for (const [obj, id] of this._signals)
            obj.disconnect(id);
        this._signals = [];
        for (const [win, ids] of this._windowSignals) {
            for (const id of ids) {
                try {
                    win.disconnect(id);
                } catch (e) { /* window gone */ }
            }
        }
        this._windowSignals.clear();

        this._injections?.clear();
        this._injections = null;
        for (const w of [...this._wallpapers])
            w.destroy();
        this._wallpapers.clear();

        if (this._monitor) {
            this._monitor.disconnect(this._monitorId);
            this._monitor.cancel();
            this._monitor = null;
        }
        this._engine?.stop();
        this._engine = null;
        this._reloadBackgrounds();
    }

    _connect(obj, signal, fn) {
        this._signals.push([obj, obj.connect(signal, fn)]);
    }

    _startEngine() {
        const qml = findQml();
        if (!qml) {
            log('Qt QML runtime not found (install qml-qt6)');
            return;
        }
        const dataDir = GLib.build_filenamev([GLib.get_user_data_dir(), 'btogs-livewallpapers']);
        const cfg = GLib.build_filenamev([GLib.get_user_config_dir(), 'btogs-livewallpapers', 'config.json']);
        const argv = [qml, GLib.build_filenamev([dataDir, 'ui', 'Renderer.qml']), '--',
            `--config=${cfg}`, `--state=${this._statePath}`];
        const env = {
            QML_XHR_ALLOW_FILE_READ: '1',
            QT_QPA_PLATFORM: Meta.is_wayland_compositor() ? 'wayland' : 'xcb',
            QT_WAYLAND_DISABLE_WINDOWDECORATION: '1',
        };
        this._engine = new Engine(argv, env, GLib.build_filenamev([this._runDir, 'engine.log']));
        this._engine.start();
    }

    // engine window actor for a monitor (falls back to the first one)
    _engineActor(monitor) {
        const actors = this._allWindowActors().filter(a => isEngineWindow(a.meta_window));
        if (actors.length === 0)
            return null;
        return actors.find(a => engineIndex(a.meta_window) === monitor) ?? actors[0];
    }

    _onMap(actor) {
        const win = actor?.meta_window;
        if (!win)
            return;
        const manage = () => {
            if (!isEngineWindow(win) || this._windowSignals.has(win))
                return;
            // Note: no hide_from_window_list() here. It makes the window impossible to
            // minimize; the JS filters in _installOverrides() hide it instead.
            actor.opacity = 0;          // the clones still paint it; avoids a flash
            const place = () => {
                try {
                    const mons = Main.layoutManager.monitors;
                    const mon = mons[engineIndex(win)] ?? Main.layoutManager.primaryMonitor;
                    const maximized = typeof win.is_maximized === 'function'
                        ? win.is_maximized()
                        : (win.maximized_horizontally || win.maximized_vertically);
                    if (maximized) {
                        if (SHELL_MAJOR >= 49)
                            win.unmaximize();
                        else
                            win.unmaximize(Meta.MaximizeFlags.BOTH);
                    }
                    if (win.minimized)
                        win.unminimize();
                    win.move_resize_frame(false, mon.x, mon.y, mon.width, mon.height);
                } catch (e) {
                    log(`could not place the engine window: ${e}`);
                }
            };
            const keepMin = () => {
                if (!win.minimized && win.can_minimize())
                    win.minimize();
            };
            const ids = [
                win.connect('notify::minimized', () => {
                    if (!win.minimized)
                        GLib.timeout_add(GLib.PRIORITY_DEFAULT, 50, () => { keepMin(); return GLib.SOURCE_REMOVE; });
                }),
                win.connect('unmanaged', () => this._windowSignals.delete(win)),
            ];
            this._windowSignals.set(win, ids);
            place();
            // give the resize a moment to land, then tuck the window away
            GLib.timeout_add(GLib.PRIORITY_DEFAULT, 300, () => {
                keepMin();
                return GLib.SOURCE_REMOVE;
            });
        };
        if (isEngineWindow(win)) {
            manage();
        } else if (this._engine?.owns(win)) {
            // title may arrive a moment later
            const id = win.connect('notify::title', () => {
                if (isEngineWindow(win)) {
                    win.disconnect(id);
                    manage();
                }
            });
        }
    }

    _installOverrides() {
        const self = this;

        // inject the live wallpaper into every desktop background (not the lock screen)
        this._injections.overrideMethod(Background.BackgroundManager.prototype, '_createBackgroundActor',
            original => function (...args) {
                const actor = original.apply(this, args);
                try {
                    const container = this._container;
                    const lock = container?.style_class?.includes?.('screen-shield-background');
                    if (!lock) {
                        const wp = new LiveWallpaper(actor, m => self._engineActor(m));
                        self._wallpapers.add(wp);
                        wp.connect('destroy', () => self._wallpapers.delete(wp));
                    }
                } catch (e) {
                    log(`background injection failed: ${e}`);
                }
                return actor;
            });

        // hide the engine window everywhere
        this._injections.overrideMethod(Shell.Global.prototype, 'get_window_actors', original => {
            self._allWindowActors = () => original.call(global);
            return function () {
                return original.call(this).filter(a => !isEngineWindow(a.meta_window));
            };
        });
        this._injections.overrideMethod(Meta.Display.prototype, 'get_tab_list', original =>
            function (...args) {
                return original.apply(this, args).filter(w => !isEngineWindow(w));
            });
        for (const proto of [Workspace.Workspace.prototype, WorkspaceThumbnail.WorkspaceThumbnail.prototype]) {
            if (proto && proto._isOverviewWindow) {
                this._injections.overrideMethod(proto, '_isOverviewWindow', original =>
                    function (win, ...rest) {
                        return isEngineWindow(win) ? false : original.call(this, win, ...rest);
                    });
            }
        }
        this._injections.overrideMethod(Shell.WindowTracker.prototype, 'get_window_app', original =>
            function (win) {
                return isEngineWindow(win) ? null : original.call(this, win);
            });
        this._injections.overrideMethod(Shell.App.prototype, 'get_windows', original =>
            function () {
                return original.call(this).filter(w => !isEngineWindow(w));
            });
        this._injections.overrideMethod(Shell.App.prototype, 'get_n_windows', () =>
            function () {
                return this.get_windows().length;
            });
        this._injections.overrideMethod(Shell.AppSystem.prototype, 'get_running', original =>
            function () {
                return original.call(this).filter(app => app.get_n_windows() > 0);
            });
    }

    _reloadBackgrounds() {
        try {
            Main.layoutManager._updateBackgrounds();
        } catch (e) {
            log(`could not refresh backgrounds: ${e}`);
        }
    }

    // ------------- pointer feed for interactive wallpapers
    _isDesktopWindow(w) {
        if (!w)
            return false;
        if (isEngineWindow(w))
            return true;
        try {
            if (w.get_window_type() === Meta.WindowType.DESKTOP)
                return true;
            const id = `${w.get_wm_class() || ''} ${w.get_title() || ''}`;
            if (/desktop icons|ding|desktop-icons/i.test(id))      // Ubuntu's desktop icons
                return true;
        } catch (e) { /* ignore */ }
        return false;
    }

    _overDesktop(x, y) {
        if (Main.overview?.visible || Main.layoutManager?.modalCount > 0)
            return false;
        let a = global.stage.get_actor_at_pos(Clutter.PickMode.REACTIVE, x, y);
        if (!a || a === global.stage)
            return true;
        for (; a; a = a.get_parent()) {
            if (a instanceof Meta.WindowActor)
                return this._isDesktopWindow(a.get_meta_window());
            if (a === Main.layoutManager._backgroundGroup)
                return true;
        }
        return false;
    }

    _feedPointer() {
        try {
            const [x, y, mods] = global.get_pointer();
            const down = (mods & Clutter.ModifierType.BUTTON1_MASK) ? 1 : 0;
            // nothing changed: no work at all
            if (x === this._ptrSeen[0] && y === this._ptrSeen[1] && down === this._ptrSeen[2])
                return;
            this._ptrSeen = [x, y, down];
            const over = this._overDesktop(x, y) ? 1 : 0;
            const line = `${x} ${y} ${down} ${over}`;
            if (line === this._ptrLast)
                return;
            this._ptrLast = line;
            GLib.file_set_contents(this._ptrPath, line);
        } catch (e) {
            // ignore
        }
    }

    // ------------- pause when a maximized/fullscreen window covers the desktop
    _queueCoverCheck() {
        if (this._coverLater)
            return;
        this._coverLater = GLib.timeout_add(GLib.PRIORITY_LOW, 300, () => {
            this._coverLater = 0;
            this._checkCovered();
            return GLib.SOURCE_REMOVE;
        });
    }

    _checkCovered() {
        let covered = false;
        try {
            const ws = global.workspace_manager.get_active_workspace();
            for (const w of global.display.get_tab_list(Meta.TabList.NORMAL, ws)) {
                if (w.minimized || isEngineWindow(w))
                    continue;
                const max = typeof w.is_maximized === 'function'
                    ? w.is_maximized()
                    : (w.maximized_horizontally && w.maximized_vertically);
                if (w.fullscreen || max) {
                    covered = true;
                    break;
                }
            }
        } catch (e) {
            covered = false;
        }
        this._writeCovered(covered);
    }

    _writeCovered(covered) {
        if (covered === this._coveredState)
            return;
        this._coveredState = covered;
        try {
            GLib.file_set_contents(this._statePath, covered ? '1' : '0');
        } catch (e) {
            // ignore
        }
    }
}
