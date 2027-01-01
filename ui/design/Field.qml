import QtQuick
import QtQuick.Controls

TextField {
    id: inputField
    implicitHeight: Tokens.expressive ? Math.max(48, contentHeight + 16) : 36
    leftPadding: Tokens.expressive ? 16 : Tokens.fieldPaddingX
    rightPadding: Tokens.expressive ? 16 : Tokens.fieldPaddingX
    font.family: Tokens.expressive ? MaterialType.bodyLarge.family : Tokens.uiFont
    font.pixelSize: Tokens.expressive ? MaterialType.bodyLarge.pixelSize : Tokens.body
    font.letterSpacing: Tokens.expressive ? MaterialType.bodyLarge.letterSpacing : 0
    color: Tokens.text
    placeholderTextColor: Tokens.muted
    selectionColor: Tokens.expressive ? Tokens.primaryContainer : Tokens.panelSelection
    selectedTextColor: Tokens.expressive ? Tokens.primaryContainerInk : Tokens.text
    background: Rectangle {
        radius: Tokens.expressive ? Tokens.corner(4) : Tokens.radius
        color: Tokens.expressive ? (inputField.hovered ? Tokens.surfaceHighest : Tokens.surfaceHigh) : Tokens.surface
        border.color: inputField.activeFocus || !Tokens.expressive ? Tokens.focusRing
            : inputField.hovered ? Tokens.text : Tokens.outline
        border.width: Tokens.expressive ? (inputField.activeFocus ? 2 : 1) : inputField.activeFocus ? 1 : 0
        Behavior on border.color { enabled: Tokens.expressive; ColorAnimation { duration: Tokens.effectFast } }
        Behavior on color { enabled: Tokens.expressive; ColorAnimation { duration: Tokens.effectFast } }
    }
}
