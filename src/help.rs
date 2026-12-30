use serde_json::{Value, json};

const COMMANDS: &[(&str, &str, &str)] = &[
    (
        "Общее",
        "upgrade hoshira|system|all",
        "В терминале обновить Hoshira, систему или систему вместе с AUR",
    ),
    (
        "Общее",
        "upgrade hoshira|system --gui",
        "После подтверждения в настройках. Для системных пакетов используется polkit",
    ),
    (
        "Общее",
        "upgrade all --gui --allow-aur-builds",
        "Полное обновление через paru с разрешением сборки AUR без просмотра PKGBUILD",
    ),
    ("Общее", "help [--json]", "Все команды. Также -h и --help"),
    (
        "Общее",
        "ai-usage",
        "Лимиты ChatGPT и расходы ключа OpenRouter",
    ),
    (
        "Общее",
        "ai-usage --openrouter-only",
        "Проверить только расходы ключа OpenRouter",
    ),
    (
        "Общее",
        "ai-usage --codex-only",
        "Проверить только лимиты ChatGPT",
    ),
    ("Общее", "doctor", "Диагностика ядра и окружения"),
    (
        "Общее",
        "updates status [0|6|12|24]",
        "Локальный кэш обновлений",
    ),
    (
        "Общее",
        "updates due [0|6|12|24 [all]]",
        "С учётом кэша. 0 отключает, all также передаёт имена сторонних пакетов в AUR",
    ),
    (
        "Общее",
        "updates check [hoshira|pacman|aur|all]",
        "Без аргумента Hoshira и pacman. aur и all отправляют названия сторонних пакетов в AUR",
    ),
    (
        "Общее",
        "diagnostics",
        "Состояние пользовательских служб Hoshira",
    ),
    (
        "Общее",
        "performance top cpu|ram",
        "Пять самых ресурсоёмких групп процессов",
    ),
    (
        "Общее",
        "performance",
        "CPU, RAM и VRAM за последнюю минуту",
    ),
    (
        "Общее",
        "game [off|auto|on]",
        "Проверить или изменить игровой режим",
    ),
    ("Общее", "models list", "Модели распознавания и перевода"),
    (
        "Общее",
        "models install|remove ID",
        "Управление моделями rus, eng, ru_en, en_ru",
    ),
    (
        "Общее",
        "translate en_ru|ru_en",
        "Локально перевести текст из stdin",
    ),
    ("Общее", "settings", "Открыть настройки"),
    (
        "Оформление",
        "integrations list|preview <app>|sync",
        "Интеграции, план файлов и синхронизация",
    ),
    (
        "Сеть",
        "rawline key",
        "Сохранить ключ API Rawline из стандартного ввода",
    ),
    (
        "Сеть",
        "ngate status|open|connect|disconnect",
        "Управление графическим клиентом NGate через трей",
    ),
    ("Общее", "lock", "Запросить блокировку сеанса Hoshira"),
    (
        "Общее",
        "login-sync PATH ACCENT TINT",
        "Обновить обои и цвета установленной темы SDDM",
    ),
    (
        "Общее",
        "assistant toggle",
        "Открыть или скрыть OpenCode в острове",
    ),
    ("Общее", "assistant", "Поток JSONL для OpenCode через ACP"),
    (
        "Общее",
        "umbriel get",
        "Прочитать настройки Umbriel и версию файлов",
    ),
    (
        "Общее",
        "umbriel apply REV",
        "Проверить и сохранить изменения Umbriel из строки JSON на stdin",
    ),
    ("Общее", "config get", "Прочитать настройки"),
    (
        "Общее",
        "config set KEY JSON",
        "Изменить настройку, например show_seconds true",
    ),
    ("Службы", "status [core|ui]", "Состояние служб"),
    ("Службы", "start [core|ui]", "Запустить"),
    ("Службы", "stop [core|ui]", "Остановить"),
    ("Службы", "restart [core|ui]", "Перезапустить без сборки"),
    ("Службы", "reload [ui]", "Перечитать QML"),
    ("Службы", "logs [core|ui]", "Последние строки журнала"),
    (
        "Службы",
        "rebuild",
        "Обновить ядро и интерфейс из одного коммита",
    ),
    ("Службы", "core", "Запустить ядро в текущем терминале"),
    (
        "Рабочий стол",
        "desktop get",
        "Мониторы, рабочие столы и окна",
    ),
    (
        "Рабочий стол",
        "activity get",
        "Активность приложений за 30 дней",
    ),
    (
        "Рабочий стол",
        "activity clear",
        "Очистить статистику активности",
    ),
    (
        "Рабочий стол",
        "progress set ID TITLE [0..100|busy] [DETAIL]",
        "Показать операцию в острове. Обновляйте её чаще раза в 5 минут",
    ),
    (
        "Рабочий стол",
        "progress update ID 0..100|busy [DETAIL]",
        "Изменить прогресс или продлить показ. busy скрывает процент",
    ),
    (
        "Рабочий стол",
        "progress finish ID [DETAIL]",
        "Показать итог на 5 секунд",
    ),
    (
        "Рабочий стол",
        "progress remove ID",
        "Убрать операцию из острова",
    ),
    ("Рабочий стол", "progress list", "Текущие операции скриптов"),
    ("Рабочий стол", "desktop open", "Меню рабочего стола"),
    (
        "Рабочий стол",
        "magnifier toggle|on|off|tap|zoom-in|zoom-out|grow|shrink",
        "Лупа Umbriel. Два вызова tap за 350 мс переключают лупу",
    ),
    (
        "Рабочий стол",
        "open-app DESKTOP_ID [--focus] [--workspace NAME]",
        "Открыть приложение или перейти к его окну",
    ),
    (
        "Рабочий стол",
        "wallpaper list PATH",
        "Изображения в папке галереи и её подпапках",
    ),
    (
        "Рабочий стол",
        "wallpaper thumbnails PATH...",
        "Миниатюры до восьми локальных изображений",
    ),
    (
        "Рабочий стол",
        "shelf preview PATH",
        "Предпросмотр локального файла",
    ),
    ("Рабочий стол", "desktop widgets", "Редактор виджетов"),
    ("Рабочий стол", "desktop clipboard", "Панель буфера обмена"),
    (
        "Рабочий стол",
        "desktop capture",
        "Выделить область для снимка",
    ),
    ("Рабочий стол", "desktop screenshot", "Выбор области снимка"),
    (
        "Рабочий стол",
        "desktop record",
        "Выбор области записи или остановка активной записи",
    ),
    (
        "Рабочий стол",
        "focus workspace|window ID",
        "Перейти на рабочий стол или к окну",
    ),
    ("История", "launcher history", "История запусков"),
    ("История", "launcher forget ID", "Забыть приложение"),
    ("История", "launcher clear", "Очистить историю запусков"),
    ("История", "notifications list", "Список уведомлений"),
    ("История", "notifications clear", "Очистить уведомления"),
    ("Звук", "audio list", "Физические аудиовходы и выходы"),
    (
        "Звук",
        "audio apply JSON",
        "Включить или отключить устройства по имени узла, перезапустив WirePlumber",
    ),
    ("Мониторы", "brightness", "Список устройств и яркость"),
    ("Мониторы", "brightness up|down", "Изменить на один шаг"),
    (
        "Мониторы",
        "brightness ID LEVEL",
        "Установить яркость в процентах",
    ),
    ("Мониторы", "displays list", "Выходы и режимы"),
    (
        "Мониторы",
        "displays preview JSON",
        "Примерить раскладку, подтвердить через stdin",
    ),
    ("Мониторы", "displays profiles", "Список профилей"),
    (
        "Мониторы",
        "displays profiles save NAME JSON",
        "Сохранить профиль",
    ),
    (
        "Мониторы",
        "displays profiles delete NAME",
        "Удалить профиль",
    ),
    (
        "Niri и Biri",
        "preset SECTION [REVISION PATCH_JSON]",
        "Прочитать или изменить shortcuts, geometry, input, autostart, workspaces или rules",
    ),
    (
        "Niri и Biri",
        "preset migrate-rules",
        "Перенести правила окон в cfg/window-rules.kdl",
    ),
    ("Niri и Biri", "effects detect", "Определить Biri"),
    ("Niri и Biri", "effects get", "Параметры эффектов"),
    (
        "Niri и Biri",
        "effects set REVISION KEY VALUE",
        "Изменить эффект",
    ),
    (
        "Захват и буфер",
        "clipboard watch",
        "Следить за буфером обмена",
    ),
    (
        "Захват и буфер",
        "clipboard image PATH",
        "Передать PNG в буфер обмена",
    ),
    (
        "Захват и буфер",
        "capture compress PATH LIMIT_MB",
        "Создать копию записи в пределах лимита от 1 до 2000 МБ",
    ),
    (
        "Захват и буфер",
        "capture shot screen|window|area POINTER",
        "Снимок через Niri. POINTER равен true или false",
    ),
    (
        "Захват и буфер",
        "capture record OUTPUT|@window POINTER",
        "Запись экрана или окна",
    ),
    (
        "Захват и буфер",
        "capture freeze OUTPUT POINTER",
        "Кадр редактора до команды save или закрытия ввода",
    ),
    (
        "Захват и буфер",
        "capture shot-region OUTPUT POINTER X Y WIDTH HEIGHT CANVAS_WIDTH CANVAS_HEIGHT",
        "Снимок области",
    ),
    (
        "Захват и буфер",
        "capture record-region OUTPUT POINTER X Y WIDTH HEIGHT CANVAS_WIDTH CANVAS_HEIGHT",
        "Запись области",
    ),
    (
        "Служебное",
        "startup JSON",
        "Однократный запуск приложения из настроек автозапуска Niri",
    ),
    (
        "Служебное",
        "spectrum [SINK]",
        "Поток спектра или аудиоданных PipeWire",
    ),
    (
        "Служебное",
        "assistant resume",
        "Возобновление диалога OpenCode через JSONL",
    ),
    (
        "Служебное",
        "assistant-shell [guard]",
        "Выполнение команды помощника из stdin",
    ),
    (
        "Служебное",
        "assistant-context DIR QUERY",
        "Поиск файлов проекта",
    ),
    (
        "Служебное",
        "assistant-context --paste",
        "Изображение из буфера обмена",
    ),
    (
        "Служебное",
        "displays guard JSON",
        "Внутренний процесс отката для displays preview",
    ),
];

// The machine-readable command catalog keeps its original groups and order.
// Split the broad "Общее" group by task for interactive navigation.
fn section(group: &'static str, command: &str) -> (u8, &'static str) {
    match command {
        "help" | "doctor" | "diagnostics" | "performance" | "game" => (1, "Диагностика и нагрузка"),
        "settings" | "config" | "audio" | "integrations" | "login-sync" => {
            (2, "Настройки и оформление")
        }
        "activity" | "desktop" | "open-app" | "focus" | "wallpaper" | "shelf" | "lock" => {
            (3, "Рабочий стол")
        }
        "launcher" | "notifications" => (4, "История и уведомления"),
        "brightness" | "displays" if group != "Служебное" => (5, "Мониторы"),
        "preset" | "effects" => (6, "Niri и Biri"),
        "capture" | "clipboard" => (7, "Захват и буфер"),
        "ngate" | "rawline" => (8, "Сеть"),
        "ai-usage" | "assistant" | "models" | "translate" if group != "Служебное" => {
            (9, "ИИ и языки")
        }
        "updates" | "upgrade" => (10, "Обновления"),
        _ if group == "Службы" => (11, "Службы"),
        _ => (12, "Служебные команды"),
    }
}

fn wrap(
    out: &mut impl std::io::Write,
    text: &str,
    indent: usize,
    width: usize,
) -> std::io::Result<()> {
    let mut column = indent;
    for word in text.split_whitespace() {
        let len = word.chars().count();
        if column > indent {
            if column + 1 + len > width {
                write!(out, "\n{:indent$}", "")?;
                column = indent;
            } else {
                write!(out, " ")?;
                column += 1;
            }
        }
        write!(out, "{word}")?;
        column += len;
    }
    Ok(())
}

pub fn print(mut out: impl std::io::Write) -> std::io::Result<()> {
    use std::{
        collections::{BTreeMap, BTreeSet},
        env,
        io::IsTerminal,
    };
    let tty = std::io::stdout().is_terminal();
    let color =
        tty && env::var_os("NO_COLOR").is_none() && env::var("TERM").as_deref() != Ok("dumb");
    let (heading, bold, reset) = if color {
        ("\x1b[1;36m", "\x1b[1m", "\x1b[0m")
    } else {
        ("", "", "")
    };
    let width = env::var("COLUMNS")
        .ok()
        .and_then(|s| s.parse::<usize>().ok())
        .unwrap_or(80)
        .clamp(40, 120);
    let mut sections = BTreeMap::new();
    let mut commands = BTreeSet::new();
    for &(group, usage, description) in COMMANDS {
        let command = usage.split(' ').next().unwrap_or(usage);
        commands.insert(command);
        sections
            .entry(section(group, command))
            .or_insert_with(Vec::new)
            .push((usage, description));
    }
    writeln!(
        out,
        "{heading}Hoshira Shell{reset}  ·  {} команд",
        commands.len()
    )?;
    wrap(
        &mut out,
        "hoshira [--human | --json] КОМАНДА [АРГУМЕНТЫ]",
        0,
        width,
    )?;
    writeln!(out)?;
    wrap(
        &mut out,
        "В терминале — текст. В файле и канале — JSON. Потоки сохраняют свой формат.",
        0,
        width,
    )?;
    writeln!(out, "\n\n{heading}Быстрый старт{reset}")?;
    for (cmd, desc) in [
        ("doctor", "Проверить окружение"),
        ("settings", "Открыть настройки"),
        ("updates status", "Показать кэш обновлений"),
    ] {
        write!(out, "  {bold}hoshira {cmd:14}{reset}  ")?;
        wrap(&mut out, desc, 24, width)?;
        writeln!(out)?;
    }
    writeln!(out, "\n{heading}Разделы{reset}")?;
    let columns = (width / 28).clamp(1, 3);
    for (i, (num, label)) in sections.keys().enumerate() {
        if (i + 1) % columns == 0 || i + 1 == sections.len() {
            writeln!(out, "  {num:02}  {label}")?;
        } else {
            write!(out, "  {num:02}  {label:22}")?;
        }
    }
    for ((num, label), entries) in sections {
        writeln!(out, "\n{heading}{num:02}  {label}{reset}")?;
        let longest = entries
            .iter()
            .map(|(s, _)| s.len())
            .max()
            .unwrap_or_default();
        let column = longest.min(width.saturating_sub(36).min(36)) + 4;
        for (usage, desc) in entries {
            write!(out, "  {bold}")?;
            wrap(&mut out, usage, 2, width)?;
            write!(out, "{reset}")?;
            let indent = if width >= 56
                && usage.len() + 4 <= column
                && column + desc.chars().count() <= width
            {
                write!(out, "{:pad$}", "", pad = column - 2 - usage.len())?;
                column
            } else {
                write!(out, "\n      ")?;
                6
            };
            wrap(&mut out, desc, indent, width)?;
            writeln!(out)?;
        }
    }
    Ok(())
}

pub fn json() -> Value {
    let commands:Vec<_> = COMMANDS.iter().map(|(group,usage,description)|json!({ "group":group,"usage":usage,"description":description })).collect();
    json!({"v":1,"ok":true,"commands":commands})
}
