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
    implicitHeight: Math.max((compact ? 36 : 52) + (Tokens.expressive ? 4 : 0), contentItem.implicitHeight + 12)
    leftPadding: (compact ? 8 : 12) + (Tokens.expressive ? 4 : 0)
    rightPadding: (compact ? 4 : 12) + (Tokens.expressive ? 4 : 0)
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
        radius: Tokens.expressive ? Tokens.corner(button.down ? 12 : button.selected ? 28 : 16) : Tokens.radius
        Behavior on radius {
            enabled: Tokens.expressive && !Tokens.reducedMotion
            SpringAnimation { spring: 6; damping: 0.45; epsilon: 0.1 }
        }
        targetColor: Tokens.expressive
            ? button.selected ? Tokens.secondaryContainer : button.hovered ? Tokens.surfaceHighest : Tokens.surfaceLow
            : button.selected ? Tokens.panelSelection : button.hovered ? Tokens.hover : "transparent"
        border.width: button.visualFocus ? (Tokens.expressive ? 2 : 1) : 0
        border.color: Tokens.focusRing
    }
    contentItem: RowLayout {
        spacing: button.compact ? 8 : 12
        Glyph {
            kind: button.iconPath
            size: Tokens.expressive ? 20 : 18
            ink: button.selected ? (Tokens.expressive ? Tokens.secondaryContainerInk : Tokens.fgAccent) : Tokens.muted
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            PageText {
                id: title
                Layout.fillWidth: true
                text: button.text
                color: Tokens.expressive && button.selected ? Tokens.secondaryContainerInk : Tokens.text
                typeStyle: button.selected ? MaterialType.labelLargeEmphasized : MaterialType.labelLarge
                font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : Tokens.body
                font.weight: Tokens.expressive ? typeStyle.weight : button.selected ? Font.DemiBold : Font.Medium
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }
            PageText {
                id: value
                Layout.fillWidth: true
                visible: button.showDetail && !!text
                text: button.detail
                color: Tokens.expressive ? (button.selected ? Tokens.secondaryContainerInk : Tokens.muted)
                    : button.selected ? Tokens.onSelectionSecondary : Qt.alpha(Tokens.text, 0.74)
                typeStyle: MaterialType.bodySmall
                font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : Tokens.caption
            }
        }
    }
}
