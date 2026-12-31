pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// One short-lived command at a time for all outputs. No periodic DDC polling.
Scope {
    id: levels
    required property string executable
    readonly property string topology: Quickshell.screens.map(s => s.name).sort().join("\n")
    readonly property var outputs: topology.split("\n").filter(name => /^(?:eDP|DP|HDMI|DVI|LVDS|USB-C)-/.test(name))
    property var displays: []
    signal levelConfirmed(string output, int level)
    property string errorText: ""
    property int revision: 0
    property bool detectPending: false
    property var pending: []
    // A cold wheel gesture must start from the physical level, never the
    // placeholder position. A later absolute drag supersedes that gesture.
    property var offsets: ({})
    property var current: null
    readonly property bool busy: current !== null
    readonly property bool writing: !!current?.id || pending.length > 0

    function invalidate(): void {
        ++revision;
        pending = [];
        offsets = {};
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
        path: (base.startsWith("/") ? base : Quickshell.env("HOME") + "/.cache") + "/hoshira/brightness.json"
        preload: true
        printErrors: false
        // CLI brightness shortcuts also update the cache, via atomic replacement.
        watchChanges: true
        property bool external: false
        onFileChanged: {
            if (!levels.busy) {
                external = true;
                reload();
            }
        }
        onLoaded: {
            const notify = external;
            external = false;
            if (levels.busy) return;
            try {
                const screens = levels.topology.split("\n");
                const rows = JSON.parse(text()).filter(d => typeof d?.id === "string"
                    && Number.isInteger(d.level) && d.level >= 0 && d.level <= 100
                    && (!/^card\d+-/.test(d.id) || screens.includes(d.id.replace(/^card\d+-/, ""))));
                if (notify) {
                    const changed = rows.filter(row => levels.displays.find(d => d.id === row.id)?.level !== row.level);
                    if (changed.length === 1)
                        levels.levelConfirmed(changed[0].id.replace(/^card\d+-/, ""), changed[0].level);
                }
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
    function reading(output: string): var {
        if (/^(eDP|LVDS)-/.test(output)) {
            const panels = displays.filter(d => !d.id.startsWith("card"));
            if (panels.length) return panels.length === 1 ? panels[0] : null;
        }
        const matches = displays.filter(d => d.id.replace(/^card\d+-/, "") === output);
        return matches.length === 1 ? matches[0] : null;
    }
    // Pending values are only a preview. An unsuccessful write restores the last reading.
    function preview(output: string): var {
        const queued = pending.find(change => change.output === output);
        if (queued) return queued.level;
        if (current?.revision === revision && current.output === output) return current.level;
        return reading(output)?.level ?? null;
    }
    function adjust(id: string, level: int): void {
        const output = id.replace(/^card\d+-/, "");
        if (!executable || !outputs.includes(output) || level < 1 || level > 100) return;
        delete offsets[output];
        if (preview(output) === level) return;
        pending = pending.filter(change => change.output !== output).concat([{output,level}]);
        pump();
    }
    function step(output: string, delta: int): void {
        if (!executable || !outputs.includes(output) || !delta) return;
        const level = preview(output);
        if (level !== null) {
            adjust(output, Math.max(1, Math.min(100, level + delta)));
            return;
        }
        offsets[output] = (offsets[output] ?? 0) + delta;
        if (!current || current.id || current.revision !== revision) detectPending = true;
        pump();
    }
    function pump(): void {
        if (busy || !executable || !(pending.length || detectPending)) return;
        // Delayed verification must never block a newer gesture on any display.
        const change = pending.find(item => !item.verify) ?? pending[0];
        if (change && (cooldown.running || (change.verify && settle.running))) return;
        const id = change?.output ?? "";
        current = {revision, id, output:change?.output, level:change?.level, verify:change?.verify};
        if (change) {
            pending = pending.filter(item => item.output !== id);
            cooldown.restart();
        } else detectPending = false;
        errorText = "";
        task.environment = {HOSHIRA_BRIGHTNESS_DRAG: change && !change.verify ? "1" : "0"};
        task.command = change ? [executable,"brightness",id,String(change.level)] : [executable,"brightness"];
        task.running = true;
    }
    function finish(code: int, output: string): void {
        if (current.revision === revision) {
            try {
                const data = JSON.parse(output);
                if (code !== 0 || !data.ok) throw new Error();
                if (current.id) {
                    if (!Number.isInteger(data.level) || data.level < 0 || data.level > 100
                            || typeof data.id !== "string") throw new Error();
                    const latest = !pending.some(p => p.output === current.output);
                    if (data.preview && !current.verify) {
                        // Only the final verified result may feed the cache and OSD.
                        if (latest) {
                            pending = pending.concat([{output:current.output, level:current.level, verify:true}]);
                            settle.restart();
                        }
                    } else {
                        displays = displays.some(d => d.id === data.id)
                            ? displays.map(d => d.id === data.id ? data : d) : displays.concat([data]);
                        if (latest) levelConfirmed(current.output, data.level);
                    }
                } else {
                    if (!Array.isArray(data.devices)) throw new Error();
                    if (JSON.stringify(data.devices) !== JSON.stringify(displays)) displays = data.devices;
                    if (!displays.length) errorText = Tr.t("displayLevels.noAvailableBrightness");
                    for (const [screen, delta] of Object.entries(offsets)) {
                        if (!delta) continue;
                        if (reading(screen)) step(screen, delta);
                        else errorText = Tr.t("displayLevels.noBrightness") + screen;
                    }
                }
            } catch (_) {
                errorText = current.id ? Tr.t("displayLevels.failedEditBrightness") : Tr.t("displayLevels.failedReadBrightness");
            }
        }
        if (!current.id && current.revision === revision) offsets = {};
        current = null;
        Qt.callLater(pump);
    }
    Timer { id: settle; interval: 110; onTriggered: levels.pump() }
    Timer { id: cooldown; interval: 36; onTriggered: levels.pump() }
    Process {
        id: task
        stdout: StdioCollector { id: reply }
        onExited: code => levels.finish(code,reply.text)
    }
}
