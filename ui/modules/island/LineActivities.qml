pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"
import ".." as Panels

AbstractButton {
    id: button
    required property LiveActivities live
    required property bool active
    readonly property int count: live.keys.length
    readonly property color ink: Tokens.expressive && active ? Tokens.primaryContainerInk : Tokens.text
    // Keep the configured order unless OpenCode is waiting for a decision.
    Binding {
        target: button.live
        property: "selected"
        value: button.live.decision && button.live.keys.includes("assistant") ? "assistant" : button.live.keys[0] ?? ""
    }
    implicitWidth: 182
    visible: count > 0
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: [live.title, live.detail, live.value].filter(Boolean).join(" · ")
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Hint { showing: button.hovered && !button.active; text: button.Accessible.name }
    background: Panels.PanelState {
        anchors.fill: parent
        anchors.margins: 4
        control: button
        active: button.active
        classicColor: button.active ? Tokens.selected : button.hovered ? Tokens.hover : "transparent"
        classicFocus: 2
    }
    contentItem: Item {
        RowLayout {
            anchors.centerIn: parent
            width: Math.max(0, parent.width - (parent.width < 60 ? 8 : 24))
            spacing: 6
            Glyph {
                kind: button.live.info.icon
                size: 16
                ink: button.live.selected === "record" ? Tokens.warning : button.ink
            }
            Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                visible: button.width >= 104
                text: button.live.label
                textFormat: Text.PlainText
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.label
                font.weight: Font.DemiBold
                color: button.ink
                elide: Text.ElideRight
            }
            Text {
                visible: !!text && button.width >= 88
                Layout.maximumWidth: Math.min(68, button.width * .4)
                text: button.live.value
                textFormat: Text.PlainText
                font.family: Tokens.numberFont
                font.features: ({"tnum": 1})
                font.pixelSize: Tokens.caption
                color: button.ink
                elide: Text.ElideRight
            }
            Text {
                visible: button.count > 1 && button.width >= 64 && (button.width >= 120 || !button.live.value)
                text: "+" + (button.count - 1)
                font.family: Tokens.numberFont
                font.pixelSize: Tokens.caption
                color: button.active && Tokens.expressive ? button.ink : Tokens.accent
            }
        }
        UpdateProgress {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            width: Math.max(0, parent.width - 28)
            height: 2
            step: button.live.step
            visible: !!step && width > 0
        }
    }
}
