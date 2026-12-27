pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Standalone preview only. Retain geometry, never window titles or app IDs.
Scope {
    id: perch

    property bool enabled: false
    readonly property string outputName: enabled ? state.output : ""
    readonly property bool overview: enabled && state.overview
    readonly property var display: Quickshell.screens.find(s => s.name === outputName)
    // Niri has no explicit fullscreen field. Allow for fractional scale rounding.
    readonly property bool fullscreen: !!display && state.rect.width > 0
        && state.rect.x <= 1 && state.rect.y <= 1
        && state.rect.x + state.rect.width >= display.width - 1
        && state.rect.y + state.rect.height >= display.height - 1
    readonly property rect windowRect: enabled && !overview && !fullscreen ? state.rect : Qt.rect(0, 0, 0, 0)

    QtObject {
        id: state
        property var workspaces: ({})
        property var windows: ({})
        property var workspaceId: null
        property var windowId: null
        property bool overview: false
        property string output: ""
        property rect rect

        function clear(): void {
            workspaces = {};
            windows = {};
            workspaceId = windowId = null;
            overview = false;
            output = "";
            rect = Qt.rect(0, 0, 0, 0);
        }
        function update(): void {
            output = workspaces[workspaceId] ?? "";
            const win = windows[windowId];
            const layout = win?.layout;
            const pos = layout?.tile_pos_in_workspace_view;
            const size = layout?.window_size;
            const offset = layout?.window_offset_in_tile ?? [0, 0];
            rect = output && win?.workspace === workspaceId && pos && size
                && size[0] > 0 && size[1] > 0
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
                workspaceId = null;
                for (const ws of event.WorkspacesChanged.workspaces) {
                    workspaces[ws.id] = ws.output;
                    if (ws.is_focused) workspaceId = ws.id;
                }
            } else if (event.WorkspaceActivated?.focused) {
                workspaceId = event.WorkspaceActivated.id;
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
        path: Quickshell.env("NIRI_SOCKET") ?? ""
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
