use serde_json::{Value, json};

const COMMANDS: &[(&str, &str, &str)] = &[
    (
        "Общее",
        "upgrade sorae|system|all",
        "В терминале обновить Sorae, систему или систему вместе с AUR",
    ),
    (
        "Общее",
        "upgrade sorae|system --gui",
        "После подтверждения в настройках. Для системных пакетов используется polkit",
    ),
    (
        "Общее",
        "upgrade all --gui --allow-aur-builds",
        "Полное обновление через paru с разрешением сборки AUR без просмотра PKGBUILD",
    ),
    ("Общее", "help [--json]", "Все команды. Также -h и --help"),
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
        "updates check [sorae|pacman|aur|all]",
        "Без аргумента Sorae и pacman. aur и all отправляют названия сторонних пакетов в AUR",
    ),
    (
        "Общее",
        "diagnostics",
        "Состояние пользовательских служб Sorae",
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
    ("Общее", "lock", "Запросить блокировку сеанса Sorae"),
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
        "Собрать и обновить CLI и ядро. История уведомлений очистится",
    ),
    ("Службы", "core", "Запустить ядро в текущем терминале"),
    (
        "Рабочий стол",
        "desktop get",
        "Мониторы, рабочие столы и окна",
    ),
    ("Рабочий стол", "desktop open", "Меню рабочего стола"),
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

pub fn print(mut out: impl std::io::Write) -> std::io::Result<()> {
    writeln!(
        out,
        "Sorae Shell  ·  sorae [--human | --json] КОМАНДА [АРГУМЕНТЫ]"
    )?;
    writeln!(
        out,
        "В терминале выводится текст, в канале или файле — JSON. Потоковые команды сохраняют свой формат."
    )?;
    let mut previous = "";
    for &(group, usage, description) in COMMANDS {
        if group != previous {
            writeln!(out, "\n{group}")?;
            previous = group;
        }
        if usage.len() > 35 {
            writeln!(out, "  {usage}\n      {description}")?;
        } else {
            writeln!(out, "  {usage:35}  {description}")?;
        }
    }
    Ok(())
}

pub fn json() -> Value {
    let commands:Vec<_> = COMMANDS.iter().map(|(group,usage,description)|json!({ "group":group,"usage":usage,"description":description })).collect();
    json!({"v":1,"ok":true,"commands":commands})
}
