import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    signal openKeyboardSettings()
    signal openNetworkSettings()
    signal lockRequested()
    signal monitorPowerResult(var requestedOn)
    property string idleIssue: ""
    property var luminanceMaps: ({})
    signal openShortcutSettings(string key)
    signal openSettingField(int page, string label, int tab)
    // Значение до первого snapshot также защищает от унаследованного NIRI_SOCKET.
    property string backendName: {
        for (const key of ["XDG_CURRENT_DESKTOP", "XDG_SESSION_DESKTOP"]) {
            for (const item of (Quickshell.env(key) || "").toLowerCase().split(":")) {
                if (item === "umbriel") return "umbriel";
                if (item === "niri" || item === "biri") return "niri";
            }
        }
        return Quickshell.env("UMBRIEL_SOCKET") ? "umbriel" : "";
    }
    readonly property bool umbriel: backendName === "umbriel"
    property var capabilities: null
    property var liquidControls: null
    function updateLiquid(values: var): void {
        if (!checkLiquid || !liquidReady || liquid.running) return;
        liquidIssue = "";
        liquid.install = false;
        liquid.tuning = true;
        liquid.command = [executable, "--json", "umbriel", "liquid-set", JSON.stringify(values)];
        liquid.running = true;
    }
    property bool liquidReady: false
    property string liquidIssue: ""
    readonly property bool liquidBusy: liquid.running
    readonly property bool checkLiquid: umbriel && ready && !!executable
        && preferences.glass_material === "liquid-glass"
    onCheckLiquidChanged: {
        if (checkLiquid && !liquidReady) prepareLiquid(false);
        if (!checkLiquid && !liquid.running) liquidReady = false;
    }
    function prepareLiquid(install: bool): void {
        if (!umbriel || !ready || !executable || liquid.running) return;
        liquidIssue = "";
        liquid.tuning = false;
        liquid.install = install;
        liquid.command = [executable, "--json", "umbriel", install ? "liquid-glass" : "liquid-status"];
        liquid.running = true;
    }
    Process {
        id: liquid
        property bool install: false
        property bool tuning: false
        stdout: StdioCollector { id: liquidReply }
        onExited: code => {
            if (!root.umbriel || !root.ready) return;
            let report = {};
            try { report = JSON.parse(liquidReply.text); } catch (_) {}
            if (code !== 0 || !report?.ok || !report.controls) {
                if (!tuning) root.liquidReady = false;
                root.liquidIssue = report?.error?.message || Tr.t("glassChoices.failed");
                return;
            }
            root.liquidControls = report.controls;
            root.liquidReady = true;
            if (install) root.setOption("glass_material", "liquid-glass");
        }
    }
    readonly property bool biriDetected: !umbriel && (capabilities?.biri_effects ?? compositor.biri)
    readonly property bool hasMagnifier: capabilities?.magnifier ?? (umbriel || biriDetected)
    readonly property bool hasWindowPreviews: capabilities?.window_previews ?? !umbriel
    property string revision: ""
    function detectBiri(refresh = false): void {
        if (capabilities || umbriel || !executable || compositor.running || (!refresh && compositor.checked === executable)) return;
        compositor.checked = executable;
        compositor.command = [executable, "effects", "detect"];
        compositor.running = true;
    }
    Process {
        id: compositor
        property string checked: ""
        property bool biri: false
        stdout: StdioCollector {
            onStreamFinished: {
                try { compositor.biri = JSON.parse(text).biri === true; }
                catch (_) { compositor.biri = false; }
            }
        }
    }
    signal openSettings
    signal openTool(string name, string output)
    property var preferences: ({})
    readonly property bool activityTracking: preferences.activity_tracking ?? false
    readonly property bool micDucking: preferences.mic_ducking ?? false
    signal previewOsd(string kind)
    readonly property IntegrationSync integrations: IntegrationSync { link: root }
    readonly property CalendarService calendar: CalendarService { link: root }
    readonly property AiService ai: AiService { link: root }
    readonly property NaomiChat naomiChat: NaomiChat { link: root }
    readonly property UpdateService updates: UpdateService { link: root }
    readonly property LanguageModelService languageModels: LanguageModelService { executable: root.executable }
    readonly property UserAccount account: UserAccount {}
    function setOption(key: string, value: var): void {
        const patch = {};
        patch[key] = value;
        send({v: 1, op: "set", key: "preferences", value: patch});
    }
    signal ranked(var message)
    signal usageChanged
    property bool noticeIcons: false
    property bool performanceSupported: false
    property var samples: []
    property int performanceClients: 0
    readonly property PhoneLink phone: PhoneLink { executable: root.executable }
    Timer {
        running: root.performanceClients > 0 && root.ready && root.performanceSupported
        triggeredOnStart: true
        repeat: true
        interval: 2000
        onTriggered: root.send({v: 1, op: "performance"})
    }
    property var progressTasks: []
    signal historyReceived(var history)
    property string executable: ""
    property var fonts: ({})
    property int surfaceOpacity: 62
    property string panelStyle: "capsules"
    property bool quiet: false
    property int unreadCount: 0
    readonly property bool unread: unreadCount > 0
    property var notices: []
    property var snoozed: []
    property bool notificationStorageError: false
    signal remindersReceived(var keys)
    readonly property double quietUntil: preferences.quiet_until_ms ?? 0
    function temporaryQuiet(delay: string): void {
        if (ready && !needsUpdate)
            send({v:1, op:"quiet_notifications", delay});
    }
    readonly property bool connected: socket.connected
    property bool ready: false
    readonly property int requiredApi: 61
    property bool magnifierActive: false
    property string magnifierError: ""
    function magnifierAction(action: string): void {
        if (ready && umbriel && !needsUpdate)
            send({v: 1, op: "magnifier", action});
    }
    property var nightLight: ({})
    readonly property string nightStatus: {
        if (!ready) return Tr.t("common.noConnectionCore");
        if (needsUpdate) return Tr.t("common.coreHoshira");
        if (nightLight.error) return Tr.t("coreLink.filter");
        const state = nightLight.applied ? (preferences.night_filter === "mono"
            ? Tr.t("common.grayscale") : nightLight.kelvin + Tr.t("common.kelvin")) : nightLight.active ? Tr.t("coreLink.enabling") : Tr.t("common.offMasculine");
        if (nightLight.override) return state + Tr.t("coreLink.temporary");
        return preferences.night_mode === "schedule" ? state + Tr.t("coreLink.scheduleSuffix") : state;
    }
    function toggleNightLight(): void {
        if (ready && !needsUpdate)
            send({v: 1, op: "night_light", action: "toggle"});
    }
    property bool gameActive: false
    property var gameSources: []
    property var gameOutputs: []
    readonly property bool gameLocal: gameActive && preferences.game_mode === "auto"
        && preferences.game_scope === "game"
    function gameOn(output: string): bool {
        return gameActive && (!gameLocal || gameOutputs.includes(output));
    }
    readonly property bool gameMute: gameActive && (preferences.game_pause_sound ?? preferences.game_pause_notifications ?? true)
    property bool gameReturning: false
    readonly property bool gameQuiet: gameActive && (preferences.game_pause_notifications ?? true)
    readonly property bool gamePauseMotion: gameActive && (preferences.game_pause_motion ?? true)
    readonly property bool gamePauseVisualizers: gameActive && (preferences.game_pause_visualizers ?? true)
    readonly property string gameStatus: {
        if (!ready) return Tr.t("common.noConnectionCore");
        if (!gameActive) return preferences.game_mode === "auto" ? (desktop ? Tr.t("coreLink.waitingGames") : Tr.t("coreLink.noConnection")) : Tr.t("common.offMasculine");
        if (!gameSources.length) return Tr.t("coreLink.onManual");
        return (gameReturning ? Tr.t("coreLink.pause") : "") + gameSources.map(id => DesktopEntries.heuristicLookup(id)?.name || id).join(", ");
    }
    function gameRule(id: string, rule: string): void {
        send({v: 1, op: "set", key: "game_rule", value: {app_id: id, rule}});
    }
    property int coreApi: 0
    readonly property bool needsUpdate: ready && coreApi !== requiredApi
    property int aiUsageMinutes: 5
    property bool aiUsagePercent: true
    property bool showSeconds: false
    property string panelMode: "dynamic"
    property var lineLayouts: ({})
    property var layouts: ({})
    property var wallpapers: ({})
    property int overviewBlur: 0
    property var desktop: null
    // Do not unmask private content during an IPC reconnect. A fresh Niri
    // event stream first sends unrelated desktop events before CastsChanged.
    property bool sharing: false
    // У Umbriel нет достоверного списка всех трансляций. Сохраняем маски на всех выходах.
    readonly property bool privacyActive: (umbriel || sharing) && (preferences.privacy?.enabled ?? true)
    // A disconnected or unknown output must never unmask the remaining displays.
    readonly property string castOutput: {
        const name = desktop?.cast_output;
        return desktop?.casts_ready && desktop.active_casts === 1 && name
            && Quickshell.screens.some(s => s.name === name) ? name : "";
    }
    readonly property bool privacyConfigured: ["notifications", "clipboard", "calendar", "notes", "naomi"]
        .some(field => preferences.privacy?.[field] ?? true)
    readonly property string privacySummary: {
        if (!ready || needsUpdate) return Tr.t("common.noConnectionCore");
        if (preferences.privacy?.enabled === false)
            return umbriel ? Tr.t("coreLink.hiding") : Tr.t("coreLink.autoHiding");
        if (!privacyConfigured) return Tr.t("coreLink.noCategories");
        if (!privacyActive) return Tr.t("coreLink.privacyOnShare");
        return castOutput ? Tr.t("coreLink.privacyOnScreen").arg(castOutput)
                          : Tr.t("coreLink.privacyOnAllScreens");
    }
    function privateOn(output: string): bool {
        return privacyActive && (!castOutput || !output || output === castOutput);
    }
    function conceals(field: string, output: string): bool {
        return privateOn(output) && (preferences.privacy?.[field] ?? true);
    }
    function visibleCalendar(output: string): CalendarService {
        return conceals("calendar", output) ? null : calendar;
    }
    property var spaces: []
    property var windows: []
    // Keep panel models stable on keyboard, overview and unrelated updates.
    onDesktopChanged: {
        if (desktop?.active_casts > 0) sharing = true;
        else if (desktop?.active_casts === 0 && desktop.casts_ready !== false) sharing = false;
        const nextSpaces = desktop?.workspaces ?? [];
        const nextWindows = desktop?.windows ?? [];
        if (!sameRows(spaces, nextSpaces)) spaces = nextSpaces;
        if (!sameRows(windows, nextWindows)) windows = nextWindows;
    }
    function sameRows(left: var, right: var): bool {
        return left.length === right.length && left.every((row, i) => {
            const next = right[i];
            for (const key in row)
                if (row[key] !== next[key]) return false;
            for (const key in next)
                if (!(key in row)) return false;
            return true;
        });
    }
    property string errorMessage: ""

    function focus(kind: string, id: string): void {
        if (ready && desktop)
            send({
                v: 1,
                op: "focus",
                kind: kind,
                id: id
            });
    }

    function send(message: var, buffered = false): void {
        socket.write(JSON.stringify(message) + "\n");
        // Catalogue batches are immediately followed by a search or final batch.
        if (!buffered)
            socket.flush();
    }

    Timer {
        id: retry
        interval: 250
        onTriggered: {
            interval = Math.min(5000, interval * 2);
            socket.connected = true;
        }
    }

    Socket {
        id: socket
        // Older cores reject unknown watch fields. The original watch still
        // provides the API version needed to show the upgrade prompt.
        property bool legacyWatch: false
        function watch(withProgress: bool): void {
            legacyWatch = !withProgress;
            const request = {v: 1, op: "watch", desktop: true, launcher: true, notifications: true};
            if (withProgress) request.progress = true;
            root.send(request);
        }
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hoshira.sock"
        Component.onCompleted: connected = true
        onError: {
            if (!connected)
                retry.restart();
        }
        onConnectionStateChanged: {
            root.ready = false;
            root.magnifierActive = false;
            root.magnifierError = "";
            root.nightLight = {};
            root.gameActive = false;
            root.gameSources = [];
            root.gameOutputs = [];
            root.gameReturning = false;
            root.performanceSupported = false;
            root.samples = [];
            root.progressTasks = [];
            root.desktop = null;
            if (connected) {
                retry.stop();
                watch(true);
            } else {
                retry.restart();
            }
        }
        parser: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                const message = JSON.parse(data);
                if (message.capabilities !== undefined)
                    root.capabilities = message.capabilities;
                if (message.event === "snapshot") {
                    root.revision = message.revision ?? "";
                    root.coreApi = message.ui_api ?? 0;
                    if (message.compositor)
                        root.backendName = message.compositor;
                    root.noticeIcons = message.notice_icons === true;
                    root.performanceSupported = message.performance_supported === true;
                }
                if (!root.ready && !socket.legacyWatch && message.error?.code === "invalid_request") {
                    socket.watch(false);
                    return;
                }
                if (message.progress !== undefined) {
                    root.progressTasks = message.progress.map(t => ({
                        key: "script:" + t.id, title: t.title, detail: t.detail,
                        sender: t.id, percent: t.percent
                    }));
                    if (message.event === "progress") return;
                }
                if (message.performance !== undefined) {
                    root.samples = message.performance;
                    return;
                }
                if (message.reminders !== undefined) {
                    root.remindersReceived(message.reminders);
                    return;
                }
                if (message.notifications !== undefined) {
                    root.notificationStorageError = message.notification_storage_error ?? false;
                    root.snoozed = message.snoozed ?? [];
                    root.notices = message.notifications;
                    root.unreadCount = message.unread_count ?? (message.unread ? 1 : 0);
                    if (message.event === "notifications")
                        return;
                }
                if (message.executable)
                    root.executable = message.executable;
                if (message.history !== undefined) {
                    root.historyReceived(message.history);
                    return;
                }
                if (message.rows !== undefined) {
                    root.ranked(message);
                    return;
                }
                if (message.event === "usage") {
                    root.usageChanged();
                    return;
                }
                if (message.monitors_on !== undefined)
                    root.monitorPowerResult(message.monitors_on);
                if (message.v !== 1 || !message.ok) {
                    root.errorMessage = message.error?.code ?? "protocol";
                    return;
                }
                // Deactivate before clearing the last output. Activate only after the
                // new scope is known, so banners on other monitors survive both edges.
                if (message.game_active === false)
                    root.gameActive = false;
                if (message.event === "snapshot" || message.event === "changed") {
                    if (JSON.stringify(root.preferences) !== JSON.stringify(message.config.preferences ?? {}))
                        root.preferences = message.config.preferences ?? {};
                }
                if (message.magnifier !== undefined) {
                    root.magnifierActive = message.magnifier.active;
                    root.magnifierError = message.magnifier.error;
                }
                if (message.event === "magnifier")
                    return;
                if (message.night_light !== undefined)
                    root.nightLight = message.night_light;
                if (message.event === "night_light")
                    return;
                if (typeof message.game_active === "boolean") {
                    if (JSON.stringify(root.gameSources) !== JSON.stringify(message.game_sources))
                        root.gameSources = message.game_sources ?? [];
                    if (JSON.stringify(root.gameOutputs) !== JSON.stringify(message.game_outputs))
                        root.gameOutputs = message.game_outputs ?? [];
                    root.gameReturning = !!message.game_returning;
                    root.gameActive = message.game_active;
                }
                if (message.event === "desktop" || message.event === "snapshot")
                    root.desktop = message.desktop ?? null;
                if (message.event === "desktop")
                    return;
                root.errorMessage = "";
                if (message.event === "snapshot" || message.event === "changed") {
                    if (JSON.stringify(root.fonts) !== JSON.stringify(message.config.fonts ?? {}))
                        root.fonts = message.config.fonts ?? {};
                    root.surfaceOpacity = message.config.surface_opacity ?? 62;
                    if (JSON.stringify(root.lineLayouts) !== JSON.stringify(message.config.line_layouts ?? {}))
                        root.lineLayouts = message.config.line_layouts ?? {};
                    root.panelMode = message.config.panel_mode ?? "dynamic";
                    root.panelStyle = message.config.panel_style ?? "capsules";
                    root.quiet = message.config.do_not_disturb ?? false;
                    root.aiUsageMinutes = message.config.ai_usage_minutes ?? 5;
                    root.aiUsagePercent = message.config.ai_usage_percent ?? true;
                    root.showSeconds = message.config.show_seconds;
                    if (JSON.stringify(root.layouts) !== JSON.stringify(message.config.layouts ?? {}))
                        root.layouts = message.config.layouts;
                    if (JSON.stringify(root.wallpapers) !== JSON.stringify(message.config.wallpapers ?? {}))
                        root.wallpapers = message.config.wallpapers ?? {};
                    root.overviewBlur = message.config.overview_blur ?? 0;
                    root.ready = true;
                    retry.interval = 250;
                }
            }
        }
    }
}
