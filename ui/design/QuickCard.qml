pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    property bool highlighted: false
    property bool hovered: false
    Layout.fillWidth: true
    implicitHeight: 44 + Tokens.delta
    radius: Tokens.expressive ? Tokens.corner(highlighted ? 20 : 14) : Tokens.radius
    Behavior on radius {
        enabled: Tokens.expressive && !Tokens.reducedMotion
        SpringAnimation { spring: 6; damping: 0.4; epsilon: 0.1 }
    }
    color: Tokens.expressive
        ? Qt.tint(highlighted ? Tokens.secondaryContainer : Tokens.surfaceHigh,
            Qt.alpha(highlighted ? Tokens.secondaryContainerInk : Tokens.text, hovered ? .08 : 0))
        : highlighted ? Tokens.panelSelection : Qt.alpha(Tokens.text, hovered ? 0.12 : 0.065)
    Behavior on color { ColorAnimation { duration: Tokens.fade } }
}
