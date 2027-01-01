import QtQuick
import QtQuick.Controls

TextField {
    id: inputField
    implicitHeight: 36
    leftPadding: Tokens.fieldPaddingX
    rightPadding: Tokens.fieldPaddingX
    font.family: Tokens.uiFont
    font.pixelSize: Tokens.body
    color: Tokens.text
    placeholderTextColor: Tokens.muted
    selectionColor: Tokens.expressive ? Tokens.primaryContainer : Tokens.panelSelection
    selectedTextColor: Tokens.expressive ? Tokens.primaryContainerInk : Tokens.text
    background: Rectangle {
        radius: Tokens.expressive ? Tokens.corner(12) : Tokens.radius
        color: Tokens.expressive ? (inputField.hovered ? Tokens.surfaceHighest : Tokens.surfaceHigh) : Tokens.surface
        border.color: inputField.activeFocus || !Tokens.expressive ? Tokens.focusRing
            : inputField.hovered ? Tokens.outline : Tokens.outlineVariant
        border.width: Tokens.expressive ? (inputField.activeFocus ? 2 : 1) : inputField.activeFocus ? 1 : 0
        Behavior on border.color { enabled: Tokens.expressive; ColorAnimation { duration: Tokens.fade } }
        Behavior on color { enabled: Tokens.expressive; ColorAnimation { duration: Tokens.fade } }
    }
}
