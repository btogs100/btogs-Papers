// Lively-style wallpaper library: browse, apply, customize, add your own files.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "catalog.js" as Catalog

ColumnLayout {
    id: gallery

    property string configJson: ""
    property string platform: "kde"          // "kde" | "budgie"
    signal edited(string json)

    property var cfg: Catalog.parse(configJson)
    property string lastEmitted: ""
    onConfigJsonChanged: if (configJson !== lastEmitted) cfg = Catalog.parse(configJson)

    readonly property var allEntries: Catalog.entries(cfg)
    readonly property var current: Catalog.entry(cfg, cfg.active)
    readonly property bool videoSupported: {
        try { var o = Qt.createQmlObject('import QtMultimedia; MediaPlayer {}', gallery); o.destroy(); return true; }
        catch (e) { return false; }
    }
    property color accent: palette.highlight

    function clone(o) { return JSON.parse(JSON.stringify(o)); }
    function push(c) {
        cfg = c;
        lastEmitted = JSON.stringify(c);
        edited(lastEmitted);
    }
    function activate(id) { var c = clone(cfg); c.active = id; push(c); }
    function setScene(id, key, val) {
        var c = clone(cfg);
        if (!c.scenes[id]) c.scenes[id] = {};
        c.scenes[id][key] = val;
        push(c);
    }
    function setSection(sec, key, val) { var c = clone(cfg); c[sec][key] = val; push(c); }
    function readText(path, done) {
        var x = new XMLHttpRequest();
        x.onreadystatechange = function () {
            if (x.readyState === XMLHttpRequest.DONE) done((x.status === 200 || x.status === 0) && x.responseText ? x.responseText : null);
        };
        try { x.open("GET", path); x.send(); } catch (e) { done(null); }
    }
    // a Lively web wallpaper: the folder with index.html, LivelyInfo.json, LivelyProperties.json
    function addWeb(url) {
        var s = String(url);
        var dir = s.substring(0, s.lastIndexOf("/"));
        var folder = decodeURIComponent(dir.substring(dir.lastIndexOf("/") + 1));
        var item = { id: "user-" + Date.now(), kind: "web", name: folder, path: /\.html?$/i.test(s) ? s : dir + "/index.html", thumb: "", desc: "", props: [] };
        var pending = 2;
        function finish() {
            if (--pending > 0) return;
            var c = clone(cfg);
            c.library.push(item);
            c.active = item.id;
            push(c);
        }
        readText(dir + "/LivelyInfo.json", function (t) {
            try {
                var info = JSON.parse(t.replace(/^\uFEFF/, ""));
                if (info.Title) item.name = info.Title;
                if (info.Desc) item.desc = info.Desc;
                if (info.FileName && /\.html?$/i.test(info.FileName) && !/\.html?$/i.test(s)) item.path = dir + "/" + info.FileName;
                if (info.Thumbnail) item.thumb = dir + "/" + info.Thumbnail;
                else if (info.Preview) item.thumb = dir + "/" + info.Preview;
            } catch (e) {}
            finish();
        });
        readText(dir + "/LivelyProperties.json", function (t) {
            try { item.props = Catalog.livelyToSettings(JSON.parse(t.replace(/^\uFEFF/, ""))); } catch (e) {}
            finish();
        });
    }
    function addFile(url) {
        if (Catalog.kindOfPath(String(url)) === "web") { addWeb(url); return; }
        var c = clone(cfg);
        var id = "user-" + Date.now();
        var path = String(url);
        c.library.push({ id: id, kind: Catalog.kindOfPath(path), name: Catalog.fileName(path), path: path });
        c.active = id;
        push(c);
    }
    function removeUser(id) {
        var c = clone(cfg);
        c.library = c.library.filter(function (u) { return u.id !== id; });
        delete c.scenes[id];
        if (c.active === id) c.active = "weather";
        push(c);
    }
    function thumbUrl(e) {
        if (!e.thumb) return "";
        return e.user ? e.thumb : Qt.resolvedUrl("../../previews/" + e.thumb);
    }

    spacing: 14

    TabBar {
        id: tabs
        Layout.fillWidth: true
        TabButton { text: "Library" }
        TabButton { text: "Clock" }
        TabButton { text: "Performance" }
    }

    StackLayout {
        currentIndex: tabs.currentIndex
        Layout.fillWidth: true

        // ---------------- Library ----------------
        ColumnLayout {
            spacing: 16

            Flow {
                id: grid
                Layout.fillWidth: true
                spacing: 14

                Repeater {
                    model: gallery.allEntries
                    delegate: Item {
                        id: card
                        required property var modelData
                        readonly property bool active: gallery.cfg.active === modelData.id
                        width: 200; height: 148

                        Rectangle {
                            id: frame
                            width: 200; height: 113
                            radius: 10
                            color: "#151a24"
                            clip: true
                            border.width: card.active ? 3 : (hover.hovered ? 1 : 0)
                            border.color: card.active ? gallery.accent : "#80ffffff"
                            scale: hover.hovered && !card.active ? 1.03 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120 } }

                            Image {
                                anchors.fill: parent
                                anchors.margins: frame.border.width
                                source: gallery.thumbUrl(card.modelData)
                                sourceSize: Qt.size(400, 226)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                visible: source !== ""
                            }
                            // video tile
                            Column {
                                anchors.centerIn: parent
                                visible: card.modelData.video === true
                                spacing: 4
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "▶"; color: "white"; font.pixelSize: 30; opacity: 0.85 }
                                Text {
                                    width: 180; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                                    text: card.modelData.name; color: "#c8d2e0"; font.pixelSize: 11
                                }
                            }
                            Rectangle {
                                x: 8; y: 8; radius: 6; height: 20; width: kindLabel.implicitWidth + 14
                                color: "#99000000"
                                Text { id: kindLabel; anchors.centerIn: parent; text: card.modelData.kind; color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold }
                            }
                            Rectangle {
                                visible: card.active
                                anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 8
                                radius: 10; height: 20; width: activeLabel.implicitWidth + 14
                                color: gallery.accent
                                Text { id: activeLabel; anchors.centerIn: parent; text: "✓ Active"; color: "white"; font.pixelSize: 11; font.weight: Font.DemiBold }
                            }
                            // remove (your own files only)
                            Rectangle {
                                visible: card.modelData.user === true && hover.hovered
                                anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 6
                                width: 24; height: 24; radius: 12; color: "#cc000000"
                                Text { anchors.centerIn: parent; text: "✕"; color: "white"; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: gallery.removeUser(card.modelData.id) }
                                z: 2
                            }
                            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: gallery.activate(card.modelData.id) }
                        }
                        Label {
                            anchors.top: frame.bottom; anchors.topMargin: 6
                            width: parent.width
                            text: card.modelData.name
                            font.weight: card.active ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                        }
                    }
                }

                // add your own
                Item {
                    width: 200; height: 148
                    Rectangle {
                        id: addFrame
                        width: 200; height: 113; radius: 10
                        color: addHover.hovered ? "#22ffffff" : "#11ffffff"
                        border.width: 1; border.color: "#55ffffff"
                        Column {
                            anchors.centerIn: parent
                            spacing: 4
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: "+"; font.pixelSize: 34; opacity: 0.85 }
                            Label { anchors.horizontalCenter: parent.horizontalCenter; text: "Video, GIF or picture"; opacity: 0.7; font.pixelSize: 11 }
                        }
                        HoverHandler { id: addHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: fileDialog.open() }
                    }
                    Label { anchors.top: addFrame.bottom; anchors.topMargin: 6; text: "Add your own" }
                }
            }

            // customize panel for the active wallpaper
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: panel.implicitHeight + 32
                radius: 12
                color: "#0dffffff"
                border.width: 1; border.color: "#1fffffff"

                ColumnLayout {
                    id: panel
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 10

                    Label {
                        text: "Customize · " + gallery.current.name
                        font.pixelSize: 17; font.weight: Font.DemiBold
                    }
                    Label {
                        text: gallery.current.desc || ""
                        opacity: 0.7
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    Label {
                        visible: gallery.current.video === true && !gallery.videoSupported
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: "#ffb454"
                        text: gallery.platform === "budgie"
                              ? "Video support isn't installed. Run: sudo pacman -S qt6-multimedia qt6-multimedia-ffmpeg"
                              : "Video support isn't installed. Run: sudo apt install qml6-module-qtmultimedia"
                    }
                    SettingsForm {
                        Layout.fillWidth: true
                        schema: gallery.current.settings || []
                        values: Catalog.settingsFor(gallery.cfg, gallery.current)
                        onChanged: (key, value) => gallery.setScene(gallery.current.id, key, value)
                    }
                    // ---- Interactive Mode
                    Rectangle {
                        Layout.fillWidth: true; Layout.topMargin: 6
                        Layout.preferredHeight: playBox.implicitHeight + 28
                        radius: 10
                        color: gallery.cfg.interact.enabled ? Qt.alpha(gallery.accent, 0.12) : "#0affffff"
                        border.width: 1; border.color: gallery.cfg.interact.enabled ? Qt.alpha(gallery.accent, 0.55) : "#1fffffff"
                        ColumnLayout {
                            id: playBox
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 8
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "Interactive Mode"; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true }
                                Switch {
                                    checked: gallery.cfg.interact.enabled
                                    onToggled: gallery.setSection("interact", "enabled", checked)
                                }
                            }
                            Label {
                                Layout.fillWidth: true; wrapMode: Text.Wrap; opacity: 0.8
                                text: Catalog.playHint(gallery.current)
                            }
                            // what it costs
                            Rectangle {
                                readonly property var cost: Catalog.playCost(gallery.cfg, gallery.current)
                                id: costBox
                                visible: gallery.cfg.interact.enabled
                                Layout.fillWidth: true
                                Layout.preferredHeight: warn.implicitHeight + 18
                                radius: 8; color: cost.warn ? "#26ffb454" : "#1a5fd08a"; border.width: 1; border.color: cost.warn ? "#66ffb454" : "#4d5fd08a"
                                Label {
                                    id: warn
                                    anchors.left: parent.left; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    anchors.margins: 10
                                    wrapMode: Text.Wrap
                                    text: (costBox.cost.warn ? "⚠ " : "✓ ") + costBox.cost.text
                                }
                            }
                            SettingsForm {
                                visible: gallery.cfg.interact.enabled
                                Layout.fillWidth: true
                                schema: Catalog.INTERACT.slice(1)
                                values: gallery.cfg.interact
                                onChanged: (key, value) => gallery.setSection("interact", key, value)
                            }
                            Label {
                                visible: gallery.cfg.interact.enabled && gallery.platform !== "gnome"
                                Layout.fillWidth: true; wrapMode: Text.Wrap; opacity: 0.6; font.pixelSize: 12
                                text: gallery.platform === "kde"
                                      ? "Icons, widgets and the right-click menu work as usual. Dragging on the empty desktop plays with the wallpaper instead of drawing a selection box."
                                      : "Works where Budgie's desktop icons don't cover the wallpaper."
                            }
                        }
                    }
                    // weather effects for every wallpaper except Live Weather
                    Rectangle {
                        visible: gallery.current.id !== "weather"
                        Layout.fillWidth: true; Layout.topMargin: 6
                        height: 1; color: "#26ffffff"
                    }
                    Label {
                        visible: gallery.current.id !== "weather"
                        text: "Weather effects"
                        font.pixelSize: 15; font.weight: Font.DemiBold
                    }
                    SettingsForm {
                        visible: gallery.current.id !== "weather"
                        Layout.fillWidth: true
                        schema: Catalog.FX
                        values: gallery.cfg.fx
                        onChanged: (key, value) => gallery.setSection("fx", key, value)
                    }
                    Label {
                        visible: gallery.current.id !== "weather" && gallery.cfg.fx.enabled && gallery.cfg.fx.mode === 0
                        Layout.fillWidth: true
                        Layout.leftMargin: 202
                        wrapMode: Text.Wrap
                        opacity: 0.65
                        text: "Rain, snow, fog and lightning follow the weather outside, updated every 15 minutes. "
                              + "Your location is found automatically; to set a city, pick Live Weather and type it there."
                    }
                    Rectangle { Layout.fillWidth: true; Layout.topMargin: 6; height: 1; color: "#26ffffff" }
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: "Snow & rain physics"; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.fillWidth: true }
                        Button {
                            text: "Clear snow && refresh effects"
                            icon.name: "view-refresh"
                            onClicked: gallery.setSection("physics", "clearAt", Date.now())
                            ToolTip.visible: hovered
                            ToolTip.delay: 600
                            ToolTip.text: gallery.platform === "kde"
                                ? "Removes the snow on icons, the taskbar and the clock and redraws the wallpaper (press Apply)."
                                : "Removes the snow on icons, the taskbar and the clock and redraws the wallpaper."
                        }
                    }
                    SettingsForm {
                        Layout.fillWidth: true
                        schema: Catalog.PHYSICS
                        values: gallery.cfg.physics
                        onChanged: (key, value) => gallery.setSection("physics", key, value)
                    }
                }
            }
        }

        // ---------------- Clock ----------------
        ColumnLayout {
            spacing: 10
            Label { text: "A clock that sits on top of any wallpaper. Pick a face, then fine-tune it."; opacity: 0.7 }
            Flow {
                Layout.fillWidth: true
                spacing: 14
                Repeater {
                    model: Catalog.CLOCK_STYLES
                    delegate: Item {
                        id: sCard
                        required property var modelData
                        readonly property bool active: gallery.cfg.clock.style === modelData.id
                        width: 168; height: 122
                        Rectangle {
                            id: sFrame
                            width: 168; height: 95; radius: 10; clip: true
                            color: "#151a24"
                            border.width: sCard.active ? 3 : (sHover.hovered ? 1 : 0)
                            border.color: sCard.active ? gallery.accent : "#80ffffff"
                            Image {
                                anchors.fill: parent
                                anchors.margins: sFrame.border.width
                                source: Qt.resolvedUrl("../../previews/clock-" + sCard.modelData.id + ".png")
                                sourceSize: Qt.size(336, 190)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            HoverHandler { id: sHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: gallery.setSection("clock", "style", sCard.modelData.id) }
                        }
                        Label {
                            anchors.top: sFrame.bottom; anchors.topMargin: 5
                            text: sCard.modelData.name
                            font.weight: sCard.active ? Font.DemiBold : Font.Normal
                        }
                    }
                }
            }
            SettingsForm {
                Layout.fillWidth: true
                schema: Catalog.CLOCK
                values: gallery.cfg.clock
                onChanged: (key, value) => gallery.setSection("clock", key, value)
            }
        }

        // ---------------- Performance ----------------
        ColumnLayout {
            spacing: 10
            SettingsForm {
                Layout.fillWidth: true
                labelWidth: 190
                schema: Catalog.PERF
                values: gallery.cfg.perf
                onChanged: (key, value) => gallery.setSection("perf", key, value)
            }
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 202
                wrapMode: Text.Wrap
                opacity: 0.65
                text: "Lightest to heaviest: Zen Garden, Fluid, Live Weather (clear), Koi Pond, Fireflies, Aurora, Rainy Window, "
                      + "Live Weather (rain/snow), your videos, web wallpapers. "
                      + "Everything stops completely while a window covers the desktop."
            }
        }
    }

    FileDialog {
        id: fileDialog
        title: "Add a wallpaper"
        nameFilters: ["Videos, GIFs and pictures (*.mp4 *.webm *.mkv *.mov *.m4v *.gif *.webp *.png *.jpg *.jpeg)",
                      "Lively web wallpaper: its index.html or LivelyInfo.json (unzip it first) (*.html *.htm LivelyInfo.json)",
                      "All files (*)"]
        onAccepted: gallery.addFile(selectedFile)
    }
}
