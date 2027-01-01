pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../design"

AbstractButton {
    id: button
    HoverHandler { enabled: button.enabled; cursorShape: Qt.PointingHandCursor }
    required property string symbol
    property bool accent: false
    property bool flat: false
    implicitWidth: 32
    implicitHeight: 32
    hoverEnabled: true
    opacity: enabled ? 1 : 0.4
    Accessible.name: text
    readonly property color ink: accent ? Tokens.accentInk : button.hovered ? Tokens.accent : Tokens.text
    Hint { showing: button.hovered; text: button.text }
    background: HoverFill {
        targetColor: button.accent ? Tokens.accent : button.hovered ? Tokens.hover : button.flat ? "transparent"
            : Tokens.expressive ? Tokens.surfaceHighest : Tokens.surface
        radius: Tokens.expressive ? Tokens.corner(button.down ? 9 : 16) : Tokens.corner(Tokens.gap)
        border.color: Tokens.accent
        border.width: button.visualFocus ? 1 : 0
    }
    scale: down ? 0.94 : 1
    Behavior on scale { NumberAnimation { duration: Tokens.fade } }
    contentItem: YandexIcon { size: 20; kind: button.symbol; ink: button.ink }
}
