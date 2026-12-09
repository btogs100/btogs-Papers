import QtQuick
import org.kde.plasma.plasma5support as P5Support

Item {
    id: power
    property bool onBattery: false

    P5Support.DataSource {
        id: pm
        engine: "powermanagement"
        connectedSources: ["AC Adapter", "Battery"]
        onNewData: power.update()
        Component.onCompleted: power.update()
    }
    function update() {
        var ac = pm.data["AC Adapter"];
        var bat = pm.data["Battery"];
        onBattery = !!(bat && bat["Has Battery"] && ac && ac["Plugged in"] === false);
    }
}
