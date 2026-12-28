pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// One shared control for the installed NGate prerequisites. Never enable units at boot.
Scope {
    id: root
    property var units: []
    readonly property bool available: units.length > 0
    readonly property bool active: available && units.every(u => u.ActiveState === "active")
    readonly property bool partial: !active && units.some(u => u.ActiveState === "active")
    readonly property string names: units.map(u => u.Id === "sakura.service" ? "Sakura" : "NGate TUN").join(" и ")
    property string error: ""
    property string operation: ""
    readonly property bool busy: operation !== ""
    property int retries: 0

    function refresh(): void {
        if (busy) return;
        error = "";
        retries = 0;
        readState();
    }
    function readState(): void {
        operation = "show";
        task.command = ["systemctl", "--system", "show", "--property=Id,LoadState,ActiveState", "sakura.service", "ngatetun.service"];
        task.running = true;
    }
    function toggle(): void {
        if (busy || !available) return;
        error = "";
        retries = 0;
        const stopping = active || partial;
        operation = stopping ? "stop" : "start";
        task.command = ["systemctl", "--system", operation].concat(units.map(u => u.Id));
        task.running = true;
    }
    function finish(code: int, output: string): void {
        if (operation !== "show") {
            if (code !== 0) error = "Проверьте подтверждение прав на управление службами.";
            Qt.callLater(readState);
            return;
        }
        const found = [];
        for (const block of output.trim().split(/\n\n+/)) {
            const fields = {};
            for (const line of block.split("\n")) {
                const i = line.indexOf("=");
                if (i > 0) fields[line.slice(0,i)] = line.slice(i+1);
            }
            if (fields.LoadState === "loaded" && ["sakura.service","ngatetun.service"].includes(fields.Id))
                found.push(fields);
        }
        units = found;
        if (found.some(u => ["activating","deactivating","reloading"].includes(u.ActiveState))) {
            if (++retries <= 6) {
                settle.restart();
                return;
            }
            error = "Службы ещё меняют состояние. Откройте меню повторно.";
        }
        if (partial) error = "Работает только часть служб. Нажмите «Службы», чтобы остановить их.";
        else if (found.some(u => u.ActiveState === "failed")) error = "Не удалось запустить " + names;
        operation = "";
    }
    Timer { id: settle; interval: 500; onTriggered: root.readState() }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        stderr: StdioCollector {}
        onExited: code => root.finish(code, reply.text)
    }
}
