import QtQuick
Rectangle {
    id: ic
    property color c1: "#4aa3ff"
    width: 52; height: 52; radius: 12
    gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(ic.c1, 1.3) } GradientStop { position: 1; color: ic.c1 } }
    border.color: Qt.darker(c1, 1.4)
    Rectangle { anchors.centerIn: parent; width: 24; height: 18; radius: 3; color: "#ffffffcc" }
}
