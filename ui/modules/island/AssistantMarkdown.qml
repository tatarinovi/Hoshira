pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import "MessageBlocks.js" as Parser
import QtQuick.Layouts
import Quickshell
import "../../design"
import ".."

ColumnLayout {
    id: message
    objectName: "assistantMarkdown-" + role
    required property string source
    required property string role
    required property bool shell
    readonly property bool user: role === "user"
    readonly property bool markdown: role === "assistant" || (user && !source.trim().startsWith("!"))
    readonly property var parsed: ({})
    readonly property var blocks: markdown ? Parser.splitBlocks(source, parsed) : [{text:source,code:false}]
    spacing: Tokens.gap + 2
    property var openLink: url => Qt.openUrlExternally(url)
    readonly property color linkInk: {
        if (user) return Tokens.accentInk;
        // A custom dark accent can be as dark as the panel itself.
        const background = Tokens.brightness(Tokens.panel) + 0.05;
        for (let alpha = 0.76; alpha > 0; alpha -= 0.12) {
            const ink = Qt.tint(Tokens.text,Qt.alpha(Tokens.accent,alpha));
            const ratio = (Tokens.brightness(ink) + 0.05) / background;
            if (Math.max(ratio,1/ratio) >= 4.5) return ink;
        }
        return Tokens.text;
    }
    readonly property var style: ({
        size: Tokens.body + 1,
        mono: Tokens.monoFont,
        link: linkInk.toString(),
        ink: (user ? Tokens.accentInk : Tokens.text).toString(),
        fill: Qt.tint(user ? Tokens.accent : Tokens.panel,Qt.alpha(user ? Tokens.accentInk : Tokens.accent,0.15)).toString()
    })
    // Let Qt parse Markdown. The emitted HTML retains spans and paragraph
    // boundaries, so applying the palette needs no second Markdown parser.
    readonly property TextEdit reader: TextEdit {
        visible: false
        readOnly: true
        font.family: "sans-serif"
        font.pixelSize: 15
    }
    function document(markup: string): string {
        reader.textFormat = TextEdit.MarkdownText;
        reader.text = markup;
        reader.textFormat = TextEdit.RichText;
        const html = reader.getFormattedText(0,reader.length);
        reader.clear();
        return html;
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
                    lineHeight: 1
                    text: block.dataRow.language || Tr.t("common.code")
                    color: Tokens.muted
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                }
                PanelIcon {
                    objectName: "assistantCopy-" + message.role + "-" + block.index
                    glyph: feedback.running ? "check" : "clipboard"
                    text: feedback.running ? Tr.t("common.copied") : Tr.t("assistantMarkdown.copy")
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
                readonly property bool prose: message.markdown && !block.code
                readonly property string raw: block.dataRow.text || ""
                property string documentHtml: ""
                function refresh(): void {
                    // A Repeater delegate can outlive the parent message by one event turn.
                    if (!message?.reader) return;
                    documentHtml = prose && raw ? message.document(raw) : "";
                }
                Component.onCompleted: Qt.callLater(refresh)
                onRawChanged: Qt.callLater(refresh)
                onProseChanged: Qt.callLater(refresh)
                selectionColor: message.user && !block.code ? Tokens.accentInk : Tokens.accent
                selectedTextColor: message.user && !block.code ? Tokens.accent : Tokens.accentInk
                palette.link: message.linkInk
                text: prose ? Parser.styleDocument(documentHtml,message.style) : raw
                textFormat: prose ? TextEdit.RichText : TextEdit.PlainText
                onLinkActivated: link => {
                    if (prose && Parser.webLink(link)) message.openLink(link);
                }
                readonly property bool overLink: pointer.hovered && prose
                    && Parser.webLink(linkAt(pointer.point.position.x,pointer.point.position.y))
                HoverHandler {
                    id: pointer
                    cursorShape: body.overLink ? Qt.PointingHandCursor : Qt.IBeamCursor
                }
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                readOnly: true
                font.family: block.code || message.shell ? Tokens.monoFont : Tokens.uiFont
                font.pixelSize: block.code || message.role === "action" || message.shell ? Tokens.label : Tokens.body + 1
            }
        }
    }
}
