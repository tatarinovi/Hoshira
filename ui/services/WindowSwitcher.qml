pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: controller
    required property CoreLink link
    required property bool blocked
    required property string activeOutput
    property string lib: Quickshell.env("HOME") + "/.local/lib/hoshira"
    property var order: []
    property string workspace: ""
    property string output: ""
    property string selected: ""
    property bool revealed: false
    readonly property bool active: order.length > 0
    readonly property var monitor: Quickshell.screens.find(s => s.name === output) ?? null
    readonly property var entries: {
        if (!order.length) return [];
        const candidates = workspace ? link.windows.filter(w => w.workspace === workspace) : link.windows;
        const byId = new Map(candidates.map(w => [w.id, w]));
        return order.map(id => byId.get(id)).filter(w => !!w);
    }
    readonly property int index: Math.max(0, entries.findIndex(w => w.id === selected))
    readonly property bool available: link.ready && !link.needsUpdate && !!link.desktop && !blocked

    function cancel(): void {
        revealed = false;
        selected = "";
        order = [];
        gate.running = false;
    }
    function finish(id: string): void {
        const valid = active && available && !!monitor && entries.some(w => w.id === id);
        cancel();
        if (valid) link.focus("window", id);
    }
    function step(delta: int): bool {
        if (blocked) return true;
        if (!available) return false;
        if (!active) {
            if (link.windows.length < 2) return true;
            if (gate.running || !link.desktop.recent_windows?.length) return false;
            output = activeOutput;
            if (!monitor) return false;
            // Freeze the workspace with the MRU order before the gate takes keyboard focus.
            const local = link.preferences.switcher?.current_workspace_only ?? false;
            workspace = local ? (link.spaces.find(s => s.focused)?.id ?? "") : "";
            if (local && !workspace) return true;
            order = link.desktop.recent_windows.slice();
            if (entries.length < 2) { cancel(); return true; }
            gate.running = true;
        }
        if (!entries.length) { cancel(); return true; }
        selected = entries[(index + delta + entries.length) % entries.length].id;
        return true;
    }
    onAvailableChanged: if (!available && active) cancel()
    onMonitorChanged: if (!monitor && active) cancel()
    onEntriesChanged: if (order.length) Qt.callLater(reconcile)
    function reconcile(): void {
        if (!active) return;
        if (!entries.length) cancel();
        else if (selected && !entries.some(w => w.id === selected)) selected = entries[0].id;
    }
    IpcHandler {
        target: "switcher"
        function next(): bool { return controller.step(1); }
        function previous(): bool { return controller.step(-1); }
        function visible(): bool { return controller.revealed; }
    }
    Process {
        id: gate
        command: [controller.lib + "/hoshira-alt-gate"]
        stdout: SplitParser {
            onRead: line => {
                if (line === "SHOW" && controller.active) controller.revealed = true;
            }
        }
        onExited: code => {
            if (!controller.active) return;
            if (code === 0) controller.finish(controller.selected);
            else controller.cancel();
        }
    }
    Timer {
        interval: 32000
        running: controller.active
        onTriggered: controller.cancel()
    }
}
