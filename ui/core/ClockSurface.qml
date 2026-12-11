// Snow settling on, and rain splashing off, the clock's letters.
// Rendered at reduced size into a cached texture that is refreshed only now and then
// (about 10x a second while it rains, every few seconds for snow), so on most frames
// it costs one texture draw.
import QtQuick

Item {
    id: surf
    property Item face
    property real pad: 30
    property real depth: 0
    property real rain: 0
    property real time: 0
    property real maxSnow: 12
    // full size for still snow (it's only redrawn every few seconds); 60% while rain splashes animate
    property real renderScale: rain > 0.02 ? 0.6 : 1.0

    visible: face !== null && (depth > 0.01 || rain > 0.02)

    ShaderEffectSource {
        id: faceTex
        sourceItem: surf.visible ? surf.face : null
        hideSource: false
        live: true
        textureSize: surf.face ? Qt.size(Math.max(1, surf.face.width * surf.renderScale), Math.max(1, surf.face.height * surf.renderScale)) : Qt.size(1, 1)
        visible: false
    }
    ShaderEffect {
        id: fx
        width: Math.max(1, Math.round(surf.width * surf.renderScale))
        height: Math.max(1, Math.round(surf.height * surf.renderScale))
        property point size: Qt.point(width, height)
        property point pad: Qt.point(surf.pad * surf.renderScale, surf.pad * surf.renderScale)
        property real depth: surf.depth
        property real maxSnow: surf.maxSnow * surf.renderScale
        property real rain: surf.rain
        property real time: surf.time
        property real unit: surf.renderScale
        property variant mask: faceTex
        fragmentShader: Qt.resolvedUrl("../../shaders/clocksurface.frag.qsb")
    }
    ShaderEffectSource {
        id: cache
        anchors.fill: parent
        sourceItem: fx
        hideSource: true
        live: false
        smooth: true
        textureSize: Qt.size(fx.width, fx.height)
    }
    // refreshed from the host's shared clock: ~10x a second while it rains, every 3 s for snow
    readonly property int wantFps: visible && rain > 0.02 ? 10 : 0
    property real since: 99
    function advance(dt) {
        if (!visible) return;
        since += dt;
        if (since >= (rain > 0.02 ? 0.095 : 3.0)) { since = 0; cache.scheduleUpdate(); }
    }
    onVisibleChanged: if (visible) { since = 99; cache.scheduleUpdate(); }
    onDepthChanged: if (visible) cache.scheduleUpdate()
}
