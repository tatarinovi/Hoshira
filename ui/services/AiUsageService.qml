pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQml
import Quickshell
import Quickshell.Io

// Shared across outputs. A panel badge never needs the OpenRouter key.
Scope {
    id: usage
    required property string executable
    required property bool badgeVisible
    property bool enabled: true
    property bool chatgptEnabled: true
    property bool openrouterEnabled: true
    readonly property bool active: enabled && (chatgptEnabled || openrouterEnabled)
    property int minutes: 5
    property int openMenus: 0
    readonly property int interval: minutes * 60000
    property var codex: null
    property var openrouter: null
    property double fullRefresh: 0
    property double badgeRefresh: 0
    property bool badgeOnly: false
    property bool pendingFull: false
    property bool busy: false
    property bool discarded: false
    readonly property string percent: active && chatgptEnabled && Number.isFinite(codex?.primary?.remaining)
        ? Math.round(codex.primary.remaining) + "%" : ""

    // A provider change invalidates both the visible snapshot and an in-flight reply.
    function invalidate(): void {
        update.stop();
        pendingFull = false;
        discarded = true;
        if (query.running) query.running = false;
        codex = null;
        openrouter = null;
        fullRefresh = 0;
        badgeRefresh = 0;
        Qt.callLater(schedule);
    }
    onEnabledChanged: invalidate()
    onChatgptEnabledChanged: invalidate()
    onOpenrouterEnabledChanged: invalidate()

    function refresh(manual: bool, background = false): void {
        if (!active || !executable || (!manual && !interval) || (background && !chatgptEnabled)) return;
        const age = Date.now() - (background ? badgeRefresh : fullRefresh);
        if (!manual && age >= 0 && age < interval) return;
        if (busy) {
            if (!background && (discarded || (badgeOnly && openrouterEnabled))) pendingFull = true;
            return;
        }
        pendingFull = false;
        busy = true;
        update.stop();
        discarded = false;
        badgeOnly = background && openrouterEnabled;
        const flags = !chatgptEnabled ? ["--openrouter-only"]
            : background || !openrouterEnabled ? ["--codex-only"] : [];
        query.command = [executable, "--json", "ai-usage"].concat(flags);
        query.running = true;
    }

    Timer {
        id: update
        onTriggered: { usage.refresh(false, usage.openMenus < 1); usage.schedule(); }
    }
    function schedule(): void {
        update.stop();
        if (!active || !interval || !executable || busy) return;
        if (openMenus < 1 && (!badgeVisible || !chatgptEnabled)) return;
        const previous = openMenus > 0 ? fullRefresh : badgeRefresh;
        const age = Date.now() - previous;
        update.interval = age < 0 ? 1 : Math.max(1, interval - age);
        update.start();
    }
    onIntervalChanged: Qt.callLater(schedule)
    onExecutableChanged: Qt.callLater(schedule)
    onBadgeVisibleChanged: Qt.callLater(schedule)
    onOpenMenusChanged: {
        if (openMenus > 0) refresh(false);
        schedule();
    }
    Component.onCompleted: schedule()
    onBusyChanged: if (!busy) Qt.callLater(schedule)
    Process {
        id: query
        stdout: StdioCollector {
            onStreamFinished: {
                if (usage.discarded) return;
                let result;
                try { result = JSON.parse(text); } catch (_) {}
                const failure = {error: Tr.t("aiUsageService.failedGetLimits")};
                if (usage.chatgptEnabled) {
                    usage.codex = result?.codex ?? failure;
                    usage.badgeRefresh = Date.now();
                }
                if (!usage.badgeOnly) {
                    if (usage.openrouterEnabled) usage.openrouter = result?.openrouter ?? failure;
                    usage.fullRefresh = Date.now();
                }
            }
        }
        onExited: {
            if (usage.pendingFull) {
                Qt.callLater(() => {
                    usage.busy = false;
                    if (usage.pendingFull) usage.refresh(true);
                });
            } else {
                usage.busy = false;
            }
        }
    }
}
