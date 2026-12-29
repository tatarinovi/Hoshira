pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Retain geometry, never window titles or app IDs. A pinned companion follows
// the active workspace on its own output, independent of keyboard focus.
Scope {
    id: perch

    // The standalone rig can run without CoreLink. Umbriel geometry is
    // already output-local and follows the active workspace on each output.
    property var link: null
    readonly property bool umbriel: link?.umbriel ?? (!!Quickshell.env("UMBRIEL_SOCKET")
        || [Quickshell.env("XDG_CURRENT_DESKTOP"), Quickshell.env("XDG_SESSION_DESKTOP")]
            .join(":").toLowerCase().split(":").includes("umbriel"))
    property bool enabled: false
    property string pinned: ""
    onPinnedChanged: Qt.callLater(state.update)
    readonly property string outputName: !enabled ? "" : umbriel
        ? (link?.desktop?.workspaces?.find(ws => ws.focused)?.output ?? "") : state.output
    readonly property bool overview: enabled && (umbriel ? !!link?.desktop?.overview : state.overview)
    readonly property var display: Quickshell.screens.find(s => s.name === (pinned || outputName))
    readonly property var geometry: enabled && umbriel && display ? link?.desktop?.perches?.[display.name] : null
    // Niri has no explicit fullscreen field. Allow for fractional scale rounding.
    readonly property bool fullscreen: umbriel ? !!geometry?.fullscreen : enabled && !!display && (state.rect.width > 0
        ? state.rect.x <= 1 && state.rect.y <= 1
            && state.rect.x + state.rect.width >= display.width - 1
            && state.rect.y + state.rect.height >= display.height - 1
        : state.unplaced.width > 0 && state.unplaced.height > 0
            && Math.abs(state.unplaced.width - display.width) <= 1
            && Math.abs(state.unplaced.height - display.height) <= 1)
    readonly property rect windowRect: {
        if (!enabled || overview || fullscreen) return Qt.rect(0, 0, 0, 0);
        if (!umbriel) return state.rect;
        const box = geometry;
        if (!box || !(box.width > 0 && box.height > 0)) return Qt.rect(0, 0, 0, 0);
        return Qt.rect(box.x, box.y, box.width, box.height);
    }

    QtObject {
        id: state
        property var workspaces: ({})
        property var active: ({})
        property var selected: ({})
        property var windows: ({})
        property var workspaceId: null
        property var windowId: null
        property bool overview: false
        property string output: ""
        property rect rect
        // Niri can omit the tile position in fullscreen. Never invent a perch
        // for an unplaced window, even when its size matches the output.
        property size unplaced: Qt.size(0, 0)

        function clear(): void {
            workspaces = {};
            active = {};
            selected = {};
            windows = {};
            workspaceId = windowId = null;
            overview = false;
            output = "";
            rect = Qt.rect(0, 0, 0, 0);
            unplaced = Qt.size(0, 0);
        }
        function update(): void {
            output = workspaces[workspaceId] ?? "";
            const ws = perch.pinned ? active[perch.pinned] : workspaceId;
            const win = windows[ws === workspaceId ? windowId : selected[ws]];
            const layout = win?.layout;
            const pos = layout?.tile_pos_in_workspace_view;
            const size = layout?.window_size;
            const offset = layout?.window_offset_in_tile ?? [0, 0];
            const valid = ws != null && win?.workspace === ws && size && size[0] > 0 && size[1] > 0;
            unplaced = valid && !pos ? Qt.size(size[0], size[1]) : Qt.size(0, 0);
            rect = valid && pos
                ? Qt.rect(pos[0] + offset[0], pos[1] + offset[1], size[0], size[1])
                : Qt.rect(0, 0, 0, 0);
        }
        function remember(win: var): void {
            windows[win.id] = {workspace: win.workspace_id, layout: win.layout};
            if (win.is_focused) windowId = win.id;
            else if (windowId === win.id) windowId = null;
        }
        function receive(line: string): void {
            let event;
            try { event = JSON.parse(line); } catch (_) { return; }
            if (event.WorkspacesChanged) {
                workspaces = {};
                active = {};
                selected = {};
                workspaceId = null;
                for (const ws of event.WorkspacesChanged.workspaces) {
                    workspaces[ws.id] = ws.output;
                    if (ws.is_active) active[ws.output] = ws.id;
                    selected[ws.id] = ws.active_window_id;
                    if (ws.is_focused) workspaceId = ws.id;
                }
            } else if (event.WorkspaceActivated) {
                const ws = event.WorkspaceActivated;
                active[workspaces[ws.id]] = ws.id;
                if (ws.focused) workspaceId = ws.id;
            } else if (event.WorkspaceActiveWindowChanged) {
                const change = event.WorkspaceActiveWindowChanged;
                selected[change.workspace_id] = change.active_window_id;
            } else if (event.WindowsChanged) {
                windows = {};
                windowId = null;
                for (const win of event.WindowsChanged.windows) remember(win);
            } else if (event.WindowOpenedOrChanged) {
                remember(event.WindowOpenedOrChanged.window);
            } else if (event.WindowLayoutsChanged) {
                for (const [id, layout] of event.WindowLayoutsChanged.changes)
                    if (windows[id]) windows[id].layout = layout;
            } else if (event.WindowFocusChanged) {
                windowId = event.WindowFocusChanged.id;
            } else if (event.WindowClosed) {
                delete windows[event.WindowClosed.id];
            } else if (event.OverviewOpenedOrClosed) {
                overview = event.OverviewOpenedOrClosed.is_open;
            } else return;
            Qt.callLater(update);
        }
    }

    Socket {
        id: socket
        path: perch.umbriel ? "" : (Quickshell.env("NIRI_SOCKET") ?? "")
        readonly property bool listen: perch.enabled && !!path
        onListenChanged: {
            retry.stop();
            connected = listen;
            if (!listen) state.clear();
        }
        onConnectionStateChanged: {
            if (connected && listen) {
                retry.stop();
                write('"EventStream"\n');
                flush();
            } else {
                state.clear();
                if (listen) retry.restart();
            }
        }
        onError: if (listen && !connected) retry.restart()
        parser: SplitParser {
            splitMarker: "\n"
            onRead: line => { if (socket.listen) state.receive(line); }
        }
    }
    Timer {
        id: retry
        interval: 2000
        onTriggered: if (socket.listen && !socket.connected) socket.connected = true
    }
}
