pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    required property var link
    readonly property var options: link.preferences.ai ?? ({})
    readonly property string endpoint: options.base_url ?? ""
    readonly property bool active: !!options.enabled
    readonly property string identity: JSON.stringify([endpoint, active, options.use_key])
    readonly property string problem: !active ? "AI-интеграция выключена"
        : !options.model ? "Выберите модель" : ""
    readonly property bool busy: worker.running
    property var models: []
    property var thinking: ({})
    property string status: ""
    property string action: ""
    property string pending: ""
    property string source: ""
    onIdentityChanged: {
        status = "";
        models = [];
        thinking = ({});
        if (busy) worker.running = false;
        pending = "";
    }
    function run(op: string, key = ""): void {
        if (busy || !link.ready || !endpoint) return;
        source = identity;
        action = op;
        status = "Подключение…";
        pending = JSON.stringify({op, ai:options, key});
        worker.running = true;
    }
    function result(reply: var): void {
        if (source !== identity) return;
        if (reply.error) {
            status = reply.error;
            return;
        }
        if (reply.stored !== undefined) {
            status = reply.stored ? "Ключ сохранён" : "Ключ удалён";
            link.setOption("ai", {use_key:reply.stored});
            return;
        }
        models = reply.models;
        thinking = reply.thinking;
        status = !models.length ? "Сервер доступен, список моделей пуст"
            : action === "check" && options.model && !models.includes(options.model)
                ? "Сервер доступен. Указанной модели нет в списке" : "Подключено";
    }
    Process {
        id: worker
        command: ["python3", "-I", decodeURIComponent(Qt.resolvedUrl("ai_provider.py").toString().slice(7))]
        stdinEnabled: true
        onStarted: {
            write(service.pending + "\n");
            service.pending = "";
        }
        stderr: StdioCollector {}
        stdout: StdioCollector { id: output }
        onExited: code => {
            service.pending = "";
            if (service.source !== service.identity) return;
            try { service.result(JSON.parse(output.text)); }
            catch (_) { service.status = "Не удалось запустить провайдер AI"; }
        }
    }
}
