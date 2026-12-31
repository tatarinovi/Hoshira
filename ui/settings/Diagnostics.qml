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
    readonly property bool busy: task.running
    readonly property var labels: ({
        active: Tr.t("diagnostics.active"), inactive: Tr.t("diagnostics.inactive"), failed: Tr.t("diagnostics.failed"), activating: Tr.t("diagnostics.activating"),
        deactivating: Tr.t("diagnostics.deactivating"), missing: Tr.t("diagnostics.notInstalled"), unknown: Tr.t("common.noData")
    })
    spacing: 16
    Component.onCompleted: refresh()
    function refresh(): void {
        if (busy) return;
        services = [];
        issue = "";
        if (!executable) {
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
                issue = Tr.t("diagnostics.failedSystemdCheckAccess");
                return;
            }
            if (!data.services.length || data.services.some(r => !r || !r.title || !r.unit || !labels[r.state])) throw Error();
            services = data.services.filter(r => r.state === "failed").concat(data.services.filter(r => r.state !== "failed"));
        } catch (_) {
            issue = Tr.t("diagnostics.failedGetCheckHoshiraAccessibility");
        }
    }
    function hint(row: var): string {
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
        if (row.state === "missing") return Tr.t("diagnostics.devRunInstallServices");
        if (row.state === "unknown") return Tr.t("diagnostics.multiple");
        if (row.enabled === "masked" || row.enabled === "masked-runtime") return Tr.t("diagnostics.launchServicesSystemd");
        if (row.enabled === "enabled") return Tr.t("diagnostics.autostartOn");
        if (row.enabled === "disabled") return Tr.t("diagnostics.autostartOff");
        return "";
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => page.finish(code, reply.text)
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
                text: page.busy ? Tr.t("common.check") : page.issue || (page.failures
                    ? Tr.t("diagnostics.failedServices") + page.failures : Tr.t("diagnostics.noFailures"))
                color: page.issue || page.failures ? Tokens.warning : Tokens.text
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
        Repeater {
            model: page.services
            ColumnLayout {
                id: row
                required property var modelData
                Layout.fillWidth: true
                spacing: 4
                Rectangle {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 4
                    color: Qt.alpha(Tokens.text, 0.10)
                    implicitHeight: 1
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    PageText {
                        Layout.fillWidth: true
                        text: row.modelData.title
                        font.pixelSize: Tokens.body
                        font.weight: Font.Medium
                        color: Tokens.text
                        wrapMode: Text.Wrap
                    }
                    PageText {
                        text: page.labels[row.modelData.state]
                        color: row.modelData.state === "failed" ? Tokens.warning : row.modelData.state === "active" ? Tokens.accent : Tokens.muted
                    }
                }
                PageText {
                    Layout.fillWidth: true
                    text: [row.modelData.unit, page.hint(row.modelData)].filter(Boolean).join(" · ")
                    wrapMode: Text.Wrap
                }
                PageText {
                    Layout.fillWidth: true
                    visible: row.modelData.state === "failed"
                    text: "systemctl --user status " + row.modelData.unit
                    font.family: Tokens.monoFont
                    font.pixelSize: Tokens.caption
                    color: Tokens.text
                    wrapMode: Text.WrapAnywhere
                }
            }
        }
    }
}
