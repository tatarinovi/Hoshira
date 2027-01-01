pragma ComponentBehavior: Bound
import QtQuick
import "../design"

ActionButton {
    id: iconButton
    required property string glyph
    property bool muted: false
    implicitWidth: 34
    implicitHeight: 34
    leftPadding: 0
    rightPadding: 0
    Hint { showing: iconButton.hovered; text: iconButton.text }
    contentItem: Item {
        Glyph { anchors.centerIn: parent; kind: iconButton.glyph; muted: iconButton.muted }
    }
    background: Rectangle {
        radius: Tokens.expressive ? Tokens.corner(height/2) : Tokens.radius
        color: iconButton.down ? Tokens.selected : iconButton.hovered || iconButton.visualFocus ? Tokens.hover : "transparent"
    }
}
