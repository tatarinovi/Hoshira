pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../design"
import ".." as Panels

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
    background: Panels.PanelState {
        control: button
        active: button.accent
        container: Tokens.accent
        base: button.flat ? "transparent" : Tokens.surfaceHighest
        ink: active ? Tokens.accentInk : Tokens.text
        focusInk: Tokens.expressive && active ? Tokens.accentInk : Tokens.accent
        classicFocus: 1
        classicRadius: Tokens.corner(Tokens.gap)
        classicColor: button.accent ? Tokens.accent : button.hovered ? Tokens.hover : button.flat ? "transparent" : Tokens.surface
    }
    scale: !Tokens.expressive && down ? 0.94 : 1
    Behavior on scale { NumberAnimation { duration: Tokens.fade } }
    contentItem: YandexIcon { size: 20; kind: button.symbol; ink: button.ink }
}
