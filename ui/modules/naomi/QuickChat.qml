pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import "../../design"
import "../../services"

Item {
    id: quick
    required property NaomiChat chat
    required property real available
    required property bool onLeft
    readonly property int gap: Tokens.gap
    readonly property real room: available - history.height - composer.height - 2 * gap
    readonly property int count: Math.min(chat.persona.count ?? 5, Math.max(1, Math.floor(room / (70 + Tokens.delta * 2 + gap))))
    readonly property var rows: visible ? chat.latest.slice(-count) : []
    readonly property real occupied: Math.min(room, column.height)
    height: Math.max(0, occupied) + history.height + composer.height + 2 * gap
    function focusEditor(): void { composer.focusEditor(); }
    component Hit: Region {
        required property Item target
        x: Math.round(quick.x + target.x)
        y: Math.round(quick.y + target.y)
        width: Math.round(target.width)
        height: Math.round(target.height)
        radius: Tokens.radius
    }
    readonly property Region hits: Region {
        regions: {
            const result = [quick.headerHit, quick.composerHit];
            for (let i = 0; i < messages.count; ++i) {
                const bubble = messages.itemAt(i) as ChatBubble;
                if (bubble) result.push(bubble.hit);
            }
            return result;
        }
    }
    readonly property Region headerHit: Hit { target: history }
    readonly property Region composerHit: Hit { target: composer }
    ActionButton {
        id: history
        x: quick.onLeft ? parent.width - width : 0
        text: Tr.t("common.allHistory")
        leadingGlyph: "history"
        background: PopupSurface { color: history.hovered ? Qt.tint(Tokens.panel, Tokens.hover) : Tokens.panel }
        onClicked: quick.chat.show("history")
    }
    Item {
        id: viewport
        y: history.height + quick.gap
        width: parent.width
        height: Math.max(0, quick.occupied)
        clip: true
        Column {
            id: column
            width: parent.width
            y: viewport.height - height
            spacing: quick.gap
            Repeater {
                id: messages
                model: quick.rows
                ChatBubble {
                    id: bubble
                    required property var modelData
                    chat: quick.chat
                    row: modelData
                    compact: true
                    span: quick.width
                    lines: Math.max(1, Math.min(7, Math.floor((quick.room / quick.rows.length - 51) / (Tokens.body + 4))))
                    x: mine ? quick.width - width : 0
                    hit: Region {
                        x: Math.round(quick.x + bubble.x)
                        y: Math.round(quick.y + viewport.y + Math.max(0, column.y + bubble.y))
                        width: Math.round(bubble.width)
                        height: Math.max(0, Math.round(bubble.height + Math.min(0, column.y + bubble.y)))
                        radius: bubble.corner
                    }
                }
            }
        }
    }
    ChatComposer { id: composer; width: parent.width; anchors.bottom: parent.bottom; chat: quick.chat }
}
