pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    required property bool enabled
    property var outputs: ({})
    signal sprite(string output, int hotX, int hotY, string png)
    signal path(string output, var points)
    function receive(line: string): void {
        const parts = line.split(" ");
        const id = parts[1];
        if (parts[0] === "output") {
            outputs[id] = parts[2];
            return;
        }
        if (!outputs[id]) return;
        if (parts[0] === "image")
            sprite(outputs[id], Number(parts[2]), Number(parts[3]), "data:image/png;base64," + parts[4]);
        else if (parts[0] === "move")
            path(outputs[id], parts.slice(2).map(Number));
    }
    Process {
        running: service.enabled && !!Quickshell.env("WAYLAND_DISPLAY") && Quickshell.env("HOSHIRA_MOTION") !== "0"
        command: ["sh", "-c", 'bin="$HOME/.local/lib/hoshira/hoshira-motion"; test -x "$bin" && exec "$bin"']
        stdout: SplitParser { onRead: line => service.receive(line) }
    }
}
