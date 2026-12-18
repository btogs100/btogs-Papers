// WebEngine part of WebScene (loaded separately: needs the QtWebEngine QML module).
import QtQuick
import QtWebEngine

WebEngineView {
    id: v
    property Item scene: null
    readonly property var entry: scene ? scene.entry : null
    property url pageUrl: entry && entry.path ? entry.path : ""
    property bool ready: false

    url: pageUrl
    backgroundColor: "black"
    audioMuted: scene ? scene.opt("__mute", true) : true
    zoomFactor: scene ? scene.opt("__zoom", 1.0) : 1.0
    settings.localContentCanAccessFileUrls: true
    settings.localContentCanAccessRemoteUrls: true
    settings.playbackRequiresUserGesture: false
    settings.showScrollBars: false
    settings.focusOnNavigationEnabled: false
    settings.javascriptCanOpenWindows: false
    // frozen (no JavaScript, no drawing) while a window covers the desktop
    lifecycleState: scene && scene.paused ? WebEngineView.LifecycleState.Frozen : WebEngineView.LifecycleState.Active

    // a wallpaper never navigates away (a click on a link must not open a website here)
    onNavigationRequested: (request) => {
        var same = String(request.url).split("#")[0] === String(v.pageUrl).split("#")[0];
        if (same) return;
        try { request.reject(); } catch (e) { request.action = WebEngineNavigationRequest.IgnoreRequest; }
    }
    onLoadingChanged: (info) => {
        v.ready = info.status === WebEngineView.LoadSucceededStatus;
        if (info.status === WebEngineView.LoadFailedStatus) console.warn("btogs Papers: web wallpaper failed to load:", info.url, info.errorString);
        if (v.ready) sendAll();
    }

    // ---- Lively properties
    function sendProp(k, val) {
        if (String(k).indexOf("__") === 0) return;
        runJavaScript("try { if (typeof livelyPropertyListener === 'function') livelyPropertyListener("
                      + JSON.stringify(k) + ", " + JSON.stringify(val) + "); } catch (e) {}");
    }
    function sendAll() {
        if (!ready || !scene || !entry) return;
        var rows = entry.settings || [];
        for (var i = 0; i < rows.length; i++) {
            var k = rows[i].key;
            sendProp(k, scene.settings && scene.settings[k] !== undefined ? scene.settings[k] : rows[i].def);
        }
    }
    Connections { target: v.scene; function onSettingsChanged() { v.sendAll(); } }

    // ---- the pointer, as ordinary mouse + pointer events at that spot on the page
    function fire(type, x, y, buttons) {
        if (!ready) return;
        x = x / zoomFactor; y = y / zoomFactor;
        runJavaScript("(function(t, x, y, b) {"
            + "var el = document.elementFromPoint(x, y) || document.body || document;"
            + "var o = { clientX: x, clientY: y, screenX: x, screenY: y, bubbles: true, cancelable: true, view: window, buttons: b, button: 0 };"
            + "try { var pt = t === 'click' ? null : t.replace('mouse', 'pointer');"
            + "  if (pt) el.dispatchEvent(new PointerEvent(pt, Object.assign({ pointerId: 1, pointerType: 'mouse', isPrimary: true }, o))); } catch (e) {}"
            + "el.dispatchEvent(new MouseEvent(t, o));"
            + "})(" + JSON.stringify(type) + ", " + x + ", " + y + ", " + buttons + ")");
    }
    property bool moved: false
    property bool wasDown: false
    Connections {
        target: v.scene
        function onPointerChanged() { v.moved = true; }
        function onPointerDownChanged() {
            if (!v.scene.pointerInside) return;
            var down = v.scene.pointerDown;
            if (down !== v.wasDown) v.fire(down ? "mousedown" : "mouseup", v.scene.pointer.x, v.scene.pointer.y, down ? 1 : 0);
            v.wasDown = down;
        }
        function onPointerInsideChanged() {
            if (!v.scene.pointerInside) v.fire("mouseout", v.scene.pointer.x, v.scene.pointer.y, 0);
        }
    }
    Timer {                                    // at most ~30 moves a second
        interval: 33; repeat: true
        running: v.ready && v.scene !== null && v.scene.pointerInside && !v.scene.paused
        onTriggered: if (v.moved) { v.moved = false; v.fire("mousemove", v.scene.pointer.x, v.scene.pointer.y, v.scene.pointerDown ? 1 : 0); }
    }
    function tap(x, y) { fire("click", x, y, 0); }
}
