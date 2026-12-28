pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Only the current position within the selected output, in buffer pixels.
Scope {
    id: pointer
    required property string outputName
    required property bool active
    property string helper: Quickshell.env("HOME") + "/.local/lib/sorae/sorae-motion"
    readonly property bool tracking: client.running && client.present
    readonly property point position: client.position
    onOutputNameChanged: {
        client.present = false;
        if (client.running) client.running = false;
        Qt.callLater(sync);
    }
    onActiveChanged: Qt.callLater(sync)
    function sync(): void {
        const wanted = active && !!outputName && !!Quickshell.env("WAYLAND_DISPLAY");
        if (!wanted) client.present = false;
        client.running = wanted;
    }
    Component.onCompleted: sync()
    Process {
        id: client
        property bool present: false
        property point position
        command: ["sh", "-c", 'test -x "$1" && exec "$1" --position "$2"',
                  "naomi", pointer.helper, pointer.outputName]
        onExited: present = false
        stdout: SplitParser {
            onRead: line => {
                if (!pointer.active || line === "leave") { client.present = false; return; }
                const pair = line.split(" ");
                if (pair.length !== 2) return;
                const x = Number(pair[0]), y = Number(pair[1]);
                if (!Number.isFinite(x) || !Number.isFinite(y)) return;
                client.position = Qt.point(x, y);
                client.present = true;
            }
        }
    }
}
