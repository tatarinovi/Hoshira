import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    required property string executable
    signal lockRequested()
    property string errorText: ""
    property var profiles: []
    property string current: ""
    property bool busy: task.running
    property string operation: ""
    property string output: ""
    function start(kind: string, args: var): void {
        if (task.running)
            return;
        output = "";
        errorText = "";
        operation = kind;
        task.command = args;
        task.running = true;
    }
    function loadProfiles(): void {
        start("profiles", ["env", "LC_ALL=C", "powerprofilesctl", "list"]);
    }
    function profile(name: string): void {
        if (profiles.includes(name))
            start("profile", ["powerprofilesctl", "set", name]);
    }
    function session(kind: string): void {
        if (kind === "lock")
            lockRequested();
        else if (kind === "logout") {
            const desktops = [Quickshell.env("XDG_CURRENT_DESKTOP"), Quickshell.env("XDG_SESSION_DESKTOP")]
                .join(":").toLowerCase().split(":");
            if (Quickshell.env("UMBRIEL_SOCKET") || desktops.includes("umbriel"))
                start(kind, ["umbriel", "msg", "session-quit", "skip-confirmation"]);
            else if (Quickshell.env("NIRI_SOCKET"))
                start(kind, ["niri", "msg", "action", "quit", "--skip-confirmation"]);
            else {
                operation = kind;
                errorText = "Не удалось определить текущий сеанс для выхода.";
            }
        } else if (["suspend", "reboot", "poweroff"].includes(kind))
            start(kind, ["systemctl", kind]);
    }
    function finish(): void {
        if (operation === "profiles") {
            const options = [];
            current = "";
            for (const line of output.split("\n")) {
                const m = line.match(/^\s*(\*?)\s*(balanced|performance|power-saver):/);
                if (m) {
                    options.push(m[2]);
                    if (m[1])
                        current = m[2];
                }
            }
            profiles = options;
        } else if (operation === "profile")
            Qt.callLater(loadProfiles);
    }
    Process {
        id: task
        stdout: StdioCollector {
            onStreamFinished: root.output = text
        }
        onExited: code => {
            if (code !== 0)
                root.errorText = root.operation === "profiles" ? "Профили питания недоступны" : "Команда не выполнена. Проверьте доступ к устройству или службе.";
            else
                Qt.callLater(root.finish);
        }
    }
}
