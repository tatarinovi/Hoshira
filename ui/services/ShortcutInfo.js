.pragma library

function chord(key, modifier) {
    return key.replace(/\bMod\b/gi, modifier || "Super");
}

function matches(entries, query, modifier) {
    const words = query.trim().toLowerCase().split(/\s+/);
    if (!words[0]) return entries;
    return entries.filter(entry => {
        const line = [entry.key, chord(entry.key, modifier), entry.action, title(entry.action)].join(" ").toLowerCase();
        return words.every(word => line.includes(word));
    });
}

function title(action) {
    const [name, arg] = action.split(/\s+/);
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
        if (/(^|[ /])sorae desktop record$/.test(command)) return "Запись области экрана";
        if (/(^|[ /])sorae desktop (capture|screenshot)$/.test(command)) return "Снимок области экрана";
        if (/(^|[ /])sorae desktop clipboard$/.test(command)) return "Буфер обмена";
        if (/(^|[ /])sorae assistant toggle$/.test(command)) return "Консоль OpenCode";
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
        return "Запустить " + (arg ?? "").replace(/"/g, "").split("/").pop();
    }
    return names[name] ?? action;
}
