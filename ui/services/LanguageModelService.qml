pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// Lifetime follows the UI process, even when the settings window is closed.
Scope {
    id: service
    required property string executable
    property var models: []
    property string issue: ""
    property string runtimeError: ""
    property double runtimeBytes: 0
    property string operation: ""
    property string target: ""
    readonly property bool busy: operation !== ""
    function refresh(): void {
        if (!busy) run("list", "");
    }
    function change(id: string, remove: bool): void {
        const row = models.find(m => m.id === id);
        if (busy || !row || remove !== row.installed || (remove && !row.managed)) return;
        if (!remove && row.kind === "translation" && runtimeError) return;
        run(remove ? "remove" : "install", id);
    }
    function run(action: string, id: string): void {
        if (!executable) {
            issue = Tr.t("languageModelService.noConnectionCoreHoshira");
            return;
        }
        issue = "";
        target = id;
        operation = action;
        task.command = ["env", executable, "models", action].concat(id ? [id] : []);
        task.running = true;
    }
    function finish(code: int, output: string): void {
        try {
            const data = JSON.parse(output);
            if (data.ok === false && typeof data.error?.message === "string" && data.error.message) {
                issue = data.error.message;
                return;
            }
            const kinds = {rus:"ocr", eng:"ocr", en_ru:"translation", ru_en:"translation"};
            if (code || data.ok !== true || !Array.isArray(data.models) || !data.models.length
                    || data.models.some(row => !row || !Object.keys(kinds).includes(row.id) || kinds[row.id] !== row.kind
                        || typeof row.installed !== "boolean" || typeof row.managed !== "boolean"
                        || !row.title || !Number.isFinite(row.bytes) || row.bytes < 0)) throw Error();
            models = data.models;
            runtimeBytes = data.runtime_bytes || 0;
            runtimeError = data.runtime_error || "";
        } catch (_) {
            issue = Tr.t("languageModelService.failedCheckModelsHoshira");
        } finally {
            if (issue && operation === "list") models = [];
            operation = "";
            target = "";
        }
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => service.finish(code, reply.text)
    }
}
