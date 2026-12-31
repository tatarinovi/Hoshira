.pragma library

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
        [ipc + "launcher toggle"]: "Открыть лаунчер",
        [cli + "desktop clipboard"]: "Открыть буфер обмена",
        [cli + "desktop widgets"]: "Настроить виджеты",
        [cli + "magnifier tap"]: "Лупа · двойное нажатие",
        [cli + "magnifier toggle"]: "Переключить лупу",
        [cli + "settings"]: "Открыть настройки Hoshira",
        [cli + "lock"]: "Заблокировать сеанс",
        [cli + "assistant toggle"]: "Показать или скрыть консоль OpenCode",
        [cli + "brightness up"]: "Увеличить яркость",
        [cli + "brightness down"]: "Уменьшить яркость",
        [ipc + "media toggle"]: "Пуск или пауза",
        [ipc + "media previous"]: "Предыдущий трек",
        [ipc + "media next"]: "Следующий трек",
        "spawn wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+": "Громче",
        "spawn wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-": "Тише",
        "spawn wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle": "Включить или выключить звук",
        "spawn wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle": "Включить или выключить микрофон"
    });
    group("Окна", "window", {
        "window-close": "Закрыть окно",
        "window-minimize": "Свернуть окно",
        "window-restore-minimized": "Восстановить свёрнутое окно",
        "window-toggle-fullscreen": "Полноэкранный режим",
        "window-toggle-maximize": "Развернуть или восстановить окно",
        "window-toggle-maximize-to-edges": "Развернуть до краёв экрана",
        "window-toggle-windowed-fullscreen": "Полноэкранный режим в окне",
        "window-toggle-pinned": "Закрепить поверх других окон",
        "window-toggle-floating": "Плавающий режим",
        "window-focus-switch-floating": "Перейти между плавающими окнами и плитками",
        "window-focus-next": "Следующее окно",
        "window-focus-previous": "Предыдущее окно",
        "window-focus-last": "Последнее активное окно",
        "window-center": "Центрировать окно",
        "column-center": "Центрировать колонку",
        "column-toggle-tabbed": "Переключить режим вкладок",
        "column-focus-tab-next": "Следующая вкладка",
        "column-focus-tab-previous": "Предыдущая вкладка",
        "window-cycle-primary-extent": "Следующий размер по основной оси",
        "window-cycle-primary-extent-back": "Предыдущий размер по основной оси",
        "window-modify-primary-extent +0.02": "Увеличить основной размер на 2 %",
        "window-modify-primary-extent -0.02": "Уменьшить основной размер на 2 %",
        "window-modify-secondary-extent +0.02": "Увеличить поперечный размер на 2 %",
        "window-modify-secondary-extent -0.02": "Уменьшить поперечный размер на 2 %",
        "window-consume-left": "Добавить окно в левую колонку",
        "window-consume-right": "Добавить окно в правую колонку",
        "window-consume-from-left": "Забрать окно из левой колонки",
        "window-consume-from-right": "Забрать окно из правой колонки",
        "column-move-left": "Сдвинуть колонку влево",
        "column-move-right": "Сдвинуть колонку вправо",
        "layout-toggle-split": "Изменить направление разделения",
        "scratchpad-toggle": "Показать или скрыть окна на полке",
        "scratchpad-focus-next": "Следующее окно на полке",
        "window-move-to-scratchpad": "Убрать окно на полку",
        "window-restore-from-scratchpad": "Вернуть окно с полки"
    });
    for (const [dir, where, to] of [["left","слева","влево"],["right","справа","вправо"],
                                    ["up","сверху","вверх"],["down","снизу","вниз"]]) {
        group("Окна", "window", {
            ["window-focus-" + dir]: "Выбрать окно " + where,
            ["window-move-" + dir]: "Переместить окно " + to
        });
        group("Мониторы", "monitor", {
            ["output-focus-" + dir]: "Выбрать монитор " + where,
            ["window-move-to-output-" + dir]: "Перенести окно на монитор " + where
        });
    }
    group("Рабочие столы", "workspace", {
        "overview-toggle": "Обзор рабочих столов",
        "overview-toggle spread": "Обзор окон",
        "overview-open": "Открыть обзор",
        "overview-close": "Закрыть обзор",
        "workspace-next": "Следующий рабочий стол",
        "workspace-previous": "Предыдущий рабочий стол",
        "workspace-focus-last": "Последний активный стол",
        "workspace-toggle-show-desktop": "Показать рабочий стол",
        "window-move-to-workspace-next": "Перенести окно на следующий стол",
        "window-move-to-workspace-previous": "Перенести окно на предыдущий стол",
        "workspace-set-layout toggle": "Сменить раскладку окон"
    });
    for (let i = 1; i <= 9; ++i) {
        group("Рабочие столы", "workspace", {
            ["workspace-switch --index " + i]: "Перейти на рабочий стол " + i,
            ["window-move-to-workspace --index " + i]: "Перенести окно на стол " + i
        });
    }
    group("Система", "settings", {
        "keyboard-layout-next": "Сменить раскладку клавиатуры",
        "cheatsheet-toggle": "Показать или скрыть подсказки клавиш",
        "shortcuts-inhibit-toggle": "Переключить передачу сочетаний приложению",
        "zoom-in": "Приблизить экран",
        "zoom-out": "Отдалить экран",
        "zoom-reset": "Сбросить масштаб экрана",
        "dpms-off": "Погасить мониторы",
        "dpms-on": "Включить мониторы",
        "config-reload": "Перечитать настройки Umbriel",
        "session-quit": "Завершить сеанс",
        "submap reset": "Выйти из режима сочетаний"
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
        return "Укажите клавишу в формате Umbriel, например Mod+Shift+T или XF86AudioMute.";
    if (/^(esc|enter)$/i.test(last)) return "Для Esc укажите Escape, для Enter — Return.";
    if (global && (mouse || wheel || modifier.test(last)))
        return "Для приложения нужно сочетание с клавишей клавиатуры.";
    if ((mouse || wheel) && !parts.length)
        return "Для мыши и колеса нужен модификатор, например Mod.";
    if (release && (wheel || modifier.test(last)))
        return "Действие при отпускании доступно для обычной клавиши или кнопки мыши.";
    return "";
}

function describe(action, catalog) {
    const item = catalog.find(a => a.action === action);
    if (item) return item;
    const noctalia = {
        "panel-toggle launcher": "Открыть лаунчер", "volume-up": "Громче", "volume-down": "Тише",
        "volume-mute": "Включить или выключить звук", "media toggle": "Пуск или пауза",
        "media next": "Следующий трек", "media previous": "Предыдущий трек",
        "brightness-up": "Увеличить яркость", "brightness-down": "Уменьшить яркость"
    };
    if (action.startsWith("spawn noctalia msg ") && noctalia[action.slice(19)])
        return {name: noctalia[action.slice(19)] + " · Noctalia", group: "Noctalia", icon: "modules"};
    if (/^spawn(-floating)? /.test(action)) {
        const command = action.replace(/^spawn(-floating)?\s+/, "");
        const app = command.match(/^(?:.* open-app )?([a-zA-Z0-9_.+-]+)(?: --focus)?$/);
        return {name: app ? "Открыть " + app[1] : command, group: "Запуск", icon: "command"};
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
            origin: !local ? "Из подключённых файлов" : inherited !== null ? "Переопределено" : "Локально",
            canonical: key ? canonical(key, modifier) : ""});
        result.push(entry);
    }
    for (const [key, value] of Object.entries(binds)) {
        const bind = unpack(value);
        const action = bind.action || bind.release || "";
        const app = applications.get(action);
        const info = app ? {name: "Открыть " + app.name, group: "Программы", icon: "modules"}
            : describe(action, catalog);
        const name = bind.action ? info.name : "При отпускании · " + info.name;
        add(["keybinds", key], key, value, Object.assign({}, info, {name}), false);
    }
    for (const [app, shortcuts] of Object.entries(source.get("global_shortcuts", {})))
        for (const [id, key] of Object.entries(shortcuts))
            add(["global_shortcuts", app, id], key, key,
                {name: app + " · " + id, icon: "modules", group: "Приложения"}, true);

    const used = new Set();
    const conflicts = new Set();
    for (const row of result) {
        if (row.canonical && used.has(row.canonical)) conflicts.add(row.canonical);
        used.add(row.canonical);
    }
    for (const row of result) row.conflict = conflicts.has(row.canonical);
    return result.sort((a,b) => a.key.localeCompare(b.key, "ru", {numeric: true}));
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
