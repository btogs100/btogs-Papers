// Plasma 6 wrapper: everything visual lives in core/ (shared with the Budgie version).
import QtQuick
import org.kde.plasma.plasmoid
import "core"

WallpaperItem {
    id: wallpaper

    WallpaperHost {
        id: host
        anchors.fill: parent
        platform: "kde"
        configJson: wallpaper.configuration.Config
        covered: windowWatcher.item !== null && windowWatcher.item.covered
        onBattery: powerWatcher.item !== null && powerWatcher.item.onBattery
    }

    // Optional helpers, loaded separately so a missing module never breaks the wallpaper.
    Loader { id: windowWatcher; source: "WindowWatcher.qml" }
    Loader { id: powerWatcher; source: "PowerWatcher.qml" }
    Loader {
        id: pointerFeed
        source: "PointerFeed.qml"
        onLoaded: item.target = host
    }
}
