pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io
import "../design"

// Serialize updates so a wallpaper change cannot drop a pending restore.
Scope {
    id: sync
    required property var link
    property var info: ({})
    property var issues: ({})
    property bool pending: false
    property bool inspectPending: false
    readonly property bool busy: worker.running || inspectPending
    readonly property string colors: JSON.stringify({light: Tokens.light, colors: [Tokens.accent, Tokens.secondaryAccent,
        Tokens.panel, Tokens.text, Tokens.muted, Tokens.warning].map(c => c.toString())})
    readonly property string signature: link.ready && !link.needsUpdate && link.executable
        ? JSON.stringify([colors, link.preferences.integrations, link.preferences.theme,
            link.preferences.text_size, link.fonts, link.executable]) : ""
    onSignatureChanged: if (signature) settle.restart()
    Timer {
        id: settle
        interval: 400
        onTriggered: sync.retry()
    }
    function refresh(): void {
        inspectPending = true;
        drain();
    }
    function retry(): void {
        pending = true;
        drain();
    }
    function drain(): void {
        if (!signature || worker.running) return;
        if (pending) {
            pending = false;
            launch("sync", [colors]);
        } else if (inspectPending) {
            inspectPending = false;
            launch("list", []);
        }
    }
    function launch(action: string, args: var): void {
        worker.action = action;
        worker.command = [link.executable, "integrations", action].concat(args);
        worker.running = true;
    }
    Process {
        id: worker
        property string action
        stdout: StdioCollector { id: result }
        onExited: code => {
            let reply = {};
            try { reply = JSON.parse(result.text); } catch (_) {}
            const error = reply.error?.message ?? Tr.t("integrationSync.failedRefreshIntegrations");
            if (action === "list") {
                if (reply.ok) sync.info = reply;
                else sync.issues = {system: error};
            } else {
                sync.issues = reply.issues ?? {system: error};
            }
            Qt.callLater(sync.drain);
        }
    }
}
