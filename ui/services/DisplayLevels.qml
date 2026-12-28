pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// One short-lived command at a time for all outputs. No periodic DDC polling.
Scope {
    id: levels
    required property string executable
    readonly property string topology: Quickshell.screens.map(s => s.name).sort().join("\n")
    property var displays: []
    property string errorText: ""
    property int revision: 0
    property bool detectPending: false
    property var pending: []
    property var current: null
    readonly property bool busy: current !== null
    readonly property bool writing: !!current?.id || pending.length > 0

    function invalidate(): void {
        ++revision;
        pending = [];
        detectPending = false;
        displays = [];
        errorText = "";
        Qt.callLater(readCache);
    }
    onTopologyChanged: invalidate()
    // DDC can stall the compositor even from another process. Never probe on menu open.
    FileView {
        id: cache
        readonly property string base: Quickshell.env("XDG_CACHE_HOME") || ""
        path: (base.startsWith("/") ? base : Quickshell.env("HOME") + "/.cache") + "/sorae/brightness.json"
        preload: true
        printErrors: false
        onLoaded: {
            if (levels.busy) return;
            try {
                const screens = levels.topology.split("\n");
                const rows = JSON.parse(text()).filter(d => typeof d?.id === "string"
                    && Number.isInteger(d.level) && d.level >= 0 && d.level <= 100
                    && (!/^card\d+-/.test(d.id) || screens.includes(d.id.replace(/^card\d+-/, ""))));
                if (JSON.stringify(rows) !== JSON.stringify(levels.displays)) levels.displays = rows;
            } catch (_) {
                // A missing or damaged cache must never trigger automatic discovery.
            }
        }
    }
    function readCache(): void {
        if (!busy) cache.reload();
    }
    function probe(): void {
        if (!executable || busy) return;
        detectPending = true;
        pump();
    }
    function adjust(id: string, level: int): void {
        if (!executable || !displays.some(d => d.id === id)) return;
        pending = pending.filter(change => change.id !== id).concat([{id,level}]);
        pump();
    }
    function pump(): void {
        if (busy || !executable || !(pending.length || detectPending)) return;
        const change = pending[0];
        if (change) pending = pending.slice(1);
        else detectPending = false;
        current = {revision, id:change?.id};
        errorText = "";
        task.command = change ? [executable,"brightness",change.id,String(change.level)] : [executable,"brightness"];
        task.running = true;
    }
    function finish(code: int, output: string): void {
        if (current.revision === revision) {
            try {
                const data = JSON.parse(output);
                if (code !== 0 || !data.ok) throw new Error();
                if (current.id) {
                    displays = displays.map(d => d.id === data.id ? data : d);
                } else {
                    if (!Array.isArray(data.devices)) throw new Error();
                    if (JSON.stringify(data.devices) !== JSON.stringify(displays)) displays = data.devices;
                    if (!displays.length) errorText = "Нет доступных дисплеев с регулировкой яркости";
                }
            } catch (_) {
                errorText = current.id ? "Не удалось изменить яркость" : "Не удалось прочитать яркость";
            }
        }
        current = null;
        Qt.callLater(pump);
    }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => levels.finish(code,reply.text)
    }
}
