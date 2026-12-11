// Scrollable page used by every settings window (KDE, Budgie, GNOME).
// A plain Flickable + ScrollBar behaves the same in every Qt Quick Controls style,
// unlike ScrollView, and it doesn't rely on the host dialog to add scrolling.
import QtQuick
import QtQuick.Controls

Flickable {
    id: page
    default property alias content: column.data
    property real sideMargin: 24
    property real topMargin: 18
    property real bottomMargin: 24

    clip: true
    contentWidth: width
    contentHeight: column.implicitHeight + topMargin + bottomMargin
    flickableDirection: Flickable.VerticalFlick
    boundsBehavior: Flickable.StopAtBounds
    // if the host already scrolls us (we get our full height), report it so it can
    implicitHeight: contentHeight

    Column {
        id: column
        x: page.sideMargin
        y: page.topMargin
        width: page.width - page.sideMargin * 2 - (bar.visible ? bar.width : 0)
        spacing: 0
    }

    // Mouse wheels and touchpads scroll the page everywhere, including over dropdowns
    // and sliders (some styles, e.g. KDE's, otherwise let those controls eat the wheel).
    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (page.contentHeight <= page.height) { event.accepted = false; return; }
            var dy = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 120 * 60;
            var maxY = page.contentHeight - page.height;
            page.contentY = Math.max(0, Math.min(maxY, page.contentY - dy));
        }
    }

    ScrollBar.vertical: ScrollBar { id: bar; policy: ScrollBar.AsNeeded; visible: page.contentHeight > page.height }
}
