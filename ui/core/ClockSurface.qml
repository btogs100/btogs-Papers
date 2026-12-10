// Snow settling on, and rain splashing off, the clock's letters.
import QtQuick

Item {
    id: surf
    property Item face
    property real pad: 30
    property real depth: 0
    property real rain: 0
    property real time: 0
    property real maxSnow: 12

    visible: face !== null && (depth > 0.01 || rain > 0.02)

    ShaderEffectSource {
        id: faceTex
        sourceItem: surf.visible ? surf.face : null
        hideSource: false
        live: true
        textureSize: surf.face ? Qt.size(Math.max(1, surf.face.width), Math.max(1, surf.face.height)) : Qt.size(1, 1)
        visible: false
    }
    ShaderEffect {
        anchors.fill: parent
        property point size: Qt.point(surf.width, surf.height)
        property point pad: Qt.point(surf.pad, surf.pad)
        property real depth: surf.depth
        property real maxSnow: surf.maxSnow
        property real rain: surf.rain
        property real time: surf.time
        property variant mask: faceTex
        fragmentShader: Qt.resolvedUrl("../../shaders/clocksurface.frag.qsb")
    }
}
