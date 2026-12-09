// Soft shadow behind the clock. Loaded optionally: if the QtQuick.Effects
// module is missing, the clock still works, just without the shadow.
import QtQuick
import QtQuick.Effects

MultiEffect {
    shadowEnabled: true
    shadowColor: "#000000"
    shadowOpacity: 0.55
    shadowBlur: 1.0
    shadowVerticalOffset: 3
    shadowHorizontalOffset: 0
    blurMax: 32
    autoPaddingEnabled: true
}
