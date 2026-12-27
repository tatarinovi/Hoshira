pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    required property string executable
    property bool available: false
    property bool running: false
    property bool active: false
    property string url: ""
    property string login: ""
    property string error: ""
    property string operation: ""
    readonly property bool busy: !!operation
    function refresh(): void {
        if (!busy && executable) request("status");
    }
    function toggle(): void {
        if (!busy && available && (running || login)) request(running ? "disconnect" : "connect");
    }
    function request(action: string): void {
        operation = action;
        if (action !== "status") error = "";
        task.command = [executable, "ngate", action];
        task.running = true;
    }
    function accept(data: var): void {
        available = data.available;
        active = data.active;
        running = data.running;
        url = data.url;
        login = data.login;
    }
    Process {
        id: task
        stdout: StdioCollector { id: result }
        stderr: StdioCollector {}
        onExited: code => {
            const action = root.operation;
            root.operation = "";
            let data;
            try { data = JSON.parse(result.text); } catch (_) { data = null; }
            if (code !== 0 || !data?.ok) {
                root.error = data?.error?.message || "Не удалось проверить NGate";
                return;
            }
            const stopped = (root.running || action === "connect") && !data.running;
            root.accept(data);
            if (stopped && action !== "disconnect")
                root.error = "Сеанс NGate завершён. Проверьте вход и подтверждение на телефоне.";
        }
    }
}
