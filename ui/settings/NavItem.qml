pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "../design"

T.AbstractButton {
    id: button
    required property string iconPath
    required property bool selected
    property string detail: ""
    property bool compact: false
    Layout.fillWidth: true
    implicitHeight: Math.max(compact ? 45 : 56, contentItem.implicitHeight + 10)
    leftPadding: compact ? 7 : 12
    rightPadding: compact ? 5 : 10
    hoverEnabled: true
    HoverHandler {cursorShape: Qt.PointingHandCursor}
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Accessible.description: detail
    Hint { showing: (button.hovered || button.visualFocus) && (title.truncated || value.truncated); text: button.text + " · " + button.detail }
    background: HoverFill {
        radius: Tokens.radius
        targetColor: button.selected ? Tokens.panelSelection : button.hovered ? Tokens.hover : "transparent"
        border.width: button.visualFocus ? 1 : 0
        border.color: Tokens.accent
    }
    contentItem: RowLayout {
        spacing: button.compact ? 7 : 12
        Glyph {
            kind: button.iconPath
            ink: button.selected ? Tokens.accent : Tokens.muted
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            PageText {
                id: title
                Layout.fillWidth: true
                text: button.text
                color: button.selected ? Tokens.accent : Tokens.text
                font.pixelSize: Tokens.body
                font.weight: button.selected ? Font.DemiBold : Font.Medium
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }
            PageText {
                id: value
                Layout.fillWidth: true
                visible: !!text
                text: button.detail
                color: Qt.alpha(Tokens.text, 0.74)
                font.pixelSize: Tokens.caption
            }
        }
        Glyph { kind: "next"; size: 14; visible: !button.compact; ink: button.selected ? Tokens.accent : Tokens.muted }
    }
}
