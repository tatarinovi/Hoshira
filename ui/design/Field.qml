import QtQuick
import QtQuick.Controls

TextField {
    id: inputField
    implicitHeight: 36
    leftPadding: Tokens.radius
    rightPadding: Tokens.radius
    font.family: Tokens.uiFont
    font.pixelSize: Tokens.body
    color: Tokens.text
    placeholderTextColor: Tokens.muted
    selectionColor: Tokens.panelSelection
    selectedTextColor: Tokens.text
    background: Rectangle {
        radius: Tokens.radius
        color: Tokens.surface
        border.color: Tokens.accent
        border.width: inputField.activeFocus ? 1 : 0
    }
}
