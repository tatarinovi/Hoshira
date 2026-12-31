.pragma library
.import "../i18n/Tr.js" as Tr

// Umbriel передаёт остаток spawn оболочке. Аргументы из DesktopEntries и пути
// экранируем по отдельности. Текст пользовательской команды оставляем как есть.
function quote(value) {
    return /^[a-zA-Z0-9_./+-]+$/.test(value) ? value : "'" + value.replace(/'/g, "'\\''") + "'";
}

function application(executable, id, focus) {
    return id ? "spawn " + quote(executable) + " open-app " + quote(id) + (focus ? " --focus" : "") : "";
}

function catalog(executable, home, shell) {
    const items = [];
    function group(name, icon, actions) {
        for (const [action, title] of Object.entries(actions))
            items.push({action, name: title, group: name, icon});
    }
    const cli = "spawn " + quote(executable) + " ";
    const ipc = "spawn " + quote(home + "/.local/lib/hoshira/quickshell") + " ipc -p " + quote(shell) + " call ";
    group("Hoshira", "modules", {
        [ipc + "launcher toggle"]: Tr.t("common.openLauncher"),
        [cli + "desktop clipboard"]: Tr.t("umbrielShortcutInfo.openClipboardClipboard"),
        [cli + "desktop widgets"]: Tr.t("umbrielShortcutInfo.configureWidgets"),
        [cli + "magnifier tap"]: Tr.t("umbrielShortcutInfo.magnifierPress"),
        [cli + "magnifier toggle"]: Tr.t("umbrielShortcutInfo.toggle"),
        [cli + "settings"]: Tr.t("common.openSettingsHoshira"),
        [cli + "lock"]: Tr.t("umbrielShortcutInfo.session"),
        [cli + "assistant toggle"]: Tr.t("common.toggleOpenCode"),
        [cli + "brightness up"]: Tr.t("common.increaseBrightness"),
        [cli + "brightness down"]: Tr.t("common.decreaseBrightness"),
        [ipc + "media toggle"]: Tr.t("common.playPause"),
        [ipc + "media previous"]: Tr.t("common.previousTrack"),
        [ipc + "media next"]: Tr.t("common.nextTrack"),
        "spawn wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+": Tr.t("common.louder"),
        "spawn wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-": Tr.t("common.quieter"),
        "spawn wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle": Tr.t("umbrielShortcutInfo.enablePoweroffSound"),
        "spawn wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle": Tr.t("umbrielShortcutInfo.enablePoweroffMicrophone")
    });
    group(Tr.t("common.windows"), "window", {
        "window-close": Tr.t("common.closeWindow"),
        "window-minimize": Tr.t("umbrielShortcutInfo.windowMinimize"),
        "window-restore-minimized": Tr.t("umbrielShortcutInfo.windowRestoreMinimized"),
        "window-toggle-fullscreen": Tr.t("common.fullscreenMode"),
        "window-toggle-maximize": Tr.t("umbrielShortcutInfo.windowToggleMaximize"),
        "window-toggle-maximize-to-edges": Tr.t("umbrielShortcutInfo.windowToggleMaximizeToEdges"),
        "window-toggle-windowed-fullscreen": Tr.t("umbriel.windowedFullscreen"),
        "window-toggle-pinned": Tr.t("umbrielShortcutInfo.windowTogglePinned"),
        "window-toggle-floating": Tr.t("common.floatingMode"),
        "window-focus-switch-floating": Tr.t("umbrielShortcutInfo.windowFocusSwitchFloating"),
        "window-focus-next": Tr.t("common.nextWindow"),
        "window-focus-previous": Tr.t("common.previousWindow"),
        "window-focus-last": Tr.t("umbrielShortcutInfo.windowFocusLast"),
        "window-center": Tr.t("umbrielShortcutInfo.windowCenter"),
        "column-center": Tr.t("common.centerColumn"),
        "column-toggle-tabbed": Tr.t("umbrielShortcutInfo.columnToggleTabbed"),
        "column-focus-tab-next": Tr.t("umbrielShortcutInfo.columnFocusTabNext"),
        "column-focus-tab-previous": Tr.t("umbrielShortcutInfo.columnFocusTabPrevious"),
        "window-cycle-primary-extent": Tr.t("umbrielShortcutInfo.windowCyclePrimaryExtent"),
        "window-cycle-primary-extent-back": Tr.t("umbrielShortcutInfo.windowCyclePrimaryExtentBack"),
        "window-modify-primary-extent +0.02": Tr.t("umbrielShortcutInfo.primarySize2"),
        "window-modify-primary-extent -0.02": Tr.t("umbrielShortcutInfo.primarySize22"),
        "window-modify-secondary-extent +0.02": Tr.t("umbrielShortcutInfo.size2"),
        "window-modify-secondary-extent -0.02": Tr.t("umbrielShortcutInfo.size22"),
        "window-consume-left": Tr.t("umbrielShortcutInfo.windowConsumeLeft"),
        "window-consume-right": Tr.t("umbrielShortcutInfo.windowConsumeRight"),
        "window-consume-from-left": Tr.t("umbrielShortcutInfo.windowConsumeFromLeft"),
        "window-consume-from-right": Tr.t("umbrielShortcutInfo.windowConsumeFromRight"),
        "column-move-left": Tr.t("common.moveColumnLeft"),
        "column-move-right": Tr.t("common.moveColumnRight"),
        "layout-toggle-split": Tr.t("umbrielShortcutInfo.layoutToggleSplit"),
        "scratchpad-toggle": Tr.t("umbrielShortcutInfo.scratchpadToggle"),
        "scratchpad-focus-next": Tr.t("umbrielShortcutInfo.scratchpadFocusNext"),
        "window-move-to-scratchpad": Tr.t("umbrielShortcutInfo.windowMoveToScratchpad"),
        "window-restore-from-scratchpad": Tr.t("umbrielShortcutInfo.windowRestoreFromScratchpad")
    });
    for (const [dir, where, to] of [["left",Tr.t("umbrielShortcutInfo.onLeft"),Tr.t("umbrielShortcutInfo.leftward")],["right",Tr.t("umbrielShortcutInfo.onRight"),Tr.t("umbrielShortcutInfo.rightward")],
                                    ["up",Tr.t("umbrielShortcutInfo.up"),Tr.t("umbrielShortcutInfo.upward")],["down",Tr.t("umbrielShortcutInfo.below"),Tr.t("umbrielShortcutInfo.downward")]]) {
        group(Tr.t("common.windows"), "window", {
            ["window-focus-" + dir]: Tr.t("umbrielShortcutInfo.chooseWindow") + where,
            ["window-move-" + dir]: Tr.t("umbrielShortcutInfo.moveWindowPrefix") + to
        });
        group(Tr.t("common.monitors"), "monitor", {
            ["output-focus-" + dir]: Tr.t("umbrielShortcutInfo.chooseMonitor") + where,
            ["window-move-to-output-" + dir]: Tr.t("umbrielShortcutInfo.windowMonitor") + where
        });
    }
    group(Tr.t("common.workspaces"), "workspace", {
        "overview-toggle": Tr.t("common.overviewWorkspaces"),
        "overview-toggle spread": Tr.t("common.overviewSpread"),
        "overview-open": Tr.t("umbrielShortcutInfo.overviewOpen"),
        "overview-close": Tr.t("umbrielShortcutInfo.overviewClose"),
        "workspace-next": Tr.t("common.focusWorkspaceDown"),
        "workspace-previous": Tr.t("common.focusWorkspaceUp"),
        "workspace-focus-last": Tr.t("umbrielShortcutInfo.workspaceFocusLast"),
        "workspace-toggle-show-desktop": Tr.t("umbrielShortcutInfo.workspaceToggleShowDesktop"),
        "window-move-to-workspace-next": Tr.t("umbrielShortcutInfo.windowMoveToWorkspaceNext"),
        "window-move-to-workspace-previous": Tr.t("umbrielShortcutInfo.windowMoveToWorkspacePrevious"),
        "workspace-set-layout toggle": Tr.t("umbrielShortcutInfo.changeWindows")
    });
    for (let i = 1; i <= 9; ++i) {
        group(Tr.t("common.workspaces"), "workspace", {
            ["workspace-switch --index " + i]: Tr.t("umbrielShortcutInfo.goDesktop") + i,
            ["window-move-to-workspace --index " + i]: Tr.t("umbrielShortcutInfo.moveWindowToWorkspace") + i
        });
    }
    group(Tr.t("common.system"), "settings", {
        "keyboard-layout-next": Tr.t("umbrielShortcutInfo.keyboardLayoutNext"),
        "cheatsheet-toggle": Tr.t("umbrielShortcutInfo.cheatsheetToggle"),
        "shortcuts-inhibit-toggle": Tr.t("umbrielShortcutInfo.shortcutsInhibitToggle"),
        "zoom-in": Tr.t("umbrielShortcutInfo.zoomIn"),
        "zoom-out": Tr.t("umbrielShortcutInfo.zoomOut"),
        "zoom-reset": Tr.t("umbrielShortcutInfo.zoomReset"),
        "dpms-off": Tr.t("common.powerOffMonitors"),
        "dpms-on": Tr.t("umbrielShortcutInfo.dpmsOn"),
        "config-reload": Tr.t("umbrielShortcutInfo.configReload"),
        "session-quit": Tr.t("common.quit"),
        "submap reset": Tr.t("umbrielShortcutInfo.mode")
    });
    return items;
}

function unpack(value) {
    return typeof value === "string" ? {action: value} : value ?? {};
}

function parseKey(key) {
    const match = /^submap\[([^\]]+)\],(.+)$/.exec(key);
    return match ? {prefix: match[1], chord: match[2]} : {prefix: "", chord: key};
}

function canonical(key, modifier) {
    const {prefix, chord} = parseKey(key);
    const aliases = {mod: modifier.toLowerCase(), logo: "super", win: "super", control: "ctrl",
        prior: "page_up", next: "page_down", kp_prior: "kp_page_up", kp_next: "kp_page_down"};
    const parts = chord.toLowerCase().split("+").map(s => aliases[s] ?? s);
    const last = parts.pop();
    return prefix + "]" + [...new Set(parts)].sort().concat(last).join("+");
}

function problem(key, release, global) {
    const {chord} = parseKey(key);
    const parts = chord.split("+");
    const last = parts.pop();
    const modifier = /^(mod|alt|ctrl|control|shift|super|win|logo)$/i;
    const wheel = /^wheel(up|down|left|right)$/i.test(last);
    const mouse = /^mouse(left|middle|right|back|forward)$/i.test(last);
    if (!last || !/^[a-zA-Z0-9_]+$/.test(last) || (parts.length && modifier.test(last))
            || parts.some(s => !modifier.test(s)))
        return Tr.t("umbrielShortcutInfo.specifyKeyUmbrielExampleMod");
    if (/^(esc|enter)$/i.test(last)) return Tr.t("umbrielShortcutInfo.escSpecifyEscapeEnterReturn");
    if (global && (mouse || wheel || modifier.test(last)))
        return Tr.t("umbrielShortcutInfo.appsNeedShortcutKeyboard");
    if ((mouse || wheel) && !parts.length)
        return Tr.t("umbrielShortcutInfo.needExampleMod");
    if (release && (wheel || modifier.test(last)))
        return Tr.t("umbrielShortcutInfo.actionAvailableKeysButtons");
    return "";
}

function describe(action, catalog) {
    const item = catalog.find(a => a.action === action);
    if (item) return item;
    const noctalia = {
        "panel-toggle launcher": Tr.t("common.openLauncher"), "volume-up": Tr.t("common.louder"), "volume-down": Tr.t("common.quieter"),
        "volume-mute": Tr.t("umbrielShortcutInfo.enablePoweroffSound"), "media toggle": Tr.t("common.playPause"),
        "media next": Tr.t("common.nextTrack"), "media previous": Tr.t("common.previousTrack"),
        "brightness-up": Tr.t("common.increaseBrightness"), "brightness-down": Tr.t("common.decreaseBrightness")
    };
    if (action.startsWith("spawn noctalia msg ") && noctalia[action.slice(19)])
        return {name: noctalia[action.slice(19)] + " · Noctalia", group: "Noctalia", icon: "modules"};
    if (/^spawn(-floating)? /.test(action)) {
        const command = action.replace(/^spawn(-floating)?\s+/, "");
        const app = command.match(/^(?:.* open-app )?([a-zA-Z0-9_.+-]+)(?: --focus)?$/);
        return {name: app ? Tr.t("common.openPrefix") + app[1] : command, group: Tr.t("common.launch"), icon: "command"};
    }
    return {name: action, group: "Umbriel", icon: "keyboard"};
}

function entries(source, modifier, catalog, applications) {
    const binds = source.get("keybinds", {});
    const result = [];
    function add(path, key, value, info, global) {
        const local = source.has(path);
        const inherited = source.inherited(path, null);
        const entry = Object.assign({}, info, {path, key, value, local, inherited, global,
            origin: !local ? Tr.t("common.include") : inherited !== null ? Tr.t("umbrielShortcutInfo.overridden") : Tr.t("umbrielShortcutInfo.local"),
            canonical: key ? canonical(key, modifier) : ""});
        result.push(entry);
    }
    for (const [key, value] of Object.entries(binds)) {
        const bind = unpack(value);
        const action = bind.action || bind.release || "";
        const app = applications.get(action);
        const info = app ? {name: Tr.t("common.openPrefix") + app.name, group: Tr.t("common.programs"), icon: "modules"}
            : describe(action, catalog);
        const name = bind.action ? info.name : Tr.t("umbrielShortcutInfo.onRelease") + info.name;
        add(["keybinds", key], key, value, Object.assign({}, info, {name}), false);
    }
    for (const [app, shortcuts] of Object.entries(source.get("global_shortcuts", {})))
        for (const [id, key] of Object.entries(shortcuts))
            add(["global_shortcuts", app, id], key, key,
                {name: app + " · " + id, icon: "modules", group: Tr.t("common.apps")}, true);

    const used = new Set();
    const conflicts = new Set();
    for (const row of result) {
        if (row.canonical && used.has(row.canonical)) conflicts.add(row.canonical);
        used.add(row.canonical);
    }
    for (const row of result) row.conflict = conflicts.has(row.canonical);
    return result.sort((a,b) => a.key.localeCompare(b.key, Tr.language, {numeric: true}));
}

function matches(row, filter, words, modifier) {
    const bind = unpack(row.value);
    if (filter === "local" && !row.local || filter === "include" && row.local
            || filter === "locked" && !bind.allow_when_locked || filter === "conflict" && !row.conflict
            || filter === "global" && !row.global
            || filter === "spawn" && ![bind.action, bind.release].some(s => /^spawn/.test(s ?? ""))) return false;
    const line = [row.key, row.key.replace(/\bmod\b/gi, modifier), row.name, row.group, row.origin,
        bind.action, bind.release, bind.submap].join(" ").toLowerCase();
    return words.every(w => line.includes(w));
}

// Таблицы из include объединяются по полям. Только строка заменяет целую
// таблицу и тем самым может убрать унаследованные release или submap.
function encode(original, inherited, action, release, submap, repeat, locked, inhibited, cooldown) {
    const bind = unpack(original);
    const base = typeof inherited === "object" && inherited ? inherited : {};
    const result = Object.assign({}, bind);
    for (const [field, value] of Object.entries({action, release, submap})) {
        if (value) result[field] = value;
        else delete result[field];
    }
    const flags = {repeat, allow_when_locked: locked, allow_when_inhibited: inhibited, cooldown_ms: cooldown};
    const defaults = {repeat: true, allow_when_locked: false, allow_when_inhibited: false, cooldown_ms: 0};
    for (const [name, value] of Object.entries(flags)) {
        if (name in bind || value !== (base[name] ?? defaults[name])) result[name] = value;
    }
    const clears = ["action", "release", "submap"].some(k => base[k] && !result[k]);
    if (clears) {
        if (action && !release && !submap && repeat && !locked && !inhibited && !cooldown)
            return action;
        return null;
    }
    return Object.keys(result).length === 1 && action && typeof original !== "object" ? action : result;
}
