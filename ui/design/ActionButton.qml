pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T

T.AbstractButton {
    id: action
    HoverHandler { enabled: action.enabled; cursorShape: Qt.PointingHandCursor }
    property bool selected: false
    property string leadingGlyph: ""
    property string trailingGlyph: ""
    implicitWidth: Math.max(Tokens.itemHeight, contentItem.implicitWidth + Math.max(20, leftPadding + rightPadding))
    implicitHeight: Tokens.itemHeight + 4
    leftPadding: leadingGlyph ? 29 : 9
    rightPadding: trailingGlyph ? 29 : 9
    Loader {
        active: !!action.leadingGlyph
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: Glyph { ink: Tokens.accent; kind: action.leadingGlyph; size: 17 }
    }
    Loader {
        active: !!action.trailingGlyph
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: Glyph { ink: Tokens.accent; kind: action.trailingGlyph; size: 17 }
    }
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    // Highlighted commands are still buttons. Only real choices report a checked state.
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.checkable: Accessible.role === Accessible.RadioButton || Accessible.role === Accessible.CheckBox
    Accessible.checked: Accessible.checkable && selected
    opacity: enabled ? 1 : 0.45
    background: HoverFill {
        radius: Tokens.expressive ? Tokens.corner(action.down ? 8 : action.selected ? 12 : 18) : Tokens.radius
        Behavior on radius {
            enabled: Tokens.expressive && !Tokens.reducedMotion
            SpringAnimation { spring: 6; damping: 0.4; epsilon: 0.1 }
        }
        targetColor: Tokens.expressive
            ? Qt.tint(action.selected ? Tokens.panelSelection : Tokens.container,
                Qt.alpha(Tokens.text, action.down ? 0.17 : action.hovered ? 0.09 : 0))
            : action.down ? Tokens.selected : action.selected ? Tokens.panelSelection : action.hovered ? Tokens.hover : Tokens.surface
        border.width: action.visualFocus ? 1 : 0
        border.color: Tokens.focusRing
    }
    contentItem: Text {
        text: action.text
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.label
        font.weight: action.selected || Tokens.expressive ? Font.DemiBold : Font.Medium
        color: Tokens.text
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
}
