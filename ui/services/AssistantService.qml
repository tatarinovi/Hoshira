pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import Quickshell
import Quickshell.Io

// One session per shell. The island and its delegates may disappear at any time.
Scope {
    id: service
    required property var launcher
    required property string executable
    property string output: ""
    property string draft: ""
    property string directory: ""
    property string sessionId: ""
    property string resumeId: ""
    property var submission: null
    property string modelId: ""
    readonly property string defaultModel: launcher.link.preferences?.opencode_model ?? ""
    readonly property bool showActivity: launcher.link.preferences?.opencode_activity ?? true
    property string modeId: ""
    property var models: []
    readonly property bool supportsPins: !!launcher.link.preferences?.pinned_sessions && !!launcher.link.preferences?.pinned_models
    readonly property var pinnedModels: launcher.link.preferences?.pinned_models ?? []
    readonly property var recentModels: launcher.link.preferences?.recent_models ?? []
    function togglePin(id: string): void {
        if (!models.some(m => m.id === id)) return;
        const pinned = pinnedModels.includes(id);
        if (!pinned && pinnedModels.length >= 64) {
            error = Tr.t("assistantService.modelPinLimit");
            return;
        }
        launcher.link.setOption("pinned_models",pinned ? pinnedModels.filter(v => v !== id) : [id,...pinnedModels]);
    }
    function rememberModel(id: string): void {
        if (supportsPins && id && recentModels[0] !== id)
            launcher.link.setOption("recent_models",[id,...recentModels.filter(v => v !== id)].slice(0,8));
    }
    property var modes: []
    property var sessions: []
    property bool canDelete: false
    readonly property var pinnedSessions: launcher.link.preferences?.pinned_sessions ?? []
    function toggleSessionPin(id: string): void {
        const remove = pinnedSessions.includes(id);
        if (!remove && pinnedSessions.length >= 64) {
            error = Tr.t("assistantService.chatPinLimit");
            return;
        }
        launcher.link.setOption("pinned_sessions",remove ? pinnedSessions.filter(v => v !== id) : [id,...pinnedSessions]);
    }
    property var permissions: []
    property bool hasHistory: false
    property bool answering: false
    property bool stopping: false
    property string pending: ""
    property string error: ""
    readonly property bool connected: bridge.running && !!sessionId
    // The compact island only needs these states, never the permission payload.
    readonly property bool needsDecision: connected && !output && !stopping && permissions.length > 0
    readonly property bool generating: connected && !output && !stopping && answering && !needsDecision
    function returnTo(screen: string): void {
        if ((!needsDecision && !generating) || !outputs.some(o => o.name === screen)) return;
        launcher.close();
        output = screen;
    }
    readonly property bool running: bridge.running
    readonly property bool idle: connected && !pending && !answering && !terminal.pending && !terminal.running
    readonly property ListModel messages: ListModel {}
    readonly property var outputs: launcher.outputs
    signal changed()
    signal menuRequested(string kind)
    property var inputHistory: []
    property var remoteCommands: []
    readonly property var localCommands: [
        {name:"models", description:Tr.t("assistantService.chooseModel"), menu:"model"},
        {name:"modes", description:Tr.t("assistantService.choose"), menu:"mode"},
        {name:"sessions", description:Tr.t("assistantService.openChat"), menu:"history"},
        {name:"project", description:Tr.t("assistantService.chooseCatalogProject"), menu:"project"},
        {name:"new", description:Tr.t("assistantService.startNewChat")},
        {name:"clear", description:Tr.t("assistantService.clearScreenStartNewChat")},
        {name:"help", description:Tr.t("assistantService.showCommandsKeys")},
        {name:"exit", description:Tr.t("assistantService.collapse")}
    ]
    readonly property var commands: localCommands.filter(c => c.name !== "sessions" || hasHistory)
        .concat(remoteCommands.filter(c => !localCommands.some(l => l.name === c.name)))
    readonly property AssistantContext context: AssistantContext {
        executable: service.executable
        directory: service.directory
        modes: service.modes
        onFailed: message => service.error = message
        onChooseMode: id => service.change({command:"mode",id:id})
    }
    readonly property AssistantShell terminal: AssistantShell {
        executable: service.executable
        onStarted: command => {
            service.remember("!" + command);
            service.append("user","!" + command);
            service.draft = "";
        }
        onFinished: (text, success) => service.append("local", text, "", success ? "completed" : "failed")
    }
    function remember(value: string): void {
        if (value && inputHistory[inputHistory.length-1] !== value)
            inputHistory = inputHistory.slice(-99).concat([value]);
    }
    function nextMode(): void {
        if (!idle || modes.length < 2) return;
        const index = modes.findIndex(row => row.id === modeId);
        change({command:"mode",id:modes[(index+1)%modes.length].id});
    }
    function local(command: var): void {
        remember(draft);
        draft = "";
        if (command.menu) menuRequested(command.menu);
        else if (command.name === "exit") close();
        else if (command.name === "help")
            append("local", Tr.t("assistantService.tabChangeHistoryEscCancel") +
                commands.map(c => "/" + c.name + "   " + c.description).join("\n"));
        else change({command:"new", directory:directory});
    }
    IpcHandler {
        target: "assistant"
        function toggle(): void { service.toggle(); }
        function current(): string { return service.output; }
        function busy(): bool { return service.answering || service.terminal.running || !!service.permissions.length; }
        function close(): void { service.close(); }
    }
    function close(): void { output = ""; }
    function toggle(): void {
        if (output || !outputs.length) {
            close();
            return;
        }
        launcher.close();
        const active = launcher.link.desktop?.workspaces?.find(w=>w.focused)?.output;
        output = outputs.find(s=>s.name === active)?.name ?? outputs[0].name;
        start();
    }
    onOutputsChanged: if (!outputs.some(o=>o.name===output)) close()
    Connections {
        target: service.launcher
        function onOutputChanged(): void { if (service.launcher.output) service.close(); }
    }

    function startFresh(): void {
        resumeId = "";
        start();
    }
    function start(): void {
        if (bridge.running) return;
        if (!executable) {
            error = Tr.t("assistantService.noConnectionCoreHoshira");
            return;
        }
        pending = resumeId ? "load" : "start";
        error = "";
        bridge.command = resumeId ? [executable,"assistant","resume"] : [executable,"assistant"];
        bridge.running = true;
    }
    function write(request: var): void {
        error = "";
        bridge.write(JSON.stringify(request)+"\n");
    }
    function change(request: var): void {
        if (!idle) return;
        pending = request.command;
        if (pending === "history") sessions = [];
        write(request);
    }
    function prompt(): void {
        const text = draft.trim();
        const files = context.attachments;
        if (!idle || context.pasting || (!text && !files.length)) return;
        if (draft.length > 524288) { error = Tr.t("assistantService.tooFile"); return; }
        error = "";
        if (text.startsWith("!")) {
            if (files.length) error = Tr.t("assistantService.removeLocalAttachments");
            else if (!text.slice(1).trim()) error = Tr.t("assistantService.enterCommand");
            else terminal.request(draft.replace(/^\s+/,"").slice(1),directory);
            return;
        }
        if (/^\/[^/\s]*(?:\s|$)/.test(text)) {
            const name = text.slice(1).split(/\s/)[0];
            const command = commands.find(c => c.name === name);
            if (!command) {
                error = Tr.t("assistantService.unknownCommandListAvailableHelp");
                return;
            }
            if (localCommands.includes(command)) {
                if (text !== "/" + name || files.length) error = Tr.t("assistantService.command");
                else local(command);
                return;
            }
        }
        answering = true;
        remember(draft);
        const summary = files.map(f => f.kind === "image" ? Tr.t("assistantService.image") : f.name)
            .filter(name => !draft.includes("@" + name)).join(" · ");
        append("user",[draft,summary].filter(Boolean).join("\n"));
        submission = {text:draft,files:files};
        write({command:"prompt",text:draft,attachments:files});
        context.clear();
        draft = "";
    }
    function cancel(): void {
        if (!answering || stopping) return;
        stopping = true;
        write({command:"cancel"});
    }
    function decide(id: string, option: string): void {
        if (!permissions.some(p=>p.id === id)) return;
        write({command:"permission",id:id,option:option});
        permissions = permissions.filter(p=>p.id !== id);
    }
    function append(role: string, body: string, key = "", state = ""): void {
        const last = messages.count-1;
        if (role === "assistant" && last >= 0 && messages.get(last).role === role)
            messages.setProperty(last,"body",messages.get(last).body + body);
        else messages.append({role:role,body:body,key:key,phase:state,steps:[],expanded:false});
        changed();
    }
    // Keep consecutive calls together. Late events update their original group.
    function action(data: var): void {
        let group = messages.count-1;
        let index = -1;
        for (let i=group; data.id && i>=0; --i) {
            const row = messages.get(i);
            if (row.role === "user") break;
            if (row.role !== "action") continue;
            for (let j=row.steps.count-1;j>=0;--j) {
                if (row.steps.get(j).callId === data.id) {
                    group=i;
                    index=j;
                    break;
                }
            }
            if (index>=0) break;
        }
        if (group<0 || messages.get(group).role !== "action") {
            messages.append({role:"action",body:"",key:"",phase:"",steps:[],expanded:false});
            group=messages.count-1;
        }
        const steps=messages.get(group).steps;
        if (index<0) {
            index=steps.count;
            steps.append({callId:data.id || "",title:"",kind:"",detail:"",status:"pending",opened:false});
        }
        const oldDetail = steps.get(index).detail;
        if (data.detail && oldDetail && data.detail !== oldDetail)
            data.detail = Array.from(new Set((oldDetail+" · "+data.detail).split(" · "))).slice(-6).join(" · ");
        for (const field of ["title","kind","detail","status"])
            if (data[field]) steps.setProperty(index,field,data[field]);
        let phase="completed";
        for (let i=0;i<steps.count;++i) {
            const status=steps.get(i).status;
            if (status==="failed") { phase="failed"; break; }
            if (status!=="completed") phase="in_progress";
        }
        messages.setProperty(group,"phase",phase);
        changed();
    }
    function configure(data: var): void {
        models = data.models ?? models;
        modes = data.modes ?? modes;
        modelId = data.model ?? modelId;
        modeId = data.mode ?? modeId;
    }
    function finish(failed = false): void {
        flushText();
        for (let i=messages.count-1;i>=0;--i) {
            const row=messages.get(i);
            if (row.role==="user") break;
            if (row.role!=="action") continue;
            for (let j=0;j<row.steps.count;++j) {
                const status=row.steps.get(j).status;
                if (status!=="pending" && status!=="in_progress") continue;
                const finalState=failed ? "failed" : stopping ? "cancelled" : "unknown";
                row.steps.setProperty(j,"status",finalState);
                if (row.phase!=="failed") messages.setProperty(i,"phase",finalState);
            }
        }
        if (failed && submission && !draft && !context.attachments.length) {
            draft = submission.text;
            context.attachments = submission.files;
        }
        submission = null;
        answering = false;
        stopping = false;
        permissions = [];
    }
    // A load replays messages before 'ready'. Keep the old transcript on failure.
    property var replay: []
    // Parse Markdown once per batch while streaming. Preserve event ordering.
    property string chunks: ""
    onOutputChanged: if (output && chunks) flushText()
    Timer { id: batch; interval: service.output ? 32 : 160; onTriggered: service.flushText() }
    function flushText(): void {
        batch.stop();
        if (chunks) append("assistant",chunks);
        chunks = "";
    }
    function receive(data: var): void {
        if (pending === "load" && ["user","text","action"].includes(data.event)) {
            replay.push(data);
            return;
        }
        if (data.event === "text") {
            chunks += data.text || "";
            if (!batch.running) batch.start();
            return;
        }
        flushText();
        switch (data.event) {
        case "ready": {
            const fresh = pending === "new" || pending === "start";
            messages.clear();
            remoteCommands = [];
            if (!resumeId) context.clear();
            resumeId = "";
            inputHistory = [];
            sessionId = data.id;
            directory = data.directory || "";
            hasHistory = !!data.history;
            canDelete = !!data.canDelete;
            configure(data);
            pending = "";
            for (const record of replay) receive(record);
            flushText();
            replay = [];
            if (fresh && defaultModel && defaultModel !== modelId
                    && models.some(row => row.id === defaultModel))
                change({command:"model", id:defaultModel});
            changed();
            break;
        }
        case "commands": remoteCommands = data.commands ?? []; break;
        case "config":
            configure(data);
            if (pending === "model") rememberModel(modelId);
            if (pending === "mode" || pending === "model") pending = "";
            break;
        case "deleted":
            sessions = sessions.filter(row => row.id !== data.id);
            if (pinnedSessions.includes(data.id)) toggleSessionPin(data.id);
            pending = "";
            if (data.current) {
                messages.clear();
                inputHistory = [];
                remoteCommands = [];
                sessionId = "";
                pending = "new";
                write({command:"new",directory:directory});
            }
            break;
        case "history":
            sessions = data.sessions ?? [];
            pending = "";
            break;
        case "user": remember(data.text); append("user",data.text); break;
        case "action": action(data); break;
        case "permission": permissions = permissions.concat([data]); break;
        case "done":
            if (data.reason === "end_turn") rememberModel(modelId);
            finish();
            break;
        case "error":
            error = data.message || Tr.t("assistantService.errorOpencode");
            if (data.command === "prompt" || data.command === "cancel") finish(true);
            if (!sessionId) bridge.running = false;
            if (data.command === pending || !data.command || pending === "start") pending = "";
            replay = [];
            break;
        }
    }
    Process {
        id: bridge
        stdinEnabled: true
        onStarted: if (service.resumeId)
            service.write({command:"load",id:service.resumeId,directory:service.directory})
        stdout: SplitParser {
            onRead: line => {
                try { service.receive(JSON.parse(line)); }
                catch (_) { service.error = Tr.t("assistantService.failedReadReplyOpencode"); }
            }
        }
        onExited: {
            service.finish(true);
            if (service.sessionId && service.hasHistory) service.resumeId = service.sessionId;
            service.sessionId = "";
            service.pending = "";
            service.replay = [];
            if (!service.error) service.error = Tr.t("assistantService.opencode");
        }
    }
}
