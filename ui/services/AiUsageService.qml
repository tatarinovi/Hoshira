pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import Quickshell.Io

// Shared across outputs. A panel badge never needs the OpenRouter key.
Scope {
    id: usage
    required property string executable
    required property bool badgeVisible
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
    readonly property string percent: Number.isFinite(codex?.primary?.remaining)
        ? Math.round(codex.primary.remaining) + "%" : ""

    function refresh(manual: bool, background = false): void {
        if (!executable || (!manual && !interval)) return;
        const age = Date.now() - (background ? badgeRefresh : fullRefresh);
        if (!manual && age >= 0 && age < interval) return;
        if (busy) {
            if (badgeOnly && !background) pendingFull = true;
            return;
        }
        pendingFull = false;
        busy = true;
        update.stop();
        badgeOnly = background;
        query.command = [executable, "--json", "ai-usage"].concat(background ? ["--codex-only"] : []);
        query.running = true;
    }

    Timer {
        id: update
        onTriggered: { usage.refresh(false, usage.openMenus < 1); usage.schedule(); }
    }
    function schedule(): void {
        update.stop();
        if (!interval || !executable || (!badgeVisible && openMenus < 1) || busy) return;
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
                let result;
                try { result = JSON.parse(text); } catch (_) {}
                const failure = {error: "Не удалось получить лимиты. Повторите запрос."};
                usage.codex = result?.codex ?? failure;
                usage.badgeRefresh = Date.now();
                if (!usage.badgeOnly) {
                    usage.openrouter = result?.openrouter ?? failure;
                    usage.fullRefresh = usage.badgeRefresh;
                }
            }
        }
        onExited: {
            if (usage.pendingFull) {
                Qt.callLater(() => {
                    usage.busy = false;
                    usage.refresh(true);
                });
            } else {
                usage.busy = false;
            }
        }
    }
}
