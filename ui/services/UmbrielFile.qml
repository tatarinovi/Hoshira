pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import "UmbrielDraft.js" as Draft

Scope {
    id: file
    required property string executable
    property bool needsSchema: false
    property var schema: []
    property string schemaIssue: ""
    property var snapshot: null
    property var changes: []
    readonly property var draft: Draft.apply(snapshot?.local ?? {}, changes)
    readonly property var effective: Draft.merge(snapshot?.inherited ?? {}, draft)
    readonly property bool ready: !!snapshot
    readonly property bool dirty: changes.length > 0
    readonly property bool busy: process.running
    property int remaining: 0
    property string issue: ""
    property string feedback: ""
    signal refreshed()

    function get(path: var, fallback: var): var { return Draft.read(effective, path, fallback); }
    function local(path: var, fallback: var): var { return Draft.read(draft, path, fallback); }
    function inherited(path: var, fallback: var): var { return Draft.read(snapshot?.inherited ?? {}, path, fallback); }
    function has(path: var): bool { return local(path, undefined) !== undefined; }
    function set(path: var, value: var): void {
        if (!ready || busy) return;
        changes = Draft.patch(snapshot.local, changes, path, value);
        feedback = "";
        issue = "";
    }
    function reset(path: var): void { set(path, null); }
    function refresh(): void {
        if (busy || !executable) return;
        feedback = "";
        issue = "";
        process.command = [executable, "--json", "umbriel", "get"];
        process.running = true;
    }
    function save(): void {
        if (!dirty || busy || !ready) return;
        issue = "";
        feedback = "";
        process.command = [executable, "--json", "umbriel", "apply", snapshot.revision];
        process.running = true;
    }
    function confirm(keep: bool): void {
        if (remaining > 0 && busy) process.write(keep ? "confirm\n" : "cancel\n");
        remaining = 0;
    }
    function receive(line: string): void {
        try {
            const result = JSON.parse(line);
            if (!result.ok) {
                issue = result.error?.message ?? Tr.t("umbrielFile.failedApplySettingsUmbriel");
                return;
            }
            if (result.event === "preview") {
                remaining = result.seconds;
                return;
            }
            changes = [];
            snapshot = result;
            feedback = result.reverted ? Tr.t("umbrielFile.changesReverted") : result.changed ? Tr.t("umbrielFile.savedConfigToml") : "";
            refreshed();
        } catch (_) {
            issue = Tr.t("common.failedReadReplyHoshira");
        }
    }

    Component.onCompleted: refresh()
    Timer {
        interval: 1000
        repeat: true
        running: file.remaining > 0
        onTriggered: file.remaining--
    }
    Process {
        id: process
        stdinEnabled: true
        onStarted: if (command[3] === "apply") write(JSON.stringify(file.changes) + "\n")
        stdout: SplitParser { onRead: line => file.receive(line) }
        onExited: code => {
            file.remaining = 0;
            if (code !== 0 && !file.issue) file.issue = Tr.t("umbrielFile.errorConnectionUmbriel");
        }
    }
    Process {
        command: ["umbriel", "config", "schema", "--json"]
        running: file.needsSchema
        stdout: StdioCollector {
            onStreamFinished: {
                try { file.schema = JSON.parse(text).options ?? []; }
                catch (_) { file.schemaIssue = Tr.t("umbrielFile.failedGetListUmbriel"); }
            }
        }
        onExited: code => { if (code !== 0) file.schemaIssue = Tr.t("umbrielFile.commandUmbrielConfigSchemaUnavailable"); }
    }
}
