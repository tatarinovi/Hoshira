pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Shared across settings windows. Rust owns the cache and enforces the TTL.
Scope {
    id: service
    required property var link
    readonly property int hours: link.preferences.update_interval_hours ?? 0
    readonly property bool aur: link.preferences.update_aur === true
    readonly property bool enabled: !!link.executable && link.ready && !link.needsUpdate
    readonly property string schedule: enabled && hours ? hours + "/" + aur : ""
    property var sources: ({})
    property string issue: ""
    property string note: ""
    property string operation: ""
    readonly property bool busy: !!operation || terminal.running
    readonly property string subtitle: {
        if (operation === "status") return "Читаем сохранённые данные…";
        if (operation) return "Проверяем обновления…";
        const times = [sources.sorae, sources.pacman, aur ? sources.aur : null].map(s => s?.attempted_at || 0);
        const last = Math.max(...times);
        return last ? "Последняя проверка · " + Qt.formatDateTime(new Date(last * 1000), "dd.MM.yyyy HH:mm")
                    : "Проверок ещё не было";
    }
    property bool queued: false
    onScheduleChanged: {
        wake.stop();
        queued = false;
        wake.interval = 1500;
        if (schedule) wake.restart();
    }
    Timer {
        id: wake
        interval: 1500
        onTriggered: if (service.schedule) {
            if (service.busy) service.queued = true;
            else service.request("due");
        }
    }
    onBusyChanged: if (!busy && schedule && queued) {
        queued = false;
        Qt.callLater(request, "due");
    }
    function plan(): void {
        if (!schedule || wake.running || queued) return;
        const period = hours * 3600000;
        let delay = period;
        if (!issue) {
            for (const key of aur ? ["sorae","pacman","aur"] : ["sorae","pacman"]) {
                const latest = sources[key]?.attempted_at;
                if (latest) delay = Math.min(delay, latest * 1000 + period - Date.now());
            }
        }
        wake.interval = Math.max(60000, delay + 1000);
        wake.restart();
    }
    function inspect(): void { request("status"); }
    function check(): void { request("check"); }
    function request(action: string): void {
        if (busy || !enabled || (action === "due" && !schedule)) return;
        const command = ["env",link.executable,"updates",action];
        if (action !== "check") command.push(String(hours));
        if (aur && action !== "status") command.push("all");
        issue = "";
        if (action === "check") note = "";
        operation = action;
        task.command = command;
        task.running = true;
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => {
            try {
                const data = JSON.parse(reply.text);
                if (code || !data.ok || !["sorae","pacman","aur"].every(key => Array.isArray(data.sources?.[key]?.items))) {
                    service.issue = data.error?.message || "Не удалось прочитать список обновлений.";
                } else service.sources = data.sources;
            } catch (_) {
                service.issue = "Ошибка проверки обновлений. Проверьте версию Sorae.";
            }
            service.operation = "";
            service.plan();
        }
    }
    function available(key: string): bool {
        return !issue && (key !== "aur" || aur) && sources[key]?.state === "available" && !sources[key].stale;
    }
    function canUpgrade(target: string): bool {
        if (!enabled || busy) return false;
        if (target === "sorae") return available("sorae");
        if (target === "system") return available("pacman");
        return target === "all" && available("aur") && (available("pacman") ||
            (sources.pacman?.state === "current" && !sources.pacman.stale));
    }
    function upgrade(target: string): void {
        if (!canUpgrade(target)) return;
        const keys = target === "sorae" ? ["sorae"] : target === "all" ? ["pacman","aur"] : ["pacman"];
        if (keys.some(key => !sources[key]?.checked_at || Date.now() - sources[key].checked_at*1000 >= (hours || 6)*3600000)) {
            issue = "Данные устарели. Повторите проверку перед установкой.";
            return;
        }
        note = "";
        terminal.command = ["env","kitty","--detach","--hold",link.executable,"upgrade",target];
        terminal.running = true;
    }
    Process {
        id: terminal
        onExited: code => {
            service.note = code ? "Не удалось открыть Kitty. Проверьте установку терминала."
                                : "Проверьте результат в терминале. После обновления повторите проверку.";
        }
    }
}
