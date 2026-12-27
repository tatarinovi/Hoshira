pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "../design"

T.AbstractButton {
    id: button
    required property string iconPath
    required property bool selected
    Layout.fillWidth: true
    implicitHeight: 44
    leftPadding: 13
    rightPadding: 4
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    background: Rectangle {
        radius: 12
        color: button.selected ? Tokens.panelSelection : button.hovered ? Tokens.hover : "transparent"
        border.width: button.visualFocus ? 1 : 0
        border.color: Tokens.accent
        Behavior on color { ColorAnimation { duration: Tokens.fade } }
    }
    contentItem: RowLayout {
        spacing: 12
        Glyph {
            kind: button.iconPath
            ink: button.selected ? Tokens.accent : Tokens.muted
        }
        PageText {
            Layout.fillWidth: true
            text: button.text
            color: button.selected ? Tokens.text : Tokens.muted
            font.pixelSize: Tokens.body
            font.weight: button.selected ? Font.DemiBold : Font.Medium
        }
    }
}
