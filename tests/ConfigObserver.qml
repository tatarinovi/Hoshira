import QtQuick
import Quickshell
import Quickshell.Io

// Exercise the socket contract independently. A second full CoreLink would
// register the same process-wide Quickshell IPC handlers as the primary UI.
Socket {
    id: observer
    property var preferences: ({})
    property var fonts: ({})
    property bool ready: false
    path: Quickshell.env("XDG_RUNTIME_DIR") + "/hoshira.sock"
    Component.onCompleted: connected = true
    onConnectionStateChanged: {
        ready = false;
        if (connected) {
            write(JSON.stringify({v: 1, op: "watch"}) + "\n");
            flush();
        }
    }
    parser: SplitParser {
        splitMarker: "\n"
        onRead: data => {
            const message = JSON.parse(data);
            if (message.event !== "snapshot" && message.event !== "changed") return;
            observer.preferences = message.config.preferences;
            observer.fonts = message.config.fonts;
            observer.ready = true;
        }
    }
}
