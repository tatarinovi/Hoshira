import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: service
    IpcHandler {
        target: "launcher"
        function current(): string {
            return service.output;
        }
        function toggle(): void {
            service.toggleDefault();
        }
        function screen(name: string): void {
            if (service.outputs.some(s => s.name === name))
                service.toggle(name);
        }
    }
    // Track asynchronous catalogue changes even when the launcher is closed.
    function application(appId: string): var {
        return appId && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(appId) : null;
    }
    required property var layouts
    property string output: ""
    function toggle(screen: string): void {
        output = output === screen ? "" : screen;
    }
    function close(): void {
        output = "";
    }
    readonly property var outputs: Quickshell.screens.filter(s => link.panelMode === "line"
        || Object.values(layouts[s.name] ?? layouts["*"] ?? {}).some(zone => zone.includes("island")))
    onOutputsChanged: if (!outputs.some(s => s.name === output))
        close()
    function toggleDefault(): void {
        if (output || !outputs.length) {
            close();
            return;
        }
        // Several workspaces can be active, but only one has keyboard focus.
        const focused = link.desktop?.workspaces?.find(w => w.focused)?.output;
        toggle(outputs.find(s => s.name === focused)?.name
            ?? outputs.find(s => s.name === link.preferences.primary_output)?.name
            ?? outputs[0].name);
    }
    property bool activated: false
    readonly property var apps: activated ? listApps() : []
    // Also used by Line while its menu is open, without activating launcher IPC.
    function listApps(): var {
        return DesktopEntries.applications.values.filter(a => !a.noDisplay && a.name).map(a => ({
                entry: a,
                name: a.name.toLowerCase(),
                terms: [a.name, a.genericName, a.comment, a.id, ...a.keywords].join(" ").toLowerCase(),
                icon: a.icon ? Quickshell.iconPath(a.icon, true) : ""
            })).sort((a, b) => a.name.localeCompare(b.name));
    }
    required property CoreLink link
    property bool recentOnly: false
    onRecentOnlyChanged: scheduleSearch()
    property string query: ""
    property int sequence: 0
    property var ranked: []
    property bool pending: false
    readonly property var results: link.ready ? ranked : apps.filter(a => query.toLowerCase().trim().split(/\s+/).every(w => a.terms.includes(w)))
    onAppsChanged: {
        sequence++;
        ranked = [];
        pending = link.ready && !!output;
        sync.restart();
    }
    onOutputChanged: {
        if (output && !activated) {
            activated = true;
            sync.restart();
        }
        query = "";
        recentOnly = !!output && !!link.preferences.recent_first;
        scheduleSearch();
    }
    onQueryChanged: scheduleSearch()
    function scheduleSearch(): void {
        sequence++;
        pending = link.ready && !!output;
        if (!pending)
            ranked = [];
        else
            Qt.callLater(search);
    }
    function search(): void {
        if (output && !sync.running)
            refresh();
    }
    Connections {
        target: service.link
        function onReadyChanged() {
            sync.restart();
        }
        function onUsageChanged() {
            service.refresh();
        }
        function onRanked(message) {
            if (message.seq !== service.sequence || !service.output)
                return;
            service.ranked = message.rows.map(i => service.apps[i]).filter(Boolean);
            service.pending = false;
        }
    }
    Timer {
        id: sync
        interval: 0
        onTriggered: service.upload()
    }
    function upload(): void {
        if (!link.ready || !activated)
            return;
        let batch = [];
        let reset = true;
        let size = 0;
        for (const app of apps.slice(0, 8192)) {
            const row = {
                id: app.entry.id,
                name: app.name.slice(0, 256),
                terms: app.terms.slice(0, 1000)
            };
            const length = JSON.stringify(row).length + 1;
            if (size + length > 2600 && batch.length) {
                link.send({
                    v: 1,
                    op: "catalog",
                    reset,
                    apps: batch
                }, true);
                reset = false;
                batch = [];
                size = 0;
            }
            batch.push(row);
            size += length;
        }
        link.send({
            v: 1,
            op: "catalog",
            reset,
            apps: batch
        });
        refresh();
    }
    function refresh(): void {
        sequence++;
        pending = link.ready && !!output;
        if (!pending || !query)
            ranked = [];
        if (pending)
            link.send({
                v: 1,
                op: "search",
                recent: recentOnly,
                query,
                seq: sequence
            });
    }
    // Probe once in a managed session. Keep native launch for other sessions.
    property bool scopes: false
    property bool gtkLaunch: false
    Process {
        running: !!Quickshell.env("INVOCATION_ID")
        command: ["sh", "-c", "command -v systemd-run >/dev/null && systemctl --user show --property=Version >/dev/null || exit 1; command -v gtk-launch >/dev/null || exit 2"]
        onExited: code => {
            service.scopes = code === 0 || code === 2;
            service.gtkLaunch = code === 0;
        }
    }
    function launch(app: var): void {
        if (pending && link.ready || !app?.entry)
            return;
        const id = app.entry.id;
        const scope = scopes ? ["systemd-run", "--user", "--scope", "--collect", "--quiet", "--expand-environment=no", "--"] : [];
        if (app.entry.runInTerminal) {
            const terminal = Quickshell.env("TERMINAL") || "kitty";
            Quickshell.execDetached({
                command: [...scope, terminal, "-e", ...app.entry.command],
                workingDirectory: app.entry.workingDirectory
            });
        } else if (gtkLaunch && id && !id.startsWith("-")) {
            // Quickshell strips one suffix. An ID can itself end in .desktop (Telegram).
            Quickshell.execDetached([...scope, "gtk-launch", id + ".desktop"]);
        } else {
            app.entry.execute();
        }
        if (link.ready)
            link.send({
                v: 1,
                op: "launched",
                app: id
            });
        close();
    }
}
