pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import "../design"

// Only morph the fill. The hit area and keyboard target stay stationary.
HoverFill {
    required property T.AbstractButton control
    required property color classicColor
    property real classicRadius: Tokens.radius
    property int classicFocus: 0
    property bool active: false
    property color base: "transparent"
    property color container: Tokens.primaryContainer
    property color ink: active ? Tokens.primaryContainerInk : Tokens.text
    property real restingRadius: height / 2
    property color focusInk: Tokens.focusRing
    readonly property real stateAlpha: !control.enabled ? 0
        : control.down || control.visualFocus ? 0.10 : control.hovered ? 0.08 : 0
    radius: Tokens.expressive
        ? Math.min(height / 2, Tokens.corner(control.down ? 8 : restingRadius))
        : classicRadius
    targetColor: Tokens.expressive ? Qt.tint(active ? container : base, Qt.alpha(ink, stateAlpha)) : classicColor
    border.width: control.visualFocus ? (Tokens.expressive ? 2 : classicFocus) : 0
    border.color: focusInk
    Behavior on radius {
        enabled: Tokens.expressive && !Tokens.reducedMotion
        SpringAnimation {
            spring: Tokens.springStiffness("fast")
            damping: Tokens.springDamping("fast")
            epsilon: 0.1
        }
    }
}
