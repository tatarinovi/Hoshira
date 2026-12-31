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
    selectionColor: Tokens.panelSelection
    selectedTextColor: Tokens.text
    background: Rectangle {
        radius: Tokens.radius
        color: Tokens.surface
        border.color: Tokens.focusRing
        border.width: inputField.activeFocus ? 1 : 0
    }
}
