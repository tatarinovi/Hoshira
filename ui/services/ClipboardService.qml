pragma ComponentBehavior: Bound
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
    signal inspected(int entryId, var action)
    signal copied(real source)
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
                        if (reply.copied)
                            service.copied(reply.paste_source ?? 0);
                    }
                } catch (e) {
                    service.issue = "Не удалось получить историю";
                }
            }
        }
        onExited: (code, status) => {
            if (service.wanted) {
                if (service.ready) service.retryPaused = service.paused;
                retry.restart();
            }
            service.rows = [];
            service.ready = false;
            service.paused = false;
            if (code === 0)
                service.issue = "";
            else if (!service.issue)
                service.issue = "Нет доступа к буферу обмена Wayland";
        }
    }
}
