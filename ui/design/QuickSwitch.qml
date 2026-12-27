pragma ComponentBehavior: Bound
import QtQuick

ActionButton {
    id: toggle
    required property bool checkedState
    implicitWidth: 44
    implicitHeight: 36
    padding: 0
    Accessible.role: Accessible.CheckBox
    Accessible.checked: toggle.checkedState
    contentItem: Item {}
    background: Rectangle {
        color: "transparent"
        radius: Tokens.radius
        border.color: Tokens.accent
        border.width: toggle.visualFocus ? 1 : 0
        Rectangle {
            anchors.centerIn: parent
            width: 36; height: 21; radius: 11
            color: toggle.checkedState ? Tokens.accent : Qt.alpha(Tokens.text, toggle.hovered ? 0.3 : 0.18)
            Behavior on color { ColorAnimation { duration: Tokens.fade } }
            Rectangle {
                width: 15; height: 15; radius: 8; y: 3
                x: toggle.checkedState ? 18 : 3
                color: toggle.checkedState ? Tokens.accentInk : Tokens.text
                Behavior on x { NumberAnimation { duration: Tokens.fade; easing.type: Easing.OutCubic } }
            }
        }
    }
}
