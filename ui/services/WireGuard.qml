pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    required property CoreLink link
    property var profiles: []
    property string error: ""
    property bool available: false
    property string operation: ""
    readonly property bool busy: !!operation
    readonly property string preferred: (link.preferences.wireguard_uuid || "").toLowerCase()
    readonly property var selected: {
        if (preferred) return profiles.find(p => p.uuid === preferred) ?? null;
        if (profiles.length === 1) return profiles[0];
        const connected = profiles.filter(p => p.active);
        return connected.length === 1 ? connected[0] : null;
    }
    readonly property string selectedName: selected?.name ?? ""
    readonly property bool active: !!selected?.active
    readonly property bool canToggle: available && !busy && !!selected && !selected.changing
    readonly property bool canChoose: link.ready && !link.needsUpdate && available && !busy

    function choose(uuid: string): void {
        if (!canChoose || !profiles.some(p => p.uuid === uuid)) return;
        error = "";
        link.setOption("wireguard_uuid", uuid);
    }
    function refresh(): void {
        if (busy) return;
        error = "";
        readProfiles();
    }
    function readProfiles(): void {
        run("list", ["nmcli", "-c", "no", "-t", "-e", "yes", "-f", "UUID,TYPE,STATE,NAME",
                     "connection", "show", "--order", "name"]);
    }
    function toggle(): void {
        if (!canToggle) return;
        error = "";
        const action = active ? "down" : "up";
        run(action, ["nmcli", "-w", "25", "connection", action, "uuid", selected.uuid]);
    }
    function importProfile(path: string): void {
        if (!canChoose) return;
        if (!path.startsWith("/") || !/^[a-zA-Z0-9_=+.-]{1,15}\.conf$/.test(path.split("/").pop())) {
            error = "Дайте файлу короткое имя латиницей, например wg0.conf (до 15 символов перед .conf).";
            return;
        }
        error = "";
        const helper = decodeURIComponent(Qt.resolvedUrl("wireguard_import.py").toString().slice(7));
        run("import", ["python3", "-IB", helper, path]);
    }
    function run(action: string, args: var): void {
        operation = action;
        task.command = ["env", "LC_ALL=C", "timeout", action === "list" ? "5" : "40"].concat(args);
        task.running = true;
    }
    function finish(code: int, output: string): void {
        if (operation === "list") {
            available = code === 0;
            const next = [];
            // Keep the escaped NAME last so colons in a profile name are harmless.
            for (const row of output.split("\n")) {
                const match = /^([a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}):wireguard:([^:]*):(.*)$/i.exec(row);
                if (!match || !available) continue;
                next.push({uuid: match[1].toLowerCase(), name: match[3].replace(/\\([:\\])/g, "$1"),
                           active: match[2] === "activated",
                           changing: match[2] === "activating" || match[2] === "deactivating"});
            }
            profiles = next;
            if (!available) error = "NetworkManager недоступен. Проверьте службу и наличие nmcli.";
            operation = "";
            return;
        }
        if (operation === "import") {
            const uuid = output.trim();
            if (code === 0 && /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(uuid)) {
                if (link.ready) link.setOption("wireguard_uuid", uuid);
            } else if (code === 10 || code === 127) {
                error = "Для импорта нужны Python 3, PyGObject и libnm 1.40 или новее.";
            } else if (code === 11) {
                error = "Проверьте доступ к .conf, закрытый ключ и наличие раздела Peer.";
            } else if (code === 12) {
                error = "Это имя профиля или интерфейса уже занято. Переименуйте файл.";
            } else {
                error = "Не удалось сохранить профиль. Проверьте права в NetworkManager.";
            }
        } else if (code !== 0) {
            error = operation === "up" ? "Не удалось подключить WireGuard. Проверьте профиль и права."
                                       : "Не удалось отключить WireGuard. Проверьте права.";
        }
        Qt.callLater(readProfiles);
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        stderr: StdioCollector {}
        onExited: code => service.finish(code, reply.text)
    }
}
