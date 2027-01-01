pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Owned by DesktopTools, so closing the gallery does not kill a user-started job.
Scope {
    id: plan
    required property var link
    property string output: ""
    property bool opened: false
    readonly property string current: link.wallpapers[output] ?? link.wallpapers["*"] ?? ""
    readonly property alias layers: inference
    // The applied profile is encoded in the cache token. A selection alone
    // must not overwrite it or start downloading models.
    property string selection: ""
    readonly property string profile: selection || layers.activeProfile || "balanced"
    property string scanning: ""
    readonly property bool installed: scanning === profile && !!ready.length && ready.every(ok => ok)
    property var sizes: []
    readonly property int missingBytes: sizes.reduce((sum, bytes, i) => sum + (ready[i] ? 0 : bytes), 0)
    readonly property bool changing: !!layers.activeProfile && profile !== layers.activeProfile
    onProfileChanged: Qt.callLater(syncProfile)
    onCurrentChanged: selection = ""
    function syncProfile(): void {
        if (opened && !operation && scanning !== profile) run("status");
    }
    function selectProfile(value: string): void {
        if (operation || layers.busy || value === profile) return;
        selection = value;
        syncProfile();
    }
    readonly property bool downloading: operation === "download"
    readonly property bool checking: operation === "status"
    property var ready: []
    property bool runtime: false
    property string operation: ""
    property string problem: ""
    property real progress: 0
    property int index: 0
    property bool activate: false
    property string request: ""
    property bool cancelled: false
    property bool received: false
    readonly property string target: JSON.stringify([output, layers.identity])
    onTargetChanged: {
        activate = false;
        request = "";
    }
    WallLayers {
        id: inference
        link: plan.link
        path: plan.current
        lookupEnabled: plan.opened
    }
    function open(screenName: string): void {
        output = screenName;
        if (!operation && !layers.busy) selection = "";
        opened = true;
        if (!operation) run("status");
    }
    function download(enable: bool): void {
        if (operation || layers.busy) return;
        request = target;
        activate = enable;
        run("download");
    }
    function cancel(): void {
        cancelled = true;
        activate = false;
        request = "";
        if (worker.running) worker.running = false;
    }
    function run(mode: string): void {
        if (operation) return;
        cancelled = false;
        received = false;
        problem = "";
        operation = mode;
        progress = 0;
        if (scanning !== profile) {
            scanning = profile;
            ready = [];
            sizes = [];
        }
        index = Math.max(0, ready.indexOf(false));
        const py = Quickshell.env("HOME") + "/.local/lib/hoshira/layers/bin/python";
        const script = decodeURIComponent(Qt.resolvedUrl("layer_models.py").toString().slice(7));
        worker.command = ["/bin/sh","-c",'py="$1"; shift; [ -x "$py" ] || py=python3; exec "$py" -IB "$@"',
                          "models", py, script, mode, "--profile", scanning];
        worker.running = true;
    }
    Process {
        id: worker
        stdout: SplitParser {
            onRead: line => {
                if (plan.cancelled) return;
                try {
                    const state = JSON.parse(line);
                    if (state.ready?.length !== (plan.scanning === "high" ? 3 : 2)
                        || state.sizes?.length !== state.ready.length) throw Error();
                    plan.sizes = state.sizes;
                    plan.ready = state.ready;
                    plan.runtime = state.runtime;
                    plan.progress = state.progress;
                    plan.index = state.index;
                    plan.problem = state.error;
                    plan.received = true;
                } catch (_) { plan.problem = "invalid"; }
            }
        }
        onExited: code => {
            const download = plan.downloading;
            plan.operation = "";
            if (plan.cancelled || plan.scanning !== plan.profile) {
                plan.run("status");
                return;
            }
            if (code !== 0 || !plan.received || (download && !plan.installed))
                plan.problem = plan.problem || "invalid";
            if (download && plan.activate && plan.request === plan.target && plan.runtime
                && plan.installed && !plan.problem && plan.link.ready) inference.start(true, plan.scanning);
            plan.activate = false;
            plan.request = "";
        }
    }
}
