pragma ComponentBehavior: Bound
import QtQuick
import "../design"

ActionButton {
    id: iconButton
    required property string glyph
    property bool muted: false
    property color stateInk: Tokens.text
    implicitWidth: Tokens.expressive ? 36 : 34
    implicitHeight: Tokens.expressive ? 36 : 34
    leftPadding: 0
    rightPadding: 0
    Hint { showing: iconButton.hovered; text: iconButton.text }
    contentItem: Item {
        Glyph { anchors.centerIn: parent; kind: iconButton.glyph; muted: iconButton.muted }
    }
    background: Rectangle {
        Behavior on radius {
            enabled: Tokens.expressive && !Tokens.reducedMotion
            SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: .1 }
        }
        Behavior on color { enabled: Tokens.expressive; ColorAnimation { duration: Tokens.effectFast } }
        radius: Tokens.expressive ? Tokens.corner(iconButton.down ? 8 : Math.min(width, height) / 2) : Tokens.radius
        border.width: Tokens.expressive && iconButton.visualFocus ? 2 : 0
        border.color: iconButton.stateInk
        color: Tokens.expressive ? Qt.alpha(iconButton.stateInk,
            iconButton.down || iconButton.visualFocus ? 0.10 : iconButton.hovered ? 0.08 : 0)
            : iconButton.down ? Tokens.selected : iconButton.hovered || iconButton.visualFocus ? Tokens.hover : "transparent"
    }
}
