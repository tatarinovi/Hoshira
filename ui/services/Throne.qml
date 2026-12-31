import QtQuick
import Quickshell
import Quickshell.Io

// One instance per shell. Rawline owns the connection, profile and TUN state.
Scope {
    id: root
    property bool available: false
    property bool needsKey: false
    property bool active: false
    property bool tunEnabled: false
    property var choices: []
    property string targetProfile: "last"
    property string profileName: ""
    property string error: ""
    readonly property bool busy: step !== "" || unitAction !== ""
    property bool installed: false
    property bool background: false
    property bool autostart: false
    property string unitAction: ""
    property string unitError: ""
    property int startupChecks: 0

    function inspect(): void {
        if (!unitAction) checkUnit();
    }
    function changeUnit(action: string): void {
        if (busy || !installed || !["start","stop","enable","disable"].includes(action)) return;
        if (action === "stop" && available && active) return;
        unitError = "";
        unitAction = action;
        unit.command = ["systemctl", "--user", action, "rawline.service"];
        unit.running = true;
    }
    function checkUnit(): void {
        unitAction = "show";
        unit.command = ["systemctl", "--user", "show", "--property=LoadState,ActiveState,UnitFileState", "rawline.service"];
        unit.running = true;
    }
    Process {
        id: unit
        stdout: StdioCollector { id: state }
        stderr: StdioCollector {}
        onExited: code => {
            if (root.unitAction !== "show") {
                if (code !== 0) root.unitError = "Не удалось изменить состояние службы Rawline";
                root.startupChecks = root.unitAction === "start" && code === 0 ? 5 : 0;
                Qt.callLater(root.checkUnit);
                return;
            }
            const lines = state.text.split("\n");
            root.installed = code === 0 && lines.includes("LoadState=loaded");
            root.background = root.installed && lines.includes("ActiveState=active");
            root.autostart = root.installed && lines.includes("UnitFileState=enabled");
            root.unitAction = "";
            if (!root.step) root.refresh();
        }
    }
    property string step: ""
    property int retries: 0

    // Resolve the client and the private file without reading key material into QML.
    // Avoid inheriting THRONE_KEY or sending a request to an address from the environment.
    readonly property string invoke: `
        unset THRONE_KEY
        client="$HOME/.local/lib/hoshira/rawlinectl"
        if ! test -x "$client"; then
            client=$(command -v rawlinectl) || exit 70
        fi
        dir="$XDG_CONFIG_HOME"
        case "$dir" in /*) ;; *) dir="$HOME/.config";; esac
        export THRONE_KEY_FILE="$dir/hoshira/throne.key"
        test -f "$THRONE_KEY_FILE" && test -s "$THRONE_KEY_FILE" || exit 71
        test ! -L "$THRONE_KEY_FILE" && test -O "$THRONE_KEY_FILE" || exit 72
        case "$(stat -c %a "$THRONE_KEY_FILE")" in 600|400) ;; *) exit 72;; esac
        exec "$client" --addr 127.0.0.1:9095 --json "$@"
    `

    function refresh(): void {
        if (!busy) begin("status");
    }
    function toggle(): void {
        if (busy || !available) return;
        if (choices.length) { choices = []; return; }
        targetProfile = "last";
        begin(active ? "disconnect" : "prepare");
    }
    function chooseProfile(id: int): void {
        if (busy || active || !available || !choices.some(p => p.id === id)) return;
        choices = [];
        targetProfile = String(id);
        begin("prepare");
    }
    function setTunEnabled(value: bool): void {
        if (!busy && available && value !== tunEnabled) begin(value ? "on" : "off");
    }
    function begin(action: string): void {
        error = "";
        retries = 0;
        request(action);
    }
    function request(action: string): void {
        step = action;
        const args = action === "connect" ? ["connect", targetProfile]
            : action === "profiles" ? ["profiles"]
            : action === "disconnect" ? ["disconnect"]
            : ["on","off","enable"].includes(action) ? ["tun", action === "off" ? "off" : "on"]
            : ["status"];
        run(args);
    }
    function run(args: var): void {
        task.command = ["sh", "-c", invoke, "hoshira-rawline", "--timeout", args[0] === "status" ? "3s" : "15s"].concat(args);
        task.running = true;
    }
    function fail(message: string): void {
        choices = [];
        available = false;
        error = message;
        step = "";
    }
    function finish(code: int, output: string, diagnostic: string): void {
        needsKey = false;
        if (code === 70) return fail("Не установлен rawlinectl");
        if (code === 71) { needsKey = true; return fail("Добавьте ключ API Rawline в настройках сети"); }
        if (code === 72 || code === 2 || diagnostic.includes("key is probably wrong")) {
            needsKey = true;
            return fail(code === 72 ? "Проверьте права на файл ключа Rawline" : "Rawline не подтвердил ключ API");
        }
        if (code !== 0) {
            if (step === "status" && background && startupChecks > 0) {
                startupChecks--;
                settle.restart();
                return;
            }
            if (["status", "prepare"].includes(step)) {
                if (installed && !background) {
                    active = false;
                    tunEnabled = false;
                    profileName = "";
                    return fail("");
                }
                return fail("Rawline не отвечает на 127.0.0.1:9095");
            }
            if (step === "profiles") {
                error = "Не удалось загрузить профили Rawline";
                step = "";
                return;
            }
            error = diagnostic.includes("needs_privileges") ? "Rawline отклонил TUN. Проверьте права ядра в настройках Rawline."
                : diagnostic.includes("tun_conflict") ? "TUN занят другим клиентом"
                : diagnostic.includes("no_profiles") ? "Выберите профиль в Rawline"
                : "Rawline не подтвердил изменение";
            // A failed mode change may have restarted the profile. Read back once.
            Qt.callLater(request, "status");
            return;
        }
        let status;
        try { status = JSON.parse(output); } catch (_) { status = null; }
        if (step === "profiles") {
            choices = Array.isArray(status?.profiles) ? status.profiles
                .filter(p => Number.isInteger(p?.id) && p.id >= 0 && p.id <= 2147483647)
                .map(p => ({id: p.id, name: String(p.name || "Профиль")})) : [];
            if (!choices.length) error = "Нет доступных профилей Rawline";
            step = "";
            return;
        }
        if (!["idle", "connecting", "running", "stopping"].includes(status?.state) || typeof status.tun !== "boolean")
            return fail("Неизвестный ответ API Rawline");
        if (status.state === "connecting" || status.state === "stopping") {
            if (++retries > 5) return fail("Rawline ещё меняет подключение. Обновите состояние");
            settle.restart();
            return;
        }
        startupChecks = 0;
        available = true;
        active = status.state === "running";
        if (active || step === "status") choices = [];
        profileName = active ? status.profile?.name ?? "" : "";
        tunEnabled = status.tun;
        if (step === "prepare" && !active) {
            if (status.last_profile_id === -1 && targetProfile === "last") {
                Qt.callLater(request, "profiles");
                return;
            }
            else {
                Qt.callLater(request, tunEnabled ? "connect" : "enable");
                return;
            }
        } else if (step === "enable" && tunEnabled && !active) {
            Qt.callLater(request, "connect");
            return;
        } else if ((["enable","on"].includes(step) && !tunEnabled) || (step === "off" && tunEnabled)) {
            error = "Rawline не подтвердил смену режима TUN";
        } else if (step === "connect" && active && !tunEnabled) {
            error = "Профиль Rawline работает без TUN";
        } else if ((step === "connect" && !active) || (step === "disconnect" && active)) {
            error = "Rawline не подтвердил изменение подключения";
        }
        step = "";
    }
    Timer {
        id: settle
        interval: 600
        // Preserve the pending step. A delayed TUN response still has to lead to connect last.
        onTriggered: root.run(["status"])
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        stderr: StdioCollector { id: diagnostic }
        onExited: code => root.finish(code, reply.text, diagnostic.text)
    }
}
