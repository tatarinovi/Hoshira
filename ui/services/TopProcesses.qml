pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// Owned by the expanded list. Keep at most one short-lived sampler in flight.
Scope {
    id: service
    required property string executable
    required property string metric
    property var rows: []
    property string issue: ""
    property bool loaded: false

    function refresh(): void {
        if (worker.running || !executable || !["cpu","ram"].includes(metric)) return;
        worker.request = metric;
        worker.command = [executable, "performance", "top", metric];
        worker.running = true;
    }
    onMetricChanged: {
        rows = [];
        loaded = false;
        issue = "";
        Qt.callLater(refresh);
    }
    Timer {
        interval: 3000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: service.refresh()
    }
    Process {
        id: worker
        property string request
        stdout: StdioCollector { id: report }
        onExited: {
            if (request !== service.metric) {
                Qt.callLater(service.refresh);
                return;
            }
            service.loaded = true;
            try {
                const result = JSON.parse(report.text);
                if (!result.ok || result.unit !== (request === "cpu" ? "%" : "MiB")) throw new Error();
                service.rows = result.processes.slice(0,5);
                service.issue = "";
            } catch (_) {
                service.rows = [];
                service.issue = Tr.t("topProcesses.failedGetList");
            }
        }
    }
}
