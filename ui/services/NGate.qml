pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray

// Follow the official client's tray even when its icon is hidden in Hoshira.
Scope {
    id: root
    readonly property var app: DesktopEntries.applications.values.find(a =>
        a.id.toLowerCase().replace(/\.desktop$/, "") === "ngateclient") ?? null
    readonly property var trayModel: SystemTray.items
    readonly property var tray: trayModel.values.find(t =>
        t.id.toLowerCase() === "ngateclient") ?? null
    readonly property bool running: !!tray
    readonly property bool available: running || !!app
    readonly property bool active: !!disconnectItem?.enabled
    readonly property bool known: !running || active || !!connectItem?.enabled
    readonly property bool busy: wait.running || startup.running
    property string error: ""
    readonly property string detail: !available ? "Клиент не установлен"
        : busy ? "Ожидание NGate…" : active ? "Подключён"
        : !known ? "Проверьте подключение в NGate" : "Отключён"
    TrayMenuSource {
        id: source
        menu: root.tray?.menu ?? null
    }
    function action(names: list<string>): var {
        return source.entries.find(e => !e.isSeparator && !e.hasChildren &&
            names.includes(e.text.replace(/[_&]/g, "").trim().toLowerCase())) ?? null;
    }
    readonly property var disconnectItem: action(["disconnect", "отключить", "отключиться", "разъединить"])
    readonly property var connectItem: action(["connect", "подключить", "подключиться", "соединить"])
    readonly property var restoreItem: action(["restore", "восстановить", "показать"])
    readonly property var minimizeItem: action(["minimize", "свернуть", "скрыть"])
    // Only minimize after an explicit Hoshira request. Never hide sign-in or an error.
    // One request on cold launch. Never retry a cancelled login.
    Timer { id: startup; interval: 5000 }
    readonly property bool readyToConnect: startup.running && !!connectItem?.enabled && !active
    onReadyToConnectChanged: if (readyToConnect) Qt.callLater(() => {
        if (!root.readyToConnect) return;
        startup.stop();
        wait.stop();
        root.request(true);
    })
    Timer { id: connecting; interval: 120000 }
    readonly property bool canMinimize: active && !!disconnectItem?.enabled && !!minimizeItem?.enabled
    onCanMinimizeChanged: {
        if (canMinimize && connecting.running) {
            connecting.stop();
            Qt.callLater(() => { if (root.canMinimize) source.trigger(root.minimizeItem); });
        }
    }
    Timer {
        id: wait
        interval: 5000
        onTriggered: root.error = "Проверьте запрос в окне NGate."
    }
    onActiveChanged: { startup.stop(); wait.stop(); error = ""; }
    onRunningChanged: { wait.stop(); error = ""; }

    function openClient(): bool {
        connecting.stop();
        return showClient();
    }
    function showClient(): bool {
        if (!available || wait.running) return false;
        error = "";
        if (!tray) {
            wait.restart();
            app.execute();
        } else if (restoreItem?.enabled) {
            source.trigger(restoreItem);
        } else {
            tray.activate();
        }
        return true;
    }
    function request(enable: bool): bool {
        if (busy || !available) return false;
        if (known && active === enable) return true;
        const item = enable ? connectItem : disconnectItem;
        if (!item) {
            if (enable) {
                connecting.restart();
                if (!running) startup.restart();
                return showClient();
            }
            error = "Отключите VPN в окне NGate.";
            return false;
        }
        if (!item.enabled) {
            error = "Действие пока недоступно в NGate.";
            return false;
        }
        error = "";
        if (enable) connecting.restart();
        else connecting.stop();
        wait.restart();
        source.trigger(item);
        return true;
    }
    function toggle(): void { request(!active); }
    function report(ok: bool): string {
        return JSON.stringify({v: 1, ok: ok, available: available, installed: !!app, running: running,
            active: active, known: known, busy: busy, canConnect: !!connectItem?.enabled,
            canDisconnect: !!disconnectItem?.enabled});
    }
    IpcHandler {
        target: "ngate"
        function status(): string { return root.report(true); }
        function open(): string { return root.report(root.openClient()); }
        function connectVpn(): string { return root.report(root.request(true)); }
        function disconnectVpn(): string { return root.report(root.request(false)); }
    }
}
