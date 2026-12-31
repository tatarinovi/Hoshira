pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import "../../services"
import "../../design"

Rectangle {
    id: bubble
    required property NaomiChat chat
    property Region hit
    required property var row
    required property real span
    property bool compact: false
    property int lines: 4
    readonly property bool mine: row.role === "user"
    readonly property bool pending: row.status === "pending"
    readonly property string body: (pending ? chat.live || row.text : row.text) ?? ""
    readonly property string failure: row.error || (row.status === "cancelled" ? Tr.t("common.stopped") : "")
    readonly property bool retry: chat.retryable && row.id === chat.tail?.id
    readonly property int pad: Tokens.gap + 4
    readonly property int corner: Tokens.radius + 5
    width: Math.min(span, Math.max(compact ? 128 : 192, Math.ceil(message.implicitWidth) + 2 * pad,
        failure ? span : 0, header.implicitWidth + 2 * pad))
    height: stack.implicitHeight + pad + 6
    radius: corner
    color: mine ? Qt.tint(Tokens.panel, Qt.alpha(Tokens.accent, Tokens.light ? 0.28 : 0.21)) : Qt.alpha(Tokens.panel, 0.98)
    border.color: Qt.alpha(mine ? Tokens.accent : Tokens.text, mine ? 0.23 : 0.10)
    Column {
        id: stack
        x: bubble.pad
        y: 6
        width: parent.width - 2 * x
        spacing: 3
        Row {
            id: header
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, Math.max(20, stack.width - (bubble.compact ? 32 : 82)))
                color: bubble.mine ? Tokens.text : Tokens.accent
                text: bubble.mine ? bubble.chat.persona.user : bubble.chat.persona.name
                textFormat: Text.PlainText
                font.family: Tokens.uiFont; font.pixelSize: Tokens.caption; font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                visible: !bubble.compact
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(new Date(bubble.row.time), "HH:mm")
                color: Tokens.muted
                font.family: Tokens.numberFont; font.pixelSize: Tokens.caption
            }
            ActionButton {
                implicitHeight: 22; implicitWidth: 23
                enabled: !!bubble.body
                Accessible.name: Tr.t("common.copy")
                contentItem: Item {
                    Glyph { anchors.centerIn: parent; kind: copied.running ? "check" : "shot_copy"; size: 14; ink: Tokens.muted }
                }
                onClicked: {
                    Quickshell.clipboardText = bubble.body;
                    copied.restart();
                }
                Timer { id: copied; interval: 1100 }
            }
        }
        Text {
            id: message
            width: stack.width
            visible: !!text
            text: bubble.compact && bubble.body.length > 1200 ? bubble.body.slice(0, 1200).replace(/[\uD800-\uDBFF]$/, "") + "…"
                : bubble.body || (bubble.pending ? Tr.t("chatBubble.thinking") : "")
            textFormat: Text.PlainText
            color: Tokens.text
            font.family: Tokens.uiFont; font.pixelSize: Tokens.body
            wrapMode: Text.Wrap
            maximumLineCount: bubble.compact ? bubble.lines : 2147483647
            elide: bubble.compact ? Text.ElideRight : Text.ElideNone
            MouseArea {
                anchors.fill: parent
                enabled: bubble.compact && (message.truncated || bubble.body.length > 1200)
                cursorShape: Qt.PointingHandCursor
                onClicked: bubble.chat.show("history")
            }
        }
        Text {
            width: stack.width
            visible: !!text
            text: bubble.failure
            textFormat: Text.PlainText
            color: Tokens.warning
            font.family: Tokens.uiFont; font.pixelSize: Tokens.label
            wrapMode: Text.Wrap
        }
        ActionButton {
            visible: bubble.retry
            enabled: !bubble.chat.problem
            leadingGlyph: "reset"
            text: Tr.t("common.retry")
            onClicked: bubble.chat.send(true)
        }
    }
}
