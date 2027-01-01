pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: layers
    required property string path
    required property var link
    readonly property string key: path || "*"
    readonly property string token: link.preferences.wall_layers?.[key] ?? ""
    readonly property string identity: JSON.stringify([key,token])
    readonly property string cacheHome: Quickshell.env("XDG_CACHE_HOME") ?? ""
    readonly property string root: (cacheHome.startsWith("/") ? cacheHome : Quickshell.env("HOME")+"/.cache")+"/hoshira/layers"
    readonly property url front: token && verified === identity
        ? "file://" + root.split("/").map(s => encodeURIComponent(s)).join("/") + "/" + token + "/front.png" : ""
    readonly property bool busy: worker.running
    property bool failed: false
    property string activeProfile: ""
    property bool manual: false
    property string verified: ""
    property string pending: ""
    property bool generating: false
    property bool lookupEnabled: true
    onLookupEnabledChanged: if (lookupEnabled) Qt.callLater(check)
    function save(value: string): void {
        const next = Object.assign({}, link.preferences.wall_layers ?? {});
        if (value) next[key] = value;
        else delete next[key];
        link.setOption("wall_layers", next);
    }
    function cancel(): void {
        pending = "";
        if (worker.running) worker.running = false;
    }
    function start(generate: bool, profile = "balanced"): void {
        if (worker.running || (!generate && (!token || verified === identity))) return;
        failed = false;
        generating = generate;
        pending = identity;
        const src = path || decodeURIComponent(Qt.resolvedUrl("../assets/dusk.png").toString().slice(7));
        const script = decodeURIComponent(Qt.resolvedUrl("layer_worker.py").toString().slice(7));
        const base = Quickshell.env("HOME") + "/.local/lib/hoshira/layers";
        worker.command = ["/bin/sh","-c",'py="$1"; shift; [ -x "$py" ] || py=python3; exec "$py" -IB "$@"',
            "layers", base+"/bin/python", script, src, base+"/models", root].concat(generate ? ["--profile", profile] : ["--lookup", "--token", token]);
        worker.running = true;
    }
    function check(): void { if (lookupEnabled) start(false); }
    onIdentityChanged: {
        verified = "";
        activeProfile = "";
        manual = false;
        failed = false;
        if (pending && pending !== identity) cancel();
        Qt.callLater(check);
    }
    Process {
        id: worker
        stdout: StdioCollector { id: result }
        onExited: code => {
            const request = layers.pending;
            layers.pending = "";
            if (request !== layers.identity) {
                if (!layers.generating || layers.token) Qt.callLater(layers.check);
                return;
            }
            const value = result.text.trim();
            if (code !== 0) { layers.failed = true; return; }
            if (layers.generating) {
                if (!/^[a-f0-9]{64}$/.test(value)) layers.failed = true;
                else if (value !== layers.token) layers.save(value);
                else Qt.callLater(layers.check);
                return;
            }
            try {
                const info = JSON.parse(value);
                if (info.token !== layers.token || !["light","balanced","high"].includes(info.profile))
                    throw Error();
                layers.activeProfile = info.profile;
                layers.manual = info.manual === true;
                layers.verified = request;
            } catch (_) { layers.failed = true; }
        }
    }
}
