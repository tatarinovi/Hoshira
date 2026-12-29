pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// A single event stream per visible output. Changing outputs destroys the
// previous reader, so a late position cannot reach the next figure.
Scope {
    id: pointer
    required property string outputName
    required property bool active
    readonly property string helper: Quickshell.env("HOSHIRA_MOTION_HELPER")
        || Quickshell.env("HOME") + "/.local/lib/hoshira/hoshira-motion"
    readonly property var stream: readers.instances[0] ?? null
    readonly property bool present: active && !!stream?.running && stream.present && stream.modelData === outputName
    readonly property point position: present ? stream.position : Qt.point(-1, -1)

    // A layer can be remapped while its output and visibility are changing.
    // Stop immediately and only start once the new bindings have settled.
    readonly property string target: active && Quickshell.env("WAYLAND_DISPLAY") ? outputName : ""
    function start(): void {
        if (target) readers.model = [target];
    }
    onTargetChanged: {
        readers.model = [];
        if (target) Qt.callLater(start);
    }

    Variants {
        id: readers
        model: []
        Process {
            id: reader
            required property string modelData
            property bool present: false
            property point position
            // Optional helper. Never request cursor images or restart on failure.
            command: ["sh", "-c", 'test -x "$1" && exec "$1" --position "$2"',
                "naomi", pointer.helper, modelData]
            running: true
            onExited: present = false
            stdout: SplitParser {
                onRead: line => {
                    if (line === "leave") {
                        reader.present = false;
                        return;
                    }
                    const pair = line.split(" ");
                    if (pair.length !== 2 || !pair[0] || !pair[1]) return;
                    const x = Number(pair[0]), y = Number(pair[1]);
                    if (!Number.isInteger(x) || !Number.isInteger(y)) return;
                    reader.position = Qt.point(x, y);
                    reader.present = true;
                }
            }
        }
    }
}
