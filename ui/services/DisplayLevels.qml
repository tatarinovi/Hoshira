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
    property double checkedAt: 0
    property int revision: 0
    property bool detectPending: false
    property var pending: []
    property var current: null
    readonly property bool busy: current !== null
    readonly property bool writing: !!current?.id || pending.length > 0

    function invalidate(): void {
        ++revision;
        checkedAt = 0;
        pending = [];
        detectPending = false;
        displays = [];
        warmup.restart();
    }
    onTopologyChanged: invalidate()
    onExecutableChanged: warmup.restart()
    Component.onCompleted: warmup.restart()
    Timer {
        id: warmup
        interval: 300
        onTriggered: levels.refresh()
    }
    function refresh(force = false): void {
        if (!executable) return;
        const age = Date.now() - checkedAt;
        if (!force && age >= 0 && age < 15000) return;
        if (current && !current.id && current.revision === revision) return;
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
                    checkedAt = Date.now();
                    if (!displays.length) errorText = "Нет доступных дисплеев с регулировкой яркости";
                }
            } catch (_) {
                checkedAt = 0;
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
