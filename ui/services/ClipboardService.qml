pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    required property string executable
    readonly property bool active: worker.running
    property bool paused: false
    property bool ready: false
    property string issue: ""
    property var rows: []
    signal preview(int entryId, string source)
    property int previewClients: 0
    property bool hasPreviewFiles: false
    // Let a quick reopen reuse the files. Keep this outside the one-shot
    // paste deadline so cleanup cannot interrupt a focus check.
    Timer {
        interval: 1000
        running: service.ready && service.hasPreviewFiles && service.previewClients === 0
        onTriggered: {
            service.hasPreviewFiles = false;
            service.send({op:"release_previews"});
        }
    }
    signal inspected(int entryId, var action)
    // At most one copy can be in flight, even across Loader replacements.
    property var copying: null
    signal copied(real source, var owner)
    function copyEntry(entryId: int, owner: var): void {
        if (!ready || !active || copying) return;
        copying = {id:entryId, owner};
        send({op:"copy", id:entryId});
    }
    signal pasteSkipped

    property var link: null
    readonly property bool wanted: !!link?.preferences?.clipboard_history
    property bool retryPaused: false
    function reconcile(): void {
        if (wanted) start();
        else {
            retry.stop();
            retryPaused = false;
            if (worker.running) worker.running = false;
        }
    }
    onWantedChanged: Qt.callLater(reconcile)
    onExecutableChanged: if (wanted) Qt.callLater(reconcile)
    Component.onCompleted: if (wanted) Qt.callLater(reconcile)
    Timer {
        id: retry
        interval: 500
        onTriggered: {
            interval = Math.min(30000, interval * 2);
            if (service.wanted) service.start();
        }
    }
    function enableHistory(value: bool): void {
        if (link) link.setOption("clipboard_history", value);
        else if (value) start();
        else send({op:"stop"});
    }
    function start(): void {
        if (worker.running || !executable)
            return;
        issue = "";
        worker.command = [executable, "clipboard", "watch"];
        worker.running = true;
    }
    function send(command: var): void {
        if (worker.running && ready)
            worker.write(JSON.stringify(command) + "\n");
    }
    Process {
        id: worker
        stdinEnabled: true
        stdout: SplitParser {
            onRead: text => {
                try {
                    const reply = JSON.parse(text);
                    if (!reply.ok) {
                        service.issue = reply.error.message;
                    } else if (reply.paste_skipped) {
                        service.pasteSkipped();
                    } else if (reply.action_id !== undefined) {
                        service.inspected(reply.action_id, reply.action);
                    } else if (reply.preview_id !== undefined) {
                        if (reply.releasable && reply.source) service.hasPreviewFiles = true;
                        service.preview(reply.preview_id, reply.source ?? "");
                    } else if (reply.rows !== undefined) {
                        retry.interval = 500;
                        if (!service.ready && service.retryPaused && !reply.paused) {
                            worker.write(JSON.stringify({op:"pause", value:true}) + "\n");
                            service.retryPaused = false;
                            return;
                        }
                        service.rows = reply.rows;
                        service.paused = reply.paused;
                        service.ready = true;
                        service.issue = reply.message;
                        const request = service.copying;
                        // Copy fails only if the row disappeared. A transform
                        // also reports copied, but has no paste source.
                        if (request && (reply.paste_source || !reply.rows.some(r => r.id === request.id)))
                            service.copying = null;
                        if (reply.copied)
                            service.copied(reply.paste_source ?? 0, request?.owner ?? null);
                    }
                } catch (e) {
                    service.issue = Tr.t("clipboardService.failedGetHistory");
                }
            }
        }
        onExited: (code, status) => {
            if (service.wanted) {
                if (service.ready) service.retryPaused = service.paused;
                retry.restart();
            }
            service.copying = null;
            service.hasPreviewFiles = false;
            service.rows = [];
            service.ready = false;
            service.paused = false;
            if (code === 0)
                service.issue = "";
            else if (!service.issue)
                service.issue = Tr.t("clipboardService.noAccessClipboardWayland");
        }
    }
}
