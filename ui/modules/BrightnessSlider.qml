import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

LevelSlider {
    id: slider
    required property DisplayLevels backlight
    required property string output
    readonly property var reading: backlight.preview(output)
    readonly property string label: reading === null ? (backlight.busy ? "…" : "—") : Math.round(value) + " %"
    Layout.fillWidth: true
    from: 1
    to: 100
    stepSize: 1
    enabled: !!backlight.executable && backlight.outputs.includes(output)
    value: reading ?? 1
    Accessible.name: Tr.t("brightnessSlider.brightness") + output
    onMoved: backlight.adjust(output, Math.round(value))
    function scroll(angle: real, pixels: real): bool {
        const delta = angle ? angle / 120 : pixels / 36;
        if (!enabled || !delta) return false;
        if (delta * wheelArea.ticks < 0) wheelArea.ticks = 0;
        wheelArea.ticks += delta;
        const steps = Math.trunc(wheelArea.ticks);
        wheelArea.ticks -= steps;
        reset.restart();
        if (steps) backlight.step(output, steps * 5);
        return true;
    }
    MouseArea {
        id: wheelArea
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        property real ticks: 0
        Timer { id: reset; interval: 180; onTriggered: wheelArea.ticks = 0 }
        onWheel: event => event.accepted = slider.scroll(event.angleDelta.y, event.pixelDelta.y)
    }
}
