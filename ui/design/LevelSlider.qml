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
        height: 5
        radius: height / 2
        color: Tokens.hover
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
        implicitWidth: slider.pressed || slider.hovered ? 17 : 14
        implicitHeight: implicitWidth
        radius: width / 2
        color: slider.pressed || slider.visualFocus ? Tokens.text : Tokens.accent
        Behavior on implicitWidth { NumberAnimation { duration: Tokens.fade } }
    }
}
