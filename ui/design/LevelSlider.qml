pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T

T.Slider {
    id: slider
    implicitHeight: 28
    implicitWidth: 140
    horizontalPadding: Tokens.gap
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    opacity: enabled ? 1 : 0.4
    background: Rectangle {
        x: slider.leftPadding
        y: (slider.height - height) / 2
        width: slider.availableWidth
        height: Tokens.expressive ? 12 : 5
        radius: Tokens.corner(height / 2)
        color: Tokens.expressive ? Tokens.track : Tokens.hover
        Rectangle {
            width: slider.visualPosition * parent.width
            height: parent.height
            radius: parent.radius
            color: Tokens.accent
        }
    }
    handle: Rectangle {
        x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
        y: (slider.height - height) / 2
        implicitWidth: Tokens.expressive ? (slider.pressed ? 3 : 5)
            : slider.pressed || slider.hovered ? 17 : 14
        implicitHeight: Tokens.expressive ? (slider.hovered || slider.pressed ? 28 : 24) : implicitWidth
        radius: width / 2
        color: slider.pressed || slider.visualFocus ? Tokens.text : Tokens.accent
        border.width: Tokens.expressive ? 1 : 0
        border.color: Tokens.panel
        Behavior on implicitHeight {
            enabled: Tokens.expressive && !Tokens.reducedMotion
            SpringAnimation { spring: 6; damping: 0.4; epsilon: 0.1 }
        }
        Behavior on implicitWidth { NumberAnimation { duration: Tokens.fade } }
    }
}
