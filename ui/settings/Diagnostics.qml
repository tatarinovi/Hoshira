pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    required property string executable
    property var services: []
    property string issue: ""
    readonly property int failures: services.filter(row => row.state === "failed").length
    property string confirming: ""
    property string actionIssue: ""
    readonly property bool busy: task.running || operation.running
    readonly property bool partial: services.some(row => row.state === "unknown")
    readonly property var groups: [
        ["shell",Tr.t("diagnostics.shell"),"settings",Tr.t("diagnostics.measure")],
        ["modules",Tr.t("diagnostics.modules"),"modules",Tr.t("diagnostics.included")],
        ["external",Tr.t("diagnostics.external"),"rules",Tr.t("diagnostics.tunnel")]
    ]
    function category(row: var): string {
        return row.category ?? (row.unit === "yandex-music.service" ? "external" : "shell");
    }
    function canRestart(row: var): bool {
        return !!row.restartable && row.scope === "user" && ["active","failed"].includes(row.state)
            && ["hoshira-connect.service","yandex-music.service"].includes(row.unit);
    }
    function restart(row: var): void {
        if (busy || !canRestart(row) || confirming !== row.unit) return;
        confirming = "";
        actionIssue = "";
        operation.command = ["timeout","15","systemctl","--user",
                             row.state === "active" ? "try-restart" : "restart",row.unit];
        operation.running = true;
    }
    function metrics(row: var): string {
        const cpu = Number.isFinite(row.cpu_percent) ? row.cpu_percent.toFixed(1) + "%" : "—";
        const ram = Number.isFinite(row.memory_bytes) ? (row.memory_bytes / 1048576).toFixed(1) + Tr.t("common.mib") : "—";
        return "CPU " + cpu + "   ·   " + ram;
    }
    readonly property var labels: ({
        active: Tr.t("diagnostics.active"), inactive: Tr.t("diagnostics.inactive"), failed: Tr.t("diagnostics.failed"), activating: Tr.t("diagnostics.activating"),
        reloading: Tr.t("diagnostics.reloading"), deactivating: Tr.t("diagnostics.deactivating"), missing: Tr.t("diagnostics.notInstalled"), unknown: Tr.t("common.noData")
    })
    spacing: 16
    Component.onCompleted: refresh()
    function refresh(keepError = false): void {
        if (busy) return;
        confirming = "";
        if (!keepError) actionIssue = "";
        issue = "";
        if (!executable) {
            services = [];
            issue = Tr.t("diagnostics.noPathsHoshiraCheckCore");
            return;
        }
        task.command = ["env", executable, "diagnostics"];
        task.running = true;
    }
    function finish(code: int, output: string): void {
        try {
            const data = JSON.parse(output);
            if (code || data.ok !== true || !Array.isArray(data.services)) throw Error();
            if (!data.available) {
                services = [];
                issue = Tr.t("diagnostics.failedSystemdCheckAccess");
                return;
            }
            if (!data.services.length || data.services.some(r => !r || !r.title || !r.unit || !labels[r.state])) throw Error();
            services = data.services.filter(r => r.state === "failed").concat(data.services.filter(r => r.state !== "failed"));
        } catch (_) {
            services = [];
            issue = Tr.t("diagnostics.failedGetCheckHoshiraAccessibility");
        }
    }
    function hint(row: var): string {
        if (row.scope === "process") return row.unit === "hoshira-motion"
            ? Tr.t("diagnostics.pointer") : Tr.t("diagnostics.renderer");
        if (row.state === "failed") {
            switch (row.result) {
            case "timeout": return Tr.t("diagnostics.timeTimeoutCheckAccessibility");
            case "start-limit-hit": return Tr.t("diagnostics.tooLaunchFirst");
            case "oom-kill": return Tr.t("diagnostics.serviceFailed");
            case "exit-code": return Tr.t("diagnostics.serviceCheckSettings");
            case "signal": case "core-dump": return Tr.t("diagnostics.processCheckPrograms");
            default: return Tr.t("diagnostics.checkStateServices");
            }
        }
        if (row.state === "missing" && row.unit === "yandex-music.service") return Tr.t("diagnostics.optionalService");
        if (row.state === "missing" && category(row) !== "shell") return Tr.t("diagnostics.optional");
        if (row.state === "missing") return Tr.t("diagnostics.devRunInstallServices");
        if (row.state === "unknown") return Tr.t("diagnostics.multiple");
        if (row.enabled === "masked" || row.enabled === "masked-runtime") return Tr.t("diagnostics.launchServicesSystemd");
        if (row.unit === "hoshira-connect.service" && row.enabled === "static") return Tr.t("diagnostics.manual");
        if (row.enabled === "enabled") return Tr.t("diagnostics.autostartOn");
        if (row.enabled === "disabled") return Tr.t("diagnostics.autostartOff");
        return "";
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => page.finish(code, reply.text)
    }
    Process {
        id: operation
        onExited: code => {
            if (code !== 0) page.actionIssue = Tr.t("diagnostics.restartError");
            Qt.callLater(() => page.refresh(true));
        }
    }
    SettingsGroup {
        heading: Tr.t("common.state")
        icon: "performance"
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: operation.running ? Tr.t("diagnostics.restarting") : page.busy ? Tr.t("common.check")
                    : page.issue || page.actionIssue || (page.failures
                    ? Tr.t("diagnostics.failedServices") + page.failures : page.partial ? Tr.t("diagnostics.partial") : Tr.t("diagnostics.noFailures"))
                color: page.issue || page.actionIssue || page.failures || page.partial ? Tokens.warning : Tokens.text
            }
            ActionButton {
                objectName: "refreshDiagnostics"
                text: Tr.t("common.refresh")
                Accessible.description: Tr.t("diagnostics.checkStatusWithout")
                enabled: !page.busy
                onClicked: page.refresh()
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: !page.link.ready || page.link.needsUpdate
            text: !page.link.ready ? Tr.t("diagnostics.interfaceConnected") : Tr.t("diagnostics.core")
            color: Tokens.warning
            wrapMode: Text.Wrap
        }
    }
    Repeater {
        model: page.groups
        SettingsGroup {
            id: section
            required property var modelData
            objectName: "diagnostics-" + modelData[0]
            readonly property var entries: page.services.filter(entry => page.category(entry) === modelData[0])
            visible: entries.length > 0
            heading: modelData[1]
            icon: modelData[2]
            description: modelData[3]
            Repeater {
                model: section.entries
                ColumnLayout {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool asking: page.confirming === modelData.unit
                    Layout.fillWidth: true
                    spacing: 4
                    Rectangle {
                        visible: row.index > 0
                        Layout.fillWidth: true
                        Layout.bottomMargin: 6
                        color: Tokens.divider
                        implicitHeight: 1
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PageText {
                            Layout.fillWidth: true
                            text: row.modelData.title
                            color: Tokens.text
                            font.weight: Font.Medium
                            wrapMode: Text.Wrap
                        }
                        PageText {
                            text: page.labels[row.modelData.state]
                            color: row.modelData.state === "failed" ? Tokens.warning
                                : row.modelData.state === "active" ? Tokens.accent : Tokens.muted
                        }
                        PageText {
                            visible: row.modelData.state === "active" && row.modelData.scope !== undefined
                            text: page.metrics(row.modelData)
                            font.family: Tokens.monoFont
                            font.pixelSize: Tokens.caption
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PageText {
                            Layout.fillWidth: true
                            text: [row.modelData.unit,page.hint(row.modelData)].filter(Boolean).join(" · ")
                            wrapMode: Text.Wrap
                        }
                        ActionButton {
                            objectName: "restart-" + row.modelData.unit
                            visible: page.canRestart(row.modelData) && !row.asking
                            enabled: !page.busy
                            text: row.modelData.state === "failed" ? Tr.t("diagnostics.retry") : Tr.t("diagnostics.restart")
                            Accessible.name: text + " " + row.modelData.title
                            onClicked: page.confirming = row.modelData.unit
                        }
                    }
                    PageText {
                        Layout.fillWidth: true
                        visible: row.modelData.state === "failed" && row.modelData.scope !== "process"
                        text: (row.modelData.scope === "system" ? "systemctl --system status " : "systemctl --user status ") + row.modelData.unit
                        font.family: Tokens.monoFont
                        font.pixelSize: Tokens.caption
                        color: Tokens.text
                        wrapMode: Text.WrapAnywhere
                    }
                    PageText {
                        Layout.fillWidth: true
                        visible: row.asking
                        color: Tokens.warning
                        text: row.modelData.unit === "hoshira-connect.service"
                            ? Tr.t("diagnostics.confirmPhone") : Tr.t("diagnostics.confirmMusic")
                        wrapMode: Text.Wrap
                    }
                    RowLayout {
                        visible: row.asking
                        Layout.alignment: Qt.AlignRight
                        ActionButton {
                            objectName: "cancel-" + row.modelData.unit
                            text: Tr.t("common.cancel")
                            onClicked: page.confirming = ""
                        }
                        ActionButton {
                            objectName: "confirm-" + row.modelData.unit
                            text: row.modelData.state === "failed" ? Tr.t("diagnostics.retry") : Tr.t("diagnostics.restart")
                            selected: true
                            enabled: !page.busy
                            onClicked: page.restart(row.modelData)
                        }
                    }
                }
            }
        }
    }
}
