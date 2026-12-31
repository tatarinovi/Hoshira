pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import "../design"

ActionButton {
    id: button
    required property string glyph
    signal held
    property real progress: 0
    Layout.fillWidth: true
    implicitHeight: 56
    Accessible.description: Tr.t("holdAction.holdButtonOrSpace")
    // A real press arms the timer once. Dragging out and back cannot rearm it.
    onPressed: {
        delay.restart();
        if (!Tokens.reducedMotion)
            fill.restart();
    }
    function cancel(): void {
        delay.stop();
        fill.stop();
        progress = 0;
    }
    onPressedChanged: if (!pressed) cancel()
    onCanceled: cancel()
    onVisibleChanged: if (!visible) cancel()
    onEnabledChanged: if (!enabled) cancel()
    onActiveFocusChanged: if (!activeFocus) cancel()
    Timer {
        id: delay
        interval: 500
        onTriggered: {
            if (button.pressed && button.enabled && button.visible)
                button.held();
            button.cancel();
        }
    }
    NumberAnimation {
        id: fill
        target: button
        property: "progress"
        from: 0
        to: 1
        duration: delay.interval
    }
    Hint { showing: button.visualFocus && !button.pressed; text: Tr.t("holdAction.holdSpace") }
    contentItem: RowLayout {
        spacing: Tokens.gap
        Glyph { kind: button.glyph; muted: false }
        Text {
            text: button.text
            color: button.glyph === "power" ? Tokens.warning : Tokens.text
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.body
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
    Rectangle {
        objectName: "holdProgress"
        anchors.bottom: parent.bottom
        x: Tokens.radius
        height: 2
        radius: 1
        width: Math.max(0, button.width - 2 * Tokens.radius) * button.progress
        color: button.glyph === "power" ? Tokens.warning : Tokens.accent
    }
}
