.pragma library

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
    if (name === "release" && action.includes("sorae-magnifier")) return "Лупа · двойной Alt";
    if (action.includes('/alt-tab"')) return action.includes('"previous"') ? "Предыдущее окно" : "Следующее окно";
    const program = app(action);
    if (program) return "Открыть " + program.id;
    const names = {
        "close-window": "Закрыть окно", "toggle-overview": "Обзор рабочих столов",
        "focus-column-left": "Перейти к колонке слева", "focus-column-right": "Перейти к колонке справа",
        "focus-window-up": "Перейти к окну выше", "focus-window-down": "Перейти к окну ниже",
        "move-column-left": "Сдвинуть колонку влево", "move-column-right": "Сдвинуть колонку вправо",
        "move-window-up": "Переместить окно вверх", "move-window-down": "Переместить окно вниз",
        "focus-monitor-left": "Перейти на левый монитор", "focus-monitor-right": "Перейти на правый монитор",
        "focus-workspace": "Рабочий стол " + arg, "move-column-to-workspace": "Перенести колонку на стол " + arg,
        "focus-workspace-down": "Следующий рабочий стол", "focus-workspace-up": "Предыдущий рабочий стол",
        "focus-workspace-previous": "Вернуться на прошлый стол",
        "expand-column-to-available-width": "Расширить колонку", "center-column": "Центрировать колонку",
        "toggle-window-floating": "Плавающее окно", "fullscreen-window": "На весь экран",
        "set-column-width": "Изменить ширину колонки " + (arg ?? "").replace(/"/g, ""),
        "toggle-keyboard-shortcuts-inhibit": "Перехват сочетаний клавиш",
        "quit": "Завершить сеанс", "power-off-monitors": "Погасить мониторы"
    };
    if (name === "spawn" || name === "spawn-sh") {
        const command = action.replace(/["']/g, "").replace(/\s+/g, " ").trim();
        if (/(^|[ /])(?:hoshira|sorae) desktop record$/.test(command)) return "Запись области экрана";
        if (/(^|[ /])(?:hoshira|sorae) desktop (capture|screenshot)$/.test(command)) return "Снимок области экрана";
        if (/(^|[ /])(?:hoshira|sorae) desktop clipboard$/.test(command)) return "Буфер обмена";
        if (/(^|[ /])(?:hoshira|sorae) assistant toggle$/.test(command)) return "Консоль OpenCode";
        if (action.includes('"launcher" "toggle"'))
            return "Открыть лаунчер";
        if (action.includes('"media"'))
            return action.includes('"next"') ? "Следующий трек" : action.includes('"previous"') ? "Предыдущий трек" : "Пуск или пауза";
        if (action.includes('"brightness"'))
            return action.includes('"up"') ? "Увеличить яркость" : "Уменьшить яркость";
        if (action.includes('"wpctl"')) {
            if (action.includes('"set-mute"'))
                return action.includes("_SOURCE@") ? "Переключить микрофон" : "Переключить звук";
            if (action.includes('"set-volume"'))
                return action.includes("%+") ? "Громче" : "Тише";
        }
        return "Запустить " + (arg.split(/\s+/)[0] ?? "").replace(/"/g, "").split("/").pop();
    }
    return names[name] ?? action;
}

function keyLabels(key, modifier) {
    const labels = {return:"Enter",left:"←",right:"→",up:"↑",down:"↓",minus:"−",equal:"=",grave:"\x60",
        wheelscrolldown:"Колесо ↓",wheelscrollup:"Колесо ↑",xf86audioraisevolume:"Громкость +",
        xf86audiolowervolume:"Громкость −",xf86audiomute:"Звук",xf86audiomicmute:"Микрофон",
        xf86audioplay:"Пуск / пауза",xf86audionext:"Следующий трек",xf86audioprev:"Прошлый трек",
        xf86monbrightnessup:"Яркость +",xf86monbrightnessdown:"Яркость −"};
    return chord(key, modifier).split("+").map(k => labels[k.toLowerCase()] ?? k);
}

function app(action) {
    if (!/^spawn\s+("[^"]+"\s*)+$/.test(action)) return null;
    const args = action.match(/"[^"]+"/g).map(s => s.slice(1,-1));
    if (args.some(arg => arg.includes("\\"))) return null;
    if (["hoshira", "sorae"].includes(args[0].split("/").pop()) && args[1] === "open-app" && args[2]) {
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
    if (app(action)) return "Программы";
    if (/workspace/.test(action.split(" ")[0])) return "Рабочие столы";
    if (/^focus-monitor|\"brightness\"/.test(action)) return "Мониторы";
    if (/"(media|wpctl)"/.test(action)) return "Звук и музыка";
    if (/^spawn/.test(action)) return /Запустить /.test(title(action)) ? "Команды" : "Hoshira";
    if (/^(release|quit|power-|toggle-keyboard)/.test(action)) return "Система";
    return title(action) === action ? "Команды" : "Окна";
}

function options(value) {
    return (value || "").replace("repeat=false","Без повтора").replace("allow-when-locked=true","Работает при блокировке")
        .replace("allow-inhibiting=false","Всегда активно").replace(/cooldown-ms=(\d+)/,"Интервал $1 мс")
        .replace("hotkey-overlay-title=null","Скрыто в подсказках");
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
