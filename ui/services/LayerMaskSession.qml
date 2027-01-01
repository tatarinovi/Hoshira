pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Requests belong to one wallpaper revision and never follow a gallery switch.
Scope {
    id: session
    required property var layers
    signal dismissed()
    property string original: ""
    property string automatic: ""
    property string sourcePath: ""
    property string originalToken: ""
    property string awaiting: ""
    property int imageWidth: 0
    property int imageHeight: 0
    property bool failed: false
    property string request: ""
    property bool pending: false
    readonly property bool busy: pending || !!awaiting
    readonly property bool ready: imageWidth > 0 && !busy && layers.link.ready && layers.identity === original

    function launch(payload: string): void {
        if (busy) return;
        failed = false;
        request = payload;
        pending = true;
        const python = Quickshell.env("HOME") + "/.local/lib/hoshira/layers/bin/python";
        const worker = decodeURIComponent(Qt.resolvedUrl("mask_worker.py").toString().slice(7));
        job.command = ["/bin/sh", "-c", 'py="$1"; shift; [ -x "$py" ] || py=python3; exec "$py" -IB "$@"',
                       "mask", python, worker, sourcePath, layers.root, originalToken, request ? "save" : "info"];
        job.running = true;
    }
    Component.onCompleted: {
        original = layers.identity;
        originalToken = layers.token;
        sourcePath = layers.path || decodeURIComponent(Qt.resolvedUrl("../assets/dusk.png").toString().slice(7));
        launch("");
    }
    function abort(): void {
        // Once sent, the Core owns the preference write. Wait for its reply.
        if (awaiting) return;
        original = "";
        if (job.running) job.running = false;
        dismissed();
    }
    function reconcile(): void {
        if (!original) return;
        if (awaiting && layers.token === awaiting) {
            awaiting = "";
            dismissed();
        } else if (layers.identity !== original) {
            awaiting = "";
            abort();
        }
    }
    Connections {
        target: session.layers
        function onIdentityChanged(): void { Qt.callLater(session.reconcile); }
    }
    Timer {
        interval: 5000
        running: !!session.awaiting
        onTriggered: {
            session.awaiting = "";
            session.failed = true;
        }
    }
    Process {
        id: job
        stdinEnabled: true
        onStarted: if (session.request) write(session.request + "\n")
        stdout: StdioCollector { id: output }
        onExited: code => {
            session.pending = false;
            if (session.layers.identity !== session.original) return;
            if (code !== 0) { session.failed = true; return; }
            try {
                const result = JSON.parse(output.text);
                if (!session.request) {
                    session.automatic = result.parent;
                    session.imageWidth = result.width;
                    session.imageHeight = result.height;
                } else if (result.token === session.originalToken) {
                    session.dismissed();
                } else if (session.layers.link.ready && /^[0-9a-f]{64}$/.test(result.token)) {
                    session.awaiting = result.token;
                    session.layers.save(result.token);
                } else session.failed = true;
            } catch (_) { session.failed = true; }
        }
    }
}
