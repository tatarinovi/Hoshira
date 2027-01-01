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
            width: Tokens.expressive ? 42 : 36
            height: Tokens.expressive ? 25 : 21
            radius: Tokens.corner(Tokens.expressive ? 13 : 11)
            border.width: Tokens.expressive && !toggle.checkedState ? 2 : 0
            border.color: Tokens.expressive ? Tokens.outline : Tokens.muted
            color: toggle.checkedState ? Tokens.accent
                : Tokens.expressive ? Tokens.surfaceHighest : Qt.alpha(Tokens.text, toggle.hovered ? 0.3 : 0.18)
            Behavior on color { ColorAnimation { duration: Tokens.fade } }
            Rectangle {
                width: !Tokens.expressive ? 15 : toggle.down ? 22 : toggle.checkedState ? 19 : 13
                height: width
                radius: width / 2
                y: (parent.height - height) / 2
                property real centerX: toggle.checkedState ? parent.width - parent.height / 2 : parent.height / 2
                x: centerX - width / 2
                Behavior on width {
                    enabled: Tokens.expressive && !Tokens.reducedMotion
                    SpringAnimation { spring: 6; damping: 0.45; epsilon: 0.1 }
                }
                color: toggle.checkedState ? Tokens.accentInk : Tokens.expressive ? Tokens.outline : Tokens.text
                Rectangle {
                    anchors.centerIn: parent
                    width: 32
                    height: width
                    radius: width / 2
                    visible: Tokens.expressive && opacity > 0
                    color: toggle.checkedState ? Tokens.accentInk : Tokens.text
                    opacity: !Tokens.expressive ? 0 : toggle.down ? .14 : toggle.hovered ? .08 : 0
                    Behavior on opacity { NumberAnimation { duration: Tokens.fade } }
                }
                Loader {
                    anchors.centerIn: parent
                    active: Tokens.expressive && toggle.checkedState
                    sourceComponent: Glyph { kind: "check"; ink: Tokens.accent; size: 15; stroke: 2.5 }
                }
                Behavior on centerX { NumberAnimation { duration: Tokens.fade; easing.type: Easing.OutCubic } }
            }
        }
    }
}
