pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: context
    required property string executable
    required property string directory
    required property var modes
    property var attachments: []
    property string query: ""
    property var files: []
    property int revision: 0
    readonly property bool pasting: clipboard.running
    readonly property var results: {
        const needle = query.toLowerCase();
        return modes.filter(m => m.id.toLowerCase().includes(needle) || m.name.toLowerCase().includes(needle))
            .map(m => ({kind:"agent",name:m.id,description:Tr.t("assistantContext.toggle") + m.name}))
            .concat(files);
    }
    signal failed(string message)
    signal pasteText()
    signal chooseMode(string id)

    function clear(): void {
        ++revision;
        debounce.stop();
        query = "";
        files = [];
        attachments = [];
    }
    function search(value: string): void {
        ++revision;
        query = value;
        files = [];
        if (directory && executable) debounce.restart();
    }
    function remove(index: int): void {
        attachments = attachments.filter((_,i) => i !== index);
    }
    function add(item: var): bool {
        if (attachments.length >= 12) {
            failed(Tr.t("assistantContext.attachmentLimit"));
            return false;
        }
        attachments = attachments.concat([item]);
        return true;
    }
    function select(item: var): string {
        if (item.kind === "agent") {
            chooseMode(item.name);
            return "";
        }
        if (!attachments.some(a => a.kind === item.kind && a.name === item.name) && !add(item)) return "";
        return "@" + item.name + " ";
    }
    function paste(): void {
        if (clipboard.running || !executable) return;
        clipboard.session = revision;
        clipboard.running = true;
    }
    Timer {
        id: debounce
        interval: 110
        onTriggered: {
            if (lookup.running) {
                restart();
                return;
            }
            lookup.session = context.revision;
            lookup.command = [context.executable,"assistant-context",context.directory,context.query];
            lookup.running = true;
        }
    }
    Process {
        id: lookup
        property int session: 0
        stdout: SplitParser {
            onRead: text => {
                if (lookup.session !== context.revision) return;
                try {
                    const reply = JSON.parse(text);
                    if (reply.ok) context.files = reply.results;
                    else context.failed(reply.error.message);
                } catch (_) { context.failed(Tr.t("assistantContext.failedReadListFiles")); }
            }
        }
    }
    Process {
        id: clipboard
        property int session: 0
        command: [context.executable,"assistant-context","--paste"]
        stdout: SplitParser {
            onRead: text => {
                if (clipboard.session !== context.revision) return;
                try {
                    const reply = JSON.parse(text);
                    if (!reply.ok) {
                        if (["clipboard_unsupported","no_wayland"].includes(reply.error.code)) context.pasteText();
                        else context.failed(reply.error.message);
                    } else if (!reply.image) {
                        context.pasteText();
                    } else {
                        const used = context.attachments.reduce((sum,a) => sum + (a.data?.length ?? 0),0);
                        if (used + reply.image.data.length > 11184812) context.failed(Tr.t("assistantContext.sizeImagesMore8"));
                        else context.add(reply.image);
                    }
                } catch (_) { context.failed(Tr.t("assistantContext.failedImage")); }
            }
        }
    }
}
