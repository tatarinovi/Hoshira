pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T

T.AbstractButton {
    id: action
    HoverHandler { enabled: action.enabled; cursorShape: Qt.PointingHandCursor }
    property bool selected: false
    property bool connected: false
    property bool joinLeft: false
    property bool joinRight: false
    readonly property color buttonInk: Tokens.expressive && selected
        ? (connected ? Tokens.accentInk : Tokens.primaryContainerInk) : Tokens.text
    property string leadingGlyph: ""
    property string trailingGlyph: ""
    implicitWidth: Math.max(Tokens.itemHeight, contentItem.implicitWidth + Math.max(20, leftPadding + rightPadding))
    implicitHeight: Tokens.expressive ? 40 : Tokens.itemHeight + 4
    leftPadding: leadingGlyph ? 29 : 9
    rightPadding: trailingGlyph ? 29 : 9
    Loader {
        active: !!action.leadingGlyph
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: Glyph { ink: Tokens.expressive ? action.buttonInk : Tokens.accent; kind: action.leadingGlyph; size: 17 }
    }
    Loader {
        active: !!action.trailingGlyph
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: Glyph { ink: Tokens.expressive ? action.buttonInk : Tokens.accent; kind: action.trailingGlyph; size: 17 }
    }
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    // Highlighted commands are still buttons. Only real choices report a checked state.
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.checkable: Accessible.role === Accessible.RadioButton || Accessible.role === Accessible.CheckBox
    Accessible.checked: Accessible.checkable && selected
    opacity: enabled ? 1 : 0.45
    background: HoverFill {
        // Only interior corners connect. Selection expands to a full pill.
        property real outer: Tokens.corner(action.down && !action.connected ? 12 : height / 2)
        property real inner: Tokens.corner(action.down ? 4 : action.selected ? height / 2 : 8)
        radius: Tokens.expressive ? outer : Tokens.radius
        topLeftRadius: Tokens.expressive && action.joinLeft ? inner : radius
        bottomLeftRadius: topLeftRadius
        topRightRadius: Tokens.expressive && action.joinRight ? inner : radius
        bottomRightRadius: topRightRadius
        component ShapeMotion: SpringAnimation {
            spring: Tokens.springStiffness("fast")
            damping: Tokens.springDamping("fast")
            epsilon: 0.1
        }
        Behavior on outer { enabled: Tokens.expressive && !Tokens.reducedMotion; ShapeMotion {} }
        Behavior on inner { enabled: Tokens.expressive && !Tokens.reducedMotion; ShapeMotion {} }
        readonly property color selectedFill: action.connected ? Tokens.accent : Tokens.primaryContainer
        targetColor: Tokens.expressive
            ? Qt.tint(action.selected ? selectedFill : Tokens.surfaceHigh,
                Qt.alpha(action.buttonInk, action.down ? 0.1 : action.visualFocus ? 0.1 : action.hovered ? 0.08 : 0))
            : action.down ? Tokens.selected : action.selected ? Tokens.panelSelection : action.hovered ? Tokens.hover : Tokens.surface
        border.width: action.visualFocus ? (Tokens.expressive ? 2 : 1) : 0
        border.color: action.connected && action.selected && Tokens.expressive ? Tokens.accentInk : Tokens.focusRing
    }
    contentItem: Text {
        text: action.text
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.expressive ? MaterialType.labelLarge.pixelSize : Tokens.label
        font.letterSpacing: Tokens.expressive ? MaterialType.labelLarge.letterSpacing : 0
        font.weight: Tokens.expressive ? MaterialType.labelLarge.weight : action.selected ? Font.DemiBold : Font.Medium
        color: action.buttonInk
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
}
