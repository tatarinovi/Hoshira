pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: chat
    required property var link
    readonly property var persona: link.preferences.naomi_chat ?? ({})
    readonly property var ai: link.ai
    readonly property bool save: persona.save ?? true
    readonly property bool available: link.ready && !link.needsUpdate
    readonly property string problem: !available ? Tr.t("naomiChat.connection")
        : !persona.enabled ? Tr.t("naomiChat.chats")
        : persona.integration !== "system" ? Tr.t("naomiChat.select")
        : ai.problem
    property bool secured: false
    readonly property bool masked: secured || !available || (link.privacyActive && (persona.private ?? true))
    readonly property bool quickBlocked: masked || link.privacyActive
    property bool onDesktop: false
    readonly property NaomiAside aside: NaomiAside {}
    property var invitation: null
    function acceptAside(): void {
        if (!aside.text) return;
        invitation = {role: "assistant", time: aside.shownAt, text: aside.text};
        show("quick");
    }
    property bool canReact: false
    property string view: ""
    readonly property bool full: view === "history"
    readonly property bool floating: view === "quick" || view === "menu"
    property string draft: ""
    property string defaultPrompt: ""
    property bool loaded: false
    property bool busy: false
    property string error: ""
    property var latest: []
    readonly property var tail: latest.length ? latest[latest.length - 1] : null
    readonly property bool retryable: !busy && ["error", "cancelled"].includes(tail?.status)
    property string live: ""
    property string requestSource: ""
    property string requestModel: ""
    property string query: ""
    property string date: ""
    property var dates: []
    property int token: 0
    property bool more: false
    property bool paging: false
    readonly property ListModel messages: ListModel {}
    signal sentWhileFiltered()
    signal pageReady(bool older)
    signal changed()
    signal opened()
    signal cleared()
    property string mood: ""
    readonly property string reaction: !persona.reactions || masked ? "Idle"
        : busy ? (live ? "Responding" : "Thinking") : mood || (view === "quick" || full ? "Listening" : "Idle")
    function react(state: string): void {
        mood = state;
        relax.restart();
    }
    Timer { id: relax; interval: 2400; onTriggered: chat.mood = "" }

    onMaskedChanged: if (masked) close()
    onQuickBlockedChanged: if (quickBlocked && floating) close()
    onOnDesktopChanged: if (!onDesktop && floating) close()
    onSaveChanged: if (worker.running && available) {
        flush();
        reopen();
    }
    onProblemChanged: if (problem && busy) stop()
    onViewChanged: {
        if (view !== "quick") invitation = null;
        flush();
        if (view) ensure();
        if (view === "history") {
            query = date = "";
            if (loaded) page(false);
        } else {
            token++;
            messages.clear();
            paging = more = false;
        }
    }
    function show(kind: string): void {
        if (masked || (kind !== "history" && (!onDesktop || quickBlocked))) return;
        view = kind;
        opened();
    }
    function close(): void { view = ""; }
    function toggle(kind: string): void {
        if (view === kind) close();
        else show(kind);
    }
    function settings(integration: bool, wardrobe = false): void {
        close();
        link.openSettingField(integration ? 28 : 30, integration ? Tr.t("common.artificialIntelligence")
            : wardrobe ? Tr.t("naomiMenu.wardrobe") : Tr.t("common.aiChat"), -1);
    }
    function configure(): void {
        settings(!!persona.enabled && persona.integration === "system");
    }
    function hide(seconds: int): void {
        close();
        const midnight = new Date();
        midnight.setHours(24, 0, 0, 0);
        const until = seconds < 0 ? -1 : Math.floor((seconds ? Date.now() + seconds * 1000 : midnight.getTime()) / 1000);
        link.setOption("naomi_hidden_until", until);
    }
    function restore(): void { link.setOption("naomi_hidden_until", 0); }
    function ensure(): void {
        if (available && !worker.running) {
            error = "";
            worker.running = true;
        }
    }
    function write(job: var): void {
        if (worker.running) worker.write(JSON.stringify(job) + "\n");
    }
    function reopen(): void {
        loaded = false;
        latest = [];
        messages.clear();
        token++;
        draft = "";
        persist.stop();
        write({op:"open", save});
    }
    function edit(value: string): void {
        draft = value;
        persist.restart();
    }
    function flush(): void {
        if (persist.running && loaded) {
            persist.stop();
            write({op:"draft", text:draft});
        }
    }
    function send(retry = false): void {
        if (masked || !loaded || busy || problem || (retry ? !retryable : !draft.trim())) return;
        flush();
        error = "";
        busy = true;
        requestSource = ai.identity;
        requestModel = ai.modelId;
        live = "";
        write({op:retry ? "retry" : "send", text:draft, ai:ai.options, persona});
    }
    function stop(): void { if (busy) write({op:"stop"}); }
    function clear(): void {
        if (!loaded || busy) return;
        persist.stop();
        write({op:"clear"});
    }
    function page(older: bool): void {
        if (view !== "history" || !loaded || (older && (!more || paging))) return;
        paging = true;
        write({op:"page", query, date, before:older && messages.count ? messages.get(0).id : 0,
            token:++token});
        expanding = older;
    }
    property bool expanding: false
    function receive(item: var): void {
        switch (item.event) {
        case "opened":
            loaded = true;
            latest = item.rows;
            draft = item.draft;
            defaultPrompt = item.prompt;
            if (full) page(false);
            break;
        case "page":
            if (token !== item.token) return;
            paging = false;
            more = item.more;
            dates = item.dates;
            if (!expanding) messages.clear();
            if (item.rows.length) messages.insert(0, item.rows);
            pageReady(expanding);
            break;
        case "started": {
            const pair = item.retry ? [item.message] : [item.user, item.message];
            const day = Qt.formatDate(new Date(item.message.time), "yyyy-MM-dd");
            if (full && !dates.includes(day)) dates = [day].concat(dates);
            if (item.retry) latest = latest.slice(0, -1);
            else if (draft === item.user.text) draft = "";
            latest = latest.concat(pair).slice(-10);
            if (full && (query || date)) sentWhileFiltered();
            else if (full) {
                if (item.retry && messages.count) messages.remove(messages.count - 1);
                messages.append(pair);
                changed();
            }
            break;
        }
        case "delta":
            live += item.text;
            changed();
            break;
        case "finished": {
            const row = item.message;
            latest = latest.slice(0, -1).concat([row]);
            if (view === "history") {
                if (query || date) page(false);
                else if (messages.count && messages.get(messages.count - 1).id === row.id)
                    messages.set(messages.count - 1, row);
            }
            busy = false;
            live = "";
            const sameModel = ai.identity === requestSource && ai.modelId === requestModel;
            if (row.status === "error") {
                if (sameModel) ai.status = row.error;
                react("Error");
            }
            else if (row.status === "ok") {
                if (sameModel) ai.status = Tr.t("naomiChat.replyModels");
                react(/[😢😔]/u.test(row.text) ? "Sad" : /[😮🤯]/u.test(row.text) ? "Surprised"
                    : /[😊😄❤🌙]/u.test(row.text) ? "Happy" : "");
            }
            changed();
            break;
        }
        case "cleared":
            latest = [];
            messages.clear();
            draft = query = date = "";
            dates = [];
            more = false;
            cleared();
            break;
        case "error":
            busy = false;
            error = item.error;
            break;
        }
    }
    Timer { id: persist; interval: 250; onTriggered: chat.write({op:"draft", text:chat.draft}) }
    Timer {
        // Keep a non-persistent session alive while it owns unsaved history.
        running: chat.loaded && chat.save && !chat.busy && !chat.view && !chat.inSettings
        interval: 20000
        onTriggered: worker.running = false
    }
    property bool inSettings: false
    Process {
        id: worker
        command: ["python3", "-I", decodeURIComponent(Qt.resolvedUrl("naomi_chat.py").toString().slice(7))]
        stdinEnabled: true
        onStarted: chat.reopen()
        stdout: SplitParser {
            onRead: line => {
                try { chat.receive(JSON.parse(line)); }
                catch (_) { chat.error = Tr.t("naomiChat.errorChat"); }
            }
        }
        stderr: StdioCollector {}
        onExited: code => {
            chat.loaded = chat.busy = false;
            if (chat.view && !chat.error) chat.error = Tr.t("naomiChat.failedStartChat");
            if (chat.save) {
                chat.latest = [];
                chat.draft = "";
            }
        }
    }
    IpcHandler {
        target: "naomi"
        function quick(): void { chat.show("quick"); }
        function menu(): void { chat.show("menu"); }
        function history(): void { chat.show("history"); }
        function close(): void { chat.close(); }
        function restore(): void { chat.restore(); }
        function status(): string {
            return JSON.stringify({visible:chat.onDesktop, view:chat.view, busy:!chat.masked && chat.busy});
        }
    }
}
