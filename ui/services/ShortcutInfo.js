.pragma library
.import "../i18n/Tr.js" as Tr

function chord(key, modifier) {
    return key.replace(/\bMod\b/gi, modifier || "Super");
}

function matches(entries, query, modifier) {
    const words = query.trim().toLowerCase().split(/\s+/);
    if (!words[0]) return entries;
    return entries.filter(entry => {
        const line = [entry.key, chord(entry.key, modifier), entry.action, title(entry.action), keyLabels(entry.key, modifier).join(" "), group(entry.action), entry.label ?? ""].join(" ").toLowerCase();
        return words.every(word => line.includes(word));
    });
}

function title(action) {
    const name = action.split(/\s+/)[0];
    const arg = action.slice(name.length).trim().replace(/^"|"$/g,"");
    if (name === "release" && action.includes("hoshira-magnifier")) return Tr.t("shortcutInfo.magnifierAlt");
    if (action.includes('/alt-tab"')) return action.includes('"previous"') ? Tr.t("common.previousWindow") : Tr.t("common.nextWindow");
    const program = app(action);
    if (program) return Tr.t("common.openPrefix") + program.id;
    const names = {
        "close-window": Tr.t("common.closeWindow"), "toggle-overview": Tr.t("common.overviewWorkspaces"),
        "focus-column-left": Tr.t("shortcutInfo.focusColumnLeft"), "focus-column-right": Tr.t("shortcutInfo.focusColumnRight"),
        "focus-window-up": Tr.t("shortcutInfo.focusWindowUp"), "focus-window-down": Tr.t("shortcutInfo.focusWindowDown"),
        "move-column-left": Tr.t("common.moveColumnLeft"), "move-column-right": Tr.t("common.moveColumnRight"),
        "move-window-up": Tr.t("shortcutInfo.moveWindowUp"), "move-window-down": Tr.t("shortcutInfo.moveWindowDown"),
        "focus-monitor-left": Tr.t("shortcutInfo.focusMonitorLeft"), "focus-monitor-right": Tr.t("shortcutInfo.focusMonitorRight"),
        "focus-workspace": Tr.t("shortcutInfo.focusWorkspace") + arg, "move-column-to-workspace": Tr.t("shortcutInfo.moveColumnToWorkspace") + arg,
        "focus-workspace-down": Tr.t("common.focusWorkspaceDown"), "focus-workspace-up": Tr.t("common.focusWorkspaceUp"),
        "focus-workspace-previous": Tr.t("shortcutInfo.focusWorkspacePrevious"),
        "expand-column-to-available-width": Tr.t("shortcutInfo.expandColumnToAvailableWidth"), "center-column": Tr.t("common.centerColumn"),
        "toggle-window-floating": Tr.t("common.toggleWindowFloating"), "fullscreen-window": Tr.t("common.fullScreen"),
        "set-column-width": Tr.t("shortcutInfo.setColumnWidth") + (arg ?? "").replace(/"/g, ""),
        "toggle-keyboard-shortcuts-inhibit": Tr.t("shortcutInfo.toggleKeyboardShortcutsInhibit"),
        "quit": Tr.t("common.quit"), "power-off-monitors": Tr.t("common.powerOffMonitors")
    };
    if (name === "spawn" || name === "spawn-sh") {
        const command = action.replace(/["']/g, "").replace(/\s+/g, " ").trim();
        if (/(^|[ /])hoshira desktop record$/.test(command)) return Tr.t("shortcutInfo.recordingAreaScreen");
        if (/(^|[ /])hoshira desktop (capture|screenshot)$/.test(command)) return Tr.t("common.screenshotAreaScreen");
        if (/(^|[ /])hoshira desktop clipboard$/.test(command)) return Tr.t("common.clipboard");
        if (/(^|[ /])hoshira assistant toggle$/.test(command)) return Tr.t("common.toggleOpenCode");
        if (action.includes('"launcher" "toggle"'))
            return Tr.t("common.openLauncher");
        if (action.includes('"media"'))
            return action.includes('"next"') ? Tr.t("common.nextTrack") : action.includes('"previous"') ? Tr.t("common.previousTrack") : Tr.t("common.playPause");
        if (action.includes('"brightness"'))
            return action.includes('"up"') ? Tr.t("common.increaseBrightness") : Tr.t("common.decreaseBrightness");
        if (action.includes('"wpctl"')) {
            if (action.includes('"set-mute"'))
                return action.includes("_SOURCE@") ? Tr.t("shortcutInfo.toggleMicrophone") : Tr.t("shortcutInfo.toggleSound");
            if (action.includes('"set-volume"'))
                return action.includes("%+") ? Tr.t("common.louder") : Tr.t("common.quieter");
        }
        return Tr.t("common.launchPrefix") + (arg.split(/\s+/)[0] ?? "").replace(/"/g, "").split("/").pop();
    }
    return names[name] ?? action;
}

function keyLabels(key, modifier) {
    const labels = {return:"Enter",left:"←",right:"→",up:"↑",down:"↓",minus:"−",equal:"=",grave:"\x60",
        wheelscrolldown:Tr.t("shortcutInfo.wheelscrolldown"),wheelscrollup:Tr.t("shortcutInfo.wheelscrollup"),xf86audioraisevolume:Tr.t("shortcutInfo.xf86audioraisevolume"),
        xf86audiolowervolume:Tr.t("shortcutInfo.xf86audiolowervolume"),xf86audiomute:Tr.t("common.sound"),xf86audiomicmute:Tr.t("common.microphone"),
        xf86audioplay:Tr.t("shortcutInfo.xf86audioplay"),xf86audionext:Tr.t("common.nextTrack"),xf86audioprev:Tr.t("shortcutInfo.xf86audioprev"),
        xf86monbrightnessup:Tr.t("shortcutInfo.xf86monbrightnessup"),xf86monbrightnessdown:Tr.t("shortcutInfo.xf86monbrightnessdown")};
    return chord(key, modifier).split("+").map(k => labels[k.toLowerCase()] ?? k);
}

function app(action) {
    if (!/^spawn\s+("[^"]+"\s*)+$/.test(action)) return null;
    const args = action.match(/"[^"]+"/g).map(s => s.slice(1,-1));
    if (args.some(arg => arg.includes("\\"))) return null;
    if (args[0].split("/").pop() === "hoshira" && args[1] === "open-app" && args[2]) {
        let focus = false, workspace = "";
        for (let i=3;i<args.length;i++) {
            if (args[i] === "--focus") focus = true;
            else if (args[i] === "--workspace" && args[i+1]) workspace = args[++i];
            else return null;
        }
        return {id:args[2],focus,workspace};
    }
    if (args.length === 2 && args[0] === "gtk-launch")
        return {id:args[1].replace(/\.desktop$/,""),focus:false,workspace:""};
    if (args.length === 1) return {id:args[0].split("/").pop(),direct:true,focus:false,workspace:""};
    return null;
}

function spawn(args) {
    return "spawn " + args.map(a => JSON.stringify(a)).join(" ");
}

function applicationCommand(executable, id, focus, workspace) {
    if (!id) return "";
    const args = [executable,"open-app",id];
    if (focus) args.push("--focus");
    if (workspace) args.push("--workspace",workspace);
    return spawn(args);
}

function group(action) {
    if (app(action)) return Tr.t("common.programs");
    if (/workspace/.test(action.split(" ")[0])) return Tr.t("common.workspaces");
    if (/^focus-monitor|\"brightness\"/.test(action)) return Tr.t("common.monitors");
    if (/"(media|wpctl)"/.test(action)) return Tr.t("common.soundMusic");
    if (/^spawn/.test(action)) return title(action).startsWith(Tr.t("common.launchPrefix")) ? Tr.t("common.commands") : "Hoshira";
    if (/^(release|quit|power-|toggle-keyboard)/.test(action)) return Tr.t("common.system");
    return title(action) === action ? Tr.t("common.commands") : Tr.t("common.windows");
}

function options(value) {
    return (value || "").replace("repeat=false",Tr.t("shortcutInfo.without")).replace("allow-when-locked=true",Tr.t("shortcutInfo.worksWhileLocked"))
        .replace("allow-inhibiting=false",Tr.t("shortcutInfo.always")).replace(/cooldown-ms=(\d+)/,Tr.t("shortcutInfo.interval1Ms"))
        .replace("hotkey-overlay-title=null",Tr.t("shortcutInfo.hiddenInHints"));
}

function catalog(entries, cli, shell, spaces) {
    const commands = ["close-window","toggle-overview","fullscreen-window","toggle-window-floating",
        "expand-column-to-available-width","center-column",'set-column-width "-10%"','set-column-width "+10%"',
        "focus-column-left","focus-column-right","focus-window-up","focus-window-down",
        "move-column-left","move-column-right","move-window-up","move-window-down",
        "focus-monitor-left","focus-monitor-right","focus-workspace-down","focus-workspace-up","focus-workspace-previous",
        "toggle-keyboard-shortcuts-inhibit","power-off-monitors","quit"];
    for (const desk of [1,2,3,4,5,6,7,8,9,...spaces.map(s => s.name).filter(Boolean)]) {
        for (const verb of ["focus-workspace","move-column-to-workspace"]) commands.push(verb+" "+JSON.stringify(desk));
    }
    for (const pair of ["assistant toggle","desktop clipboard","desktop screenshot","desktop record","brightness up","brightness down"])
        commands.push(spawn([cli,...pair.split(" ")]));
    for (const pair of ["launcher toggle","media toggle","media next","media previous"])
        commands.push(spawn(["quickshell","ipc","-p",shell,"call",...pair.split(" ")]));
    for (const op of ["set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+","set-volume @DEFAULT_AUDIO_SINK@ 5%-",
                     "set-mute @DEFAULT_AUDIO_SINK@ toggle","set-mute @DEFAULT_AUDIO_SOURCE@ toggle"])
        commands.push(spawn(["wpctl",...op.split(" ")]));
    const unique = new Map();
    for (const action of commands) unique.set(title(action),action);
    // Keep the installed executable, IPC config path and custom volume steps.
    for (const row of entries) {
        const name = title(row.action);
        if (!row.readonly && unique.has(name)) unique.set(name,row.action);
    }
    return Array.from(unique, ([name,action]) => ({name,action,group:group(action)}));
}

function symbol(action) {
    if (action.includes('"clipboard"')) return "clipboard";
    if (action.includes('"assistant"')) return "code";
    if (action.includes('"record"')) return "record";
    if (action.includes('"screenshot"')) return "capture";
    if (action.includes('"launcher"')) return "search";
    if (action.includes('"brightness"')) return "brightness";
    if (action.includes('"media"')) return "music";
    if (action.includes("_SOURCE@")) return "mic";
    return "";
}
