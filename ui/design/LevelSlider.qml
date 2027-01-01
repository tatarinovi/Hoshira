pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T

T.Slider {
    id: slider
    implicitHeight: Tokens.expressive ? 44 : 28
    implicitWidth: 140
    horizontalPadding: Tokens.gap
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    opacity: enabled ? 1 : 0.4
    background: Rectangle {
        x: slider.leftPadding
        y: (slider.height - height) / 2
        width: slider.availableWidth
        height: Tokens.expressive ? 16 : 5
        radius: Tokens.corner(height / 2)
        id: rail
        // Leave the actual handle geometry in Qt's hands for pointer and keyboard input.
        readonly property real thumb: slider.handle?.width ?? 0
        readonly property real end: slider.visualPosition * Math.max(0, width - thumb)
        color: Tokens.expressive ? "transparent" : Tokens.hover
        Rectangle {
            visible: Tokens.expressive
            x: Math.min(rail.width, rail.end + rail.thumb + 4)
            width: Math.max(0, rail.width - x)
            height: parent.height
            radius: parent.radius
            topLeftRadius: Math.min(radius, Tokens.corner(2))
            bottomLeftRadius: topLeftRadius
            color: slider.mirrored ? Tokens.accent : Tokens.secondaryContainer
            Rectangle {
                visible: !slider.mirrored && parent.width > 11
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 4; height: 4; radius: 2
                color: Tokens.secondaryContainerInk
            }
        }
        Rectangle {
            width: Tokens.expressive ? Math.max(0, rail.end - 4) : slider.visualPosition * parent.width
            height: parent.height
            radius: parent.radius
            topRightRadius: Tokens.expressive ? Math.min(radius, Tokens.corner(2)) : radius
            bottomRightRadius: topRightRadius
            Rectangle {
                visible: Tokens.expressive && slider.mirrored && parent.width > 11
                anchors.left: parent.left
                anchors.leftMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 4; height: 4; radius: 2
                color: Tokens.secondaryContainerInk
            }
            color: Tokens.expressive && slider.mirrored ? Tokens.secondaryContainer : Tokens.accent
        }
    }
    handle: Rectangle {
        x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
        y: (slider.height - height) / 2
        implicitWidth: Tokens.expressive ? (slider.pressed ? 2 : 4)
            : slider.pressed || slider.hovered ? 17 : 14
        implicitHeight: Tokens.expressive ? Math.min(slider.height, 44) : implicitWidth
        radius: width / 2
        color: slider.pressed || slider.visualFocus ? Tokens.text : Tokens.accent
        border.width: Tokens.expressive && slider.visualFocus ? 1 : 0
        border.color: Tokens.panel
        Behavior on implicitHeight {
            enabled: Tokens.expressive && !Tokens.reducedMotion
            SpringAnimation { spring: Tokens.springStiffness("fast"); damping: Tokens.springDamping("fast"); epsilon: 0.1 }
        }
        Behavior on implicitWidth { NumberAnimation { duration: Tokens.expressive ? Tokens.effectFast : Tokens.fade } }
    }
}
