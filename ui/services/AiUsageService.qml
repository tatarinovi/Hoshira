pragma ComponentBehavior: Bound
import QtQml
import Quickshell
import Quickshell.Io

// Shared across outputs. A panel badge never needs the OpenRouter key.
Scope {
    id: usage
    required property string executable
    required property bool badgeVisible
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
        if (!executable) return;
        const age = Date.now() - (background ? badgeRefresh : fullRefresh);
        if (!manual && age >= 0 && age < (background ? 240000 : 60000)) return;
        if (busy) {
            if (badgeOnly && !background) pendingFull = true;
            return;
        }
        pendingFull = false;
        busy = true;
        badgeOnly = background;
        query.command = [executable, "--json", "ai-usage"].concat(background ? ["--codex-only"] : []);
        query.running = true;
    }

    Timer {
        interval: 300000
        triggeredOnStart: true
        repeat: true
        running: usage.badgeVisible && !!usage.executable
        onTriggered: usage.refresh(false, true)
    }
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
                    usage.fullRefresh = result?.ok ? usage.badgeRefresh : 0;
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
