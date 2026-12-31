pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: account
    readonly property string username: name || Quickshell.env("USER") || ""
    property string name: ""
    property string hostname: ""
    property url avatar: ""
    property string issue: ""
    readonly property bool busy: writer.running || reader.running || check.running
    function refresh(): void {
        if (!busy) reader.running = true;
    }
    function setAvatar(path: string): void {
        if (busy || !path.startsWith("/")) return;
        issue = "";
        writer.command = ["sh","-c",'exec busctl --system --allow-interactive-authorization=yes call org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" org.freedesktop.Accounts.User SetIconFile s "$1"', "avatar", path];
        writer.running = true;
    }
    function manage(): void {
        issue = "";
        manager.running = true;
    }
    Process {
        id: manager
        command: ["sh", "-c", "exec kcmshell6 kcm_users"]
        onExited: code => {
            if (code !== 0) account.issue = Tr.t("userAccount.failedOpenSystemKde");
            account.refresh();
        }
    }
    Process {
        id: writer
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0) account.issue = Tr.t("userAccount.failedEditCheckAccessAccountsservice");
            else reader.running = true;
        }
    }
    Process {
        id: check
        property string path: ""
        command: ["sh", "-c", 'test -f "$1" && test -r "$1"', "avatar", path]
        onExited: code => {
            account.avatar = "";
            if (code === 0)
                account.avatar = "file://" + path.split("/").map(encodeURIComponent).join("/");
        }
    }
    Process {
        id: reader
        running: true
        command: ["sh","-c", `id -un
            hostname
            busctl --system --json=short get-property org.freedesktop.Accounts "/org/freedesktop/Accounts/User$(id -u)" org.freedesktop.Accounts.User IconFile
            for file in "$HOME/.face.icon" "$HOME/.face"; do
                if test -r "$file"; then printf '%s\\n' "$file"; break; fi
            done`]
        stderr: StdioCollector {}
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                account.name = lines[0] || "";
                account.hostname = lines[1] || "";
                let path = "";
                for (const line of lines.slice(2)) {
                    if (line.startsWith("/")) { path = line; break; }
                    if (!line.startsWith("{")) continue;
                    try { path = JSON.parse(line).data || ""; } catch (e) { continue; }
                    if (path.startsWith("/")) break;
                }
                if (!path.startsWith("/")) account.avatar = "";
                else {
                    check.path = path;
                    check.running = true;
                }
            }
        }
    }
}
