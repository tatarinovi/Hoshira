pragma ComponentBehavior: Bound
import QtQuick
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
    readonly property var blocks: markdown ? splitBlocks(source) : [{text:source,code:false}]
    spacing: Tokens.gap

    // Disable image syntax and inline HTML before passing prose to Qt's Markdown
    // renderer. No remote or local resources are loaded from conversation text.
    function prose(text: string): string {
        return text.replace(/</g,"&lt;")
            .replace(/!\[([^\[\]\n]*)\]\([^()\n]*\)/g,"$1")
            .replace(/!(?=\[)/g,"&#33;");
    }
    function splitBlocks(value: string): var {
        const result = [];
        let lines = [];
        let fence = "";
        let language = "";
        function flush() {
            const text = lines.join("\n");
            if (fence) result.push({code:true,text:text,language:language});
            else if (text.trim()) result.push({code:false,text:prose(text)});
            lines = [];
        }
        for (const line of value.split(/\r?\n/)) {
            const match = line.match(/^ {0,3}(`{3,}|~{3,})(.*)$/);
            if (!match) lines.push(line);
            else if (!fence) {
                flush();
                fence = match[1];
                language = match[2].trim().split(/\s/)[0];
            } else if (match[1].startsWith(fence) && !match[2].trim()) {
                flush();
                fence = "";
            } else lines.push(line);
        }
        // Open fences are common during streaming.
        flush();
        return result;
    }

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
