import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

LevelSlider {
    required property DisplayLevels backlight
    required property string output
    readonly property var reading: backlight.preview(output)
    readonly property string label: reading === null ? "—" : Math.round(value) + " %"
    Layout.fillWidth: true
    from: 1
    to: 100
    stepSize: 1
    enabled: !!backlight.executable && backlight.outputs.includes(output)
    value: reading ?? 1
    Accessible.name: "Яркость " + output
    onMoved: backlight.adjust(output, Math.round(value))
}
