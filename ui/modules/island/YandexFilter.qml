pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../design"

AbstractButton {
    id: control
    required property bool selected
    hoverEnabled: true
    horizontalPadding: 13
    implicitWidth: contentItem.implicitWidth + 2 * horizontalPadding
    implicitHeight: 28 + Math.max(0, Tokens.delta)
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    background: HoverFill {
        radius: Tokens.corner(height / 2)
        targetColor: control.selected ? Tokens.accent : control.hovered || control.visualFocus ? Tokens.hover : "transparent"
        border.width: control.visualFocus ? 1 : 0
        border.color: Tokens.text
    }
    contentItem: IslandLabel {
        text: control.text
        color: control.selected ? Tokens.accentInk : Tokens.text
        font.weight: control.selected ? Font.DemiBold : Font.Medium
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        lineHeight: 1
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
    }
}
