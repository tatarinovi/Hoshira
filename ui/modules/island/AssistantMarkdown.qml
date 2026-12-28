pragma ComponentBehavior: Bound
import QtQuick
import "MessageBlocks.js" as Parser
import QtQuick.Layouts
import Quickshell
import "../../design"
import ".."

ColumnLayout {
    id: message
    required property string source
    required property string role
    required property bool shell
    readonly property bool user: role === "user"
    readonly property bool markdown: role === "assistant" || (user && !source.trim().startsWith("!"))
    readonly property var parsed: ({})
    readonly property var blocks: markdown ? Parser.splitBlocks(source, parsed) : [{text:source,code:false}]
    spacing: Tokens.gap

    Repeater {
        // Keep existing delegates while more tokens arrive for the last block.
        model: message.blocks.length
        delegate: Rectangle {
            id: block
            required property int index
            readonly property var dataRow: message.blocks[index] ?? {}
            readonly property bool code: !!dataRow.code
            readonly property int inset: code ? 12 : 0
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: body.implicitHeight + body.y + inset
            color: code ? Tokens.tint : "transparent"
            radius: Tokens.radius
            border.width: code ? 1 : 0
            border.color: Tokens.divider
            RowLayout {
                id: header
                visible: block.code
                width: parent.width-16
                x: 8
                y: 4
                spacing: 6
                Glyph { kind:"code"; size:16; ink:Tokens.accent }
                IslandLabel {
                    Layout.fillWidth: true
                    text: block.dataRow.language || "Код"
                    color: Tokens.muted
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }
                PanelIcon {
                    objectName: "assistantCopy-" + message.role + "-" + block.index
                    glyph: feedback.running ? "check" : "clipboard"
                    text: feedback.running ? "Скопировано" : "Скопировать код"
                    onClicked: {
                        Quickshell.clipboardText = block.dataRow.text;
                        feedback.restart();
                    }
                    Timer { id: feedback; interval: 1400 }
                }
            }
            TextEdit {
                id: body
                objectName: "assistantBody-" + message.role + "-" + block.index
                x: block.inset
                y: block.code ? header.height+8 : 0
                width: Math.max(0,parent.width - 2*x)
                color: message.user && !block.code ? Tokens.accentInk : Tokens.text
                palette.link: message.user ? Tokens.accentInk : Tokens.accent
                text: block.dataRow.text || ""
                textFormat: message.markdown && !block.code ? TextEdit.MarkdownText : TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                readOnly: true
                font.family: block.code || message.shell ? Tokens.monoFont : Tokens.uiFont
                font.pixelSize: block.code || message.role === "action" || message.shell ? Tokens.label : Tokens.body + 1
            }
        }
    }
}
