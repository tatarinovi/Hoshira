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
    property bool showDetail: true
    Layout.fillWidth: true
    implicitHeight: Math.max(compact ? 36 : 52, contentItem.implicitHeight + 12)
    leftPadding: compact ? 8 : 12
    rightPadding: compact ? 4 : 12
    hoverEnabled: true
    HoverHandler {cursorShape: Qt.PointingHandCursor}
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Accessible.description: detail
    Accessible.selected: selected
    Hint {
        showing: (button.hovered || button.visualFocus) && (title.truncated || (!!button.detail && (!button.showDetail || value.truncated)))
        text: button.text + (button.detail ? " · " + button.detail : "")
    }
    background: HoverFill {
        radius: Tokens.radius
        targetColor: button.selected ? Tokens.panelSelection : button.hovered ? Tokens.hover : "transparent"
        border.width: button.visualFocus ? 1 : 0
        border.color: Tokens.focusRing
    }
    contentItem: RowLayout {
        spacing: button.compact ? 8 : 12
        Glyph {
            kind: button.iconPath
            size: 18
            ink: button.selected ? Tokens.fgAccent : Tokens.muted
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            PageText {
                id: title
                Layout.fillWidth: true
                text: button.text
                color: Tokens.text
                font.pixelSize: Tokens.body
                font.weight: button.selected ? Font.DemiBold : Font.Medium
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }
            PageText {
                id: value
                Layout.fillWidth: true
                visible: button.showDetail && !!text
                text: button.detail
                color: button.selected ? Tokens.onSelectionSecondary : Qt.alpha(Tokens.text, 0.74)
                font.pixelSize: Tokens.caption
            }
        }
    }
}
