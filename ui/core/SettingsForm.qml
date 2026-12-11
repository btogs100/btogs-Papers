// Builds a settings form from a schema (see catalog.js).
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "catalog.js" as Catalog

ColumnLayout {
    id: form
    property var schema: []
    property var values: ({})
    property real labelWidth: 190
    property color accent: palette.highlight
    signal changed(string key, var value)

    spacing: 8

    Repeater {
        model: form.schema
        delegate: RowLayout {
            id: row
            required property var modelData
            readonly property var s: modelData
            readonly property var v: form.values && form.values[s.key] !== undefined ? form.values[s.key] : s.def
            // rows can depend on another setting (e.g. analog-only options)
            visible: s.type !== "clockstyle" && (!s.when || (form.values && s.when.is.indexOf(form.values[s.when.key] !== undefined ? form.values[s.when.key] : "lock") >= 0))
            Layout.fillWidth: true
            spacing: 12

            Label {
                text: row.s.type === "bool" ? "" : row.s.label
                Layout.preferredWidth: form.labelWidth
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                opacity: 0.85
            }

            // bool
            CheckBox {
                visible: row.s.type === "bool"
                text: row.s.label
                checked: row.s.type === "bool" && row.v === true
                onToggled: form.changed(row.s.key, checked)
            }
            // choice
            ComboBox {
                visible: row.s.type === "choice"
                wheelEnabled: false
                Layout.preferredWidth: 260
                model: row.s.type === "choice" ? row.s.options.map(Catalog.optionLabel) : []
                currentIndex: {
                    if (row.s.type !== "choice") return -1;
                    for (var i = 0; i < row.s.options.length; i++)
                        if (Catalog.optionValue(row.s.options[i], i) === row.v) return i;
                    return 0;
                }
                onActivated: form.changed(row.s.key, Catalog.optionValue(row.s.options[currentIndex], currentIndex))
            }
            // slider
            Slider {
                visible: row.s.type === "slider"
                wheelEnabled: false
                Layout.preferredWidth: 260
                from: row.s.from !== undefined ? row.s.from : 0
                to: row.s.to !== undefined ? row.s.to : 1
                stepSize: row.s.step || 0.01
                value: row.s.type === "slider" ? row.v : 0
                onMoved: form.changed(row.s.key, Math.round(value / stepSize) * stepSize)
            }
            Label {
                visible: row.s.type === "slider"
                text: row.s.type !== "slider" ? "" : row.s.percent ? Math.round(row.v * 100) + "%" : row.s.unit ? Math.round(row.v) + " " + row.s.unit : Number(row.v).toFixed(2)
                opacity: 0.7
                Layout.preferredWidth: 48
            }
            // text
            TextField {
                visible: row.s.type === "text"
                Layout.preferredWidth: 260
                text: row.s.type === "text" ? row.v : ""
                placeholderText: row.s.hint || ""
                onEditingFinished: if (text !== row.v) form.changed(row.s.key, text)
            }
            // font
            ComboBox {
                visible: row.s.type === "font"
                wheelEnabled: false
                Layout.preferredWidth: 260
                model: row.s.type === "font" ? ["System default"].concat(Qt.fontFamilies()) : []
                currentIndex: row.s.type === "font" ? (row.v === "" ? 0 : Math.max(0, model.indexOf(row.v))) : -1
                onActivated: form.changed(row.s.key, currentIndex === 0 ? "" : currentText)
            }
            // color
            Row {
                visible: row.s.type === "color"
                spacing: 6
                Repeater {
                    model: row.s.type === "color" ? ["#ffffff", "#f5ecd7", "#bfe9ff", "#00c4de", "#ff8a2b", "#ff5f7e", "#a78bfa", "#1b1f2a"] : []
                    delegate: Rectangle {
                        required property string modelData
                        width: 24; height: 24; radius: 12
                        color: modelData
                        border.width: String(row.v).toLowerCase() === modelData ? 3 : 1
                        border.color: String(row.v).toLowerCase() === modelData ? form.accent : "#80808080"
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: form.changed(row.s.key, parent.modelData) }
                    }
                }
                TextField {
                    width: 90
                    text: row.s.type === "color" ? row.v : ""
                    onEditingFinished: if (/^#[0-9a-fA-F]{6}$/.test(text)) form.changed(row.s.key, text)
                }
            }
            Item { Layout.fillWidth: true }
        }
    }
}
