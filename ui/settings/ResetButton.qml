pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Templates as T
import "../design"

T.AbstractButton {
    id: reset
    required property string field
    property string hint: Tr.t("common.defaultValue")
    implicitWidth: 30
    implicitHeight: 30
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: Tr.t("resetButton.reset") + field
    Accessible.description: hint
    Hint { showing: reset.enabled && (reset.hovered || reset.visualFocus); text: reset.Accessible.name + " · " + reset.hint }
    // Keep the column reserved so neighbouring controls never move.
    opacity: enabled ? 1 : 0
    Accessible.ignored: !enabled
    background: Rectangle {
        color: reset.hovered || reset.down ? Tokens.hover : "transparent"
        radius: Tokens.corner(width / 2)
        border.color: Tokens.accent
        border.width: reset.visualFocus ? 1 : 0
    }
    contentItem: Item {
        Glyph {
            anchors.centerIn: parent
            size: 18
            kind: "reset"
            ink: reset.hovered || reset.visualFocus ? Tokens.accent : Tokens.muted
        }
    }
}
