pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import "../design"

T.AbstractButton {
    id: button
    property string symbol: ""
    property string tip: text
    property bool primary: false
    property bool highlighted: false
    property color swatch: "transparent"
    readonly property color inkColor: primary ? Tokens.accentInk : highlighted ? Tokens.accent : Tokens.text
    implicitWidth: text ? contentItem.implicitWidth+22 : 36
    implicitHeight: 36
    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    Accessible.name: tip
    opacity: enabled ? 1 : 0.42
    HoverHandler { enabled: button.enabled; cursorShape: Qt.PointingHandCursor }
    background: HoverFill {
        radius: Tokens.expressive ? Tokens.corner(height/2) : Tokens.radius
        targetColor: button.primary ? (button.hovered ? Qt.tint(Tokens.accent,Qt.alpha(Tokens.accentInk,0.12)) : Tokens.accent)
            : button.highlighted ? Tokens.panelSelection : button.hovered ? Tokens.hover : "transparent"
    }
    contentItem: Item {
        implicitWidth: contents.implicitWidth
        Row {
            id: contents
            anchors.centerIn: parent
            spacing: 7
            Glyph { visible: !!button.symbol; kind: button.symbol; ink: button.inkColor; size: 18; anchors.verticalCenter: parent.verticalCenter }
            Rectangle {
                visible: button.swatch.a>0
                width: 18; height: 18; radius: 9
                color: button.swatch
                border.color: button.highlighted ? Tokens.text : Qt.alpha(Tokens.text,0.25)
                border.width: button.highlighted ? 2 : 1
            }
            Text { visible: !!text; text: button.text; font.family: Tokens.uiFont; font.pixelSize: Tokens.label; font.weight: Font.Medium; color: button.inkColor; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Hint { showing: button.hovered && !button.down; text: button.tip }
}
