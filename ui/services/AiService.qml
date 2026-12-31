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
    readonly property string modelId: options.model ?? ""
    readonly property string problem: !active ? "Подключите ИИ в разделе «ИИ и OpenCode»"
        : !options.model ? "Выберите модель" : ""
    readonly property bool busy: worker.running
    property var models: []
    property var thinking: ({})
    property string status: ""
    property string action: ""
    property string pending: ""
    property string source: ""
    property string checkedModel: ""
    onModelIdChanged: status = ""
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
        checkedModel = modelId;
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
            : !modelId ? "Выберите модель"
            : action !== "check" || checkedModel !== modelId ? "Список моделей обновлён"
            : models.includes(modelId) ? "Сервер доступен. Модель есть в списке"
            : "Сервер доступен. Указанной модели нет в списке";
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
            catch (_) { service.status = "Не удалось запустить модуль ИИ"; }
        }
    }
}
