.pragma library

// Повторяющиеся ветки (например, layout у столов и панелей) используют один словарь.
const labels = {
    general: "Общие", appearance: "Оформление", colors: "Цвета", animation: "Анимация",
    drm: "Видеоустройства DRM", effects: "Эффекты", environment: "Переменные окружения",
    events: "События", global_shortcuts: "Глобальные сочетания приложений",
    hot_corners: "Активные углы", include: "Подключаемые файлы", input: "Устройства ввода",
    keybinds: "Горячие клавиши", layer_rule: "Правила слоёв", layout: "Раскладка окон",
    output: "Мониторы", overview: "Обзор", scratchpad: "Скрытые панели",
    screencast: "Трансляция экрана", security_context_rule: "Правила контекста безопасности",
    window_rule: "Правила окон", workspace: "Рабочий стол", workspaces: "Рабочие столы",
    enabled: "Включить", name: "Имя", index: "Номер", order: "Порядок", mode: "Режим",
    style: "Стиль", action: "Действие", kind: "Тип", match: "Условия", position: "Положение",
    width: "Ширина", height: "Высота", x: "Координата X", y: "Координата Y",
    horizontal: "По горизонтали", vertical: "По вертикали", left: "Слева", right: "Справа",
    up: "Вверх", down: "Вниз", top: "Сверху", bottom: "Снизу", top_left: "Верхний левый угол",
    top_right: "Верхний правый угол", bottom_left: "Нижний левый угол", bottom_right: "Нижний правый угол",
    optional: "Необязательные", files: "Список файлов", lid_close: "Команда при закрытии крышки",
    lid_open: "Команда при открытии крышки", ignored_devices: "Игнорируемые устройства",
    ignored_pci_addresses: "Исключённые адреса PCI", mod_key: "Клавиша Mod", show_cheatsheet: "Памятка сочетаний",
    attach_modal_dialogs: "Прикреплять модальные диалоги", autostart: "Автозапуск программ",
    focus_on_activate: "Передавать фокус при активации", honor_restored_maximize: "Восстанавливать развёрнутые окна",
    nvidia_sync_workaround: "Обход проблемы синхронизации NVIDIA", xwayland: "Поддержка XWayland",
    xwayland_native_resolution: "Физическое разрешение XWayland", xwayland_primary_output: "Главный монитор XWayland",
    xwayland_xsettings: "Передавать настройки XSETTINGS", disable_dynamic_confirmation: "Менять источник без подтверждения",
    allow_when_inhibited: "Разрешить при блокировке сочетаний", allow_when_locked: "Разрешить на заблокированном экране",
    cooldown_ms: "Минимальный интервал, мс", release: "Действие при отпускании", repeat: "Повтор при удержании",
    submap: "Карта сочетаний", delay_ms: "Задержка, мс", duration_ms: "Длительность, мс",
    dialogs: "Диалоговые окна", dim: "Затемнение", dim_unfocused: "Затемнение неактивных окон",
    layers: "Слои", windows_drag: "Перетаскивание окон", windows_in: "Открытие окон",
    windows_out: "Закрытие окон", windows_minimize: "Сворачивание окон", windows_move: "Перемещение окон",
    windows_opacity: "Изменение непрозрачности окон", windows_resize: "Изменение размера окон",
    curve: "Кривая движения", workspace_curve: "Кривая перехода между столами", beziers: "Кривые Безье",
    springs: "Пружины", damping: "Затухание", stiffness: "Жёсткость", coupling: "Сила связи",
    physics: "Физика движения", max_displacement_px: "Максимальное смещение, пикс.",
    pointer_response: "Отклик на движение указателя", settle_after_pause_s: "Пауза перед остановкой, с",
    effect: "Эффект", scale: "Масштаб", blur: "Размытие", brightness: "Яркость", contrast: "Контрастность",
    client_requests: "Запросы приложений", noise: "Шум", optimized: "Оптимизация", passes: "Число проходов",
    radius: "Радиус", saturation: "Насыщенность", border: "Рамка", border_width: "Ширина рамки",
    corner_radius: "Радиус скругления углов", outer_border_width: "Ширина внешней рамки",
    drag_opacity: "Непрозрачность при перетаскивании", opaque_fullscreen: "Непрозрачность на весь экран",
    prefer_no_csd: "Предпочитать окна без клиентского оформления", shadow: "Тень",
    offset_x: "Смещение по горизонтали", offset_y: "Смещение по вертикали", softness: "Мягкость",
    tab_bar: "Панель вкладок", font: "Шрифт", gap: "Промежуток", hide_when_single: "Скрывать одиночную вкладку",
    max_tabs: "Максимум вкладок", overflow: "При переполнении", padding: "Внутренний отступ", tab_gap: "Расстояние между вкладками",
    title_align: "Выравнивание заголовка", title_format: "Формат заголовка", visible: "Показывать",
    title_bar: "Панель заголовка", button_background: "Фон кнопок", button_corner_radius: "Радиус кнопок",
    button_gap: "Расстояние между кнопками", button_glyph: "Показ значков кнопок", button_glyph_size: "Размер значков",
    button_glyph_stroke: "Толщина линий значков", button_padding: "Отступ кнопок", button_position: "Сторона кнопок",
    button_size: "Размер кнопок", buttons: "Порядок кнопок", accent_primary: "Основной акцент",
    accent_secondary: "Дополнительный акцент", backdrop: "Подложка", background: "Фон", focused: "В фокусе",
    outer: "Внешний контур", unfocused: "Без фокуса", error: "Ошибка", warning: "Предупреждение",
    insert_hint: "Подсказка вставки", background_tint: "Оттенок фона", badge: "Метка",
    workspace_background: "Фон рабочего стола", active: "Активная вкладка", active_text: "Текст активной вкладки",
    active_unfocused: "Активная вкладка без фокуса", active_unfocused_text: "Текст активной вкладки без фокуса",
    urgent: "Требует внимания", urgent_text: "Текст при запросе внимания", text: "Текст", text_muted: "Приглушённый текст",
    text_primary: "Основной текст", text_unfocused: "Текст без фокуса", background_unfocused: "Фон без фокуса",
    close: "Закрыть", close_glyph: "Значок закрытия", close_glyph_hover: "Значок закрытия при наведении",
    minimize: "Свернуть", minimize_glyph: "Значок сворачивания", minimize_glyph_hover: "Значок сворачивания при наведении",
    maximize: "Развернуть", maximize_glyph: "Значок разворачивания", maximize_glyph_hover: "Значок разворачивания при наведении",
    border_unfocused: "Рамка без фокуса", cursor: "Курсор", in_capture: "Показывать при захвате экрана",
    max_fps: "Предел частоты кадров", pool: "Наборы эффектов", choose: "Эффекты в наборе", selection: "Способ выбора",
    preset: "Предустановки", animated: "Анимация эффекта", light: "Свечение", intensity: "Интенсивность",
    spread: "Разброс", threshold: "Порог", overlay: "Наложение", palette: "Палитра", shader: "Путь к шейдеру",
    speed: "Скорость", screen: "Экран", screen_cast: "Захват экрана", window: "Окно",
    client_window_drag: "Перетаскивание окна приложением", follows_focus: "Следовать за фокусом",
    hardware_cursor: "Аппаратный курсор", hide_on_touch: "Скрывать при касании", hide_timeout_ms: "Задержка скрытия, мс",
    hide_when_typing: "Скрывать при наборе текста", size: "Размер", theme: "Тема", warp_on_open: "Перемещать при открытии",
    device: "Отдельное устройство", accel_profile: "Профиль ускорения", click_method: "Способ нажатия",
    disable_while_typing: "Отключать при наборе текста", drag_lock: "Фиксация перетаскивания", left_handed: "Для левшей",
    model: "Модель клавиатуры", natural_scroll: "Естественная прокрутка", options: "Параметры XKB",
    repeat_delay: "Задержка повтора", repeat_rate: "Частота повтора", scroll_button: "Кнопка прокрутки",
    scroll_button_lock: "Фиксация кнопки прокрутки", scroll_method: "Способ прокрутки", sensitivity: "Чувствительность",
    tap: "Касание для нажатия", tap_and_drag: "Перетаскивание касанием", tap_button_map: "Кнопки для касаний",
    variant: "Вариант раскладки", drag_edge_scroll: "Прокрутка у края", max_speed: "Максимальная скорость",
    trigger_zone: "Зона срабатывания", focus: "Фокус", follows_mouse: "Фокус следует за мышью",
    follows_mouse_max_scroll: "Предел прокрутки за мышью", hover_raise_delay_ms: "Задержка поднятия при наведении, мс",
    hover_raises: "Поднимать при наведении", refocus_raises: "Поднимать при возврате фокуса",
    keyboard: "Клавиатура", numlock_toggle: "Включать Num Lock", track_layout: "Запоминать раскладку",
    middle_click_paste: "Вставлять средней кнопкой", mod_right_double_click: "Mod и двойной щелчок правой кнопкой",
    mouse: "Мышь", scroll_factor: "Множитель прокрутки", tablet: "Графический планшет",
    calibration_matrix: "Матрица калибровки", map_to_focused_output: "Привязать к активному монитору",
    map_to_focused_window: "Привязать к активному окну", map_to_output: "Привязать к монитору",
    tiled_edge_resize: "Менять размер плиток за края", touch: "Сенсорный экран", touchpad: "Тачпад",
    disable_on_external_mouse: "Отключать при подключении мыши", gestures: "Жесты", four_finger: "Четыре пальца",
    three_finger: "Три пальца", window_drag_toggle: "Смена режима при перетаскивании",
    x11_input_allow: "Разрешить управление вводом из X11", block_capture: "Запретить захват экрана",
    blur_ignore_alpha: "Порог прозрачности для размытия", blur_optimized: "Оптимизировать размытие",
    blur_popups: "Размывать всплывающие окна", dim_behind: "Затемнять фон", at_startup: "При запуске",
    layer: "Слой", namespace: "Пространство имён", client_maximize: "Разворачивание по запросу приложения",
    dwindle: "Деление плиток", new_toward_cursor: "Размещать ближе к курсору", preserve_split: "Сохранять направление деления",
    extent_presets: "Предустановки размера", master: "Главная область", default_width_fraction: "Начальная доля ширины",
    new_becomes_master: "Новое окно становится главным", new_on_top: "Новые окна сверху",
    new_exits_fullscreen: "Выход из полноэкранного режима при открытии окон", scrolling: "Прокрутка колонок",
    center_focused: "Центрировать активную колонку", center_on_overview_select: "Центрировать при выборе в обзоре",
    center_underfull_strip: "Центрировать неполный ряд", default_extent_fraction: "Начальная доля размера",
    scroll_step: "Шаг прокрутки", stacking: "Перекрывающиеся окна", drop_zone_actions: "Действия в зонах привязки",
    drop_zones: "Зоны привязки", struts: "Отступы от краёв", tabs: "Вкладки", default_display: "Начальный вид",
    middle_click_closes: "Закрывать средней кнопкой", new_tab_position: "Место новой вкладки",
    scroll_switches_tabs: "Переключать прокруткой", wrap_focus: "Циклический фокус",
    bit_depth: "Глубина цвета", color_profile: "Цветовой профиль", cyclic_workspaces: "Зациклить рабочие столы",
    direct_scanout: "Прямой вывод", focus_at_startup: "Фокус при запуске", hdr: "Режим HDR",
    min_workspaces: "Минимум рабочих столов", screen_cast_effect: "Эффект при трансляции",
    screen_effect: "Эффект экрана", sdr_gamut: "Цветовой охват SDR", sdr_transfer: "Передаточная функция SDR",
    sdr_white: "Яркость белого SDR", tearing: "Разрешить разрывы кадров", transform: "Поворот и отражение",
    vrr: "Переменная частота обновления VRR", workspace_axis: "Ось рабочих столов", background_blur: "Размытие фона",
    close_buttons: "Кнопки закрытия", right_button_pan: "Перемещение правой кнопкой",
    scroll_factor_horizontal: "Горизонтальная прокрутка", scroll_factor_vertical: "Вертикальная прокрутка",
    shortcut_keys: "Клавиши быстрого выбора", shortcuts: "Быстрый выбор", all_outputs: "Все мониторы",
    all_workspaces: "Все рабочие столы", workspace_strip: "Лента рабочих столов", titles: "Заголовки окон",
    workspace_wallpaper: "Обои рабочего стола", zoom: "Увеличение", capture_launches: "Перехватывать запуск приложений",
    hide_when_empty: "Скрывать пустую панель", modal: "Модальный режим", proportional_size: "Сохранять пропорции размера",
    spawn_when_empty: "Команда для пустой панели", sticky: "На всех рабочих столах",
    allow_globals: "Разрешённые глобальные интерфейсы", app_id: "Идентификатор приложения", sandbox_engine: "Тип песочницы",
    allow_shortcuts_inhibit: "Разрешить перехват сочетаний", attach_to_parent: "Прикреплять к родителю",
    backdrop_effect: "Эффект подложки", background_render: "Отрисовка в фоне", blur_client_requests: "Запросы размытия приложений",
    border_color_focused: "Цвет активной рамки", border_color_outer: "Цвет внешней рамки",
    border_color_unfocused: "Цвет неактивной рамки", border_effect: "Эффект рамки", border_effect_unfocused: "Эффект рамки без фокуса",
    confine_pointer: "Удерживать указатель в окне", default_column_display: "Начальный вид колонки",
    default_floating: "Открывать плавающим", default_floating_size: "Размер плавающего окна в долях",
    default_floating_size_px: "Размер плавающего окна в пикселях", default_focused: "Фокус при открытии",
    default_fullscreen: "Открывать на весь экран", default_maximize: "Открывать развёрнутым",
    default_maximize_to_edges: "Разворачивать до краёв", default_output: "Начальный монитор", default_pinned: "Закреплять при открытии",
    default_position: "Начальное положение", anchor: "Точка привязки", default_scratchpad: "Начальная скрытая панель",
    default_scrolling_column: "Начальная колонка", default_scrolling_column_order: "Порядок в колонке",
    default_scrolling_extent: "Начальный размер в долях", default_scrolling_extent_px: "Начальный размер в пикселях",
    default_workspace: "Начальный рабочий стол", content_type: "Тип содержимого", is_alone: "Окно отдельно",
    is_cast_target: "Окно транслируется", is_dialog: "Диалог", is_floating: "Плавающее окно", is_focused: "Окно в фокусе",
    is_fullscreen: "На весь экран", is_maximized: "Развёрнуто", is_maximized_to_edges: "Развёрнуто до краёв",
    is_only_window: "Единственное окно", is_pinned: "Закреплено", is_scratchpad: "На скрытой панели",
    title: "Заголовок окна", xdg_tag: "Метка XDG", opacity: "Непрозрачность", touchpad_scroll_factor: "Множитель прокрутки тачпада",
    window_effect: "Эффект окна", windowed_fullscreen: "Полноэкранный режим в окне", home_output: "Основной монитор",
    persistent: "Сохранять пустой стол", back_and_forth: "Возврат на предыдущий стол",
    cross_output_switch: "Переход между мониторами", empty_above: "Пустой стол сверху"
}

const specific = {
    "include.files": "Обязательные файлы", "include.optional.files": "Необязательные файлы",
    "environment.<name>": "Значение переменной", "global_shortcuts.<name>": "Приложение",
    "global_shortcuts.<name>.<name>": "Сочетание для действия", "keybinds.<name>": "Привязка клавиш",
    "animation.beziers.<name>": "Контрольные точки", "animation.springs.<name>": "Пружина",
    "effects.preset.<name>": "Эффект", "effects.pool.<name>": "Набор", "output.<name>": "Монитор",
    "output.<name>.mode": "Разрешение и частота", "input.keyboard.layout": "Раскладка клавиатуры",
    "input.device[].layout": "Раскладка клавиатуры", "overview.spread": "Обзор окон",
    "workspace[].output": "Монитор стола", "window_rule[].match.output": "Монитор окна",
    "layout.gap": "Расстояние между окнами"
}

function title(path) {
    const key = path.split(".").pop().replace("[]", "")
    if (key.startsWith("title_bar_"))
        return labels.title_bar + " · " + (labels[key.slice(10)] || key)
    return specific[path] || labels[key] || key
}

const tips = {
    "include.files": "Укажите пути в порядке подключения. Если обязательный файл отсутствует, проверка конфигурации завершится ошибкой.",
    "include.optional.files": "Отсутствующий файл пропускается. Указывайте по одному пути на строку.",
    "environment.<name>": "Имя переменной задаётся отдельно. Значение передаётся строкой, без кавычек TOML.",
    "global_shortcuts.<name>.<name>": "Выберите приложение и зарегистрированное им действие. Введите сочетание клавиш, например Mod+Shift+M.",
    "general.autostart": "Каждая строка — отдельная команда для запуска при входе в сеанс.",
    "input.x11_input_allow": "Позволяет приложениям X11 управлять рабочим столом без запроса.",
    "screencast.disable_dynamic_confirmation": "Отключает запрос при первой смене источника во время трансляции.",
    "input.tablet.calibration_matrix": "Шесть коэффициентов матрицы по строкам. Без преобразования — 1, 0, 0, 0, 1, 0.",
    "output.<name>.position": "Положение левого верхнего угла монитора. Сначала X, затем Y.",
    "output.<name>.workspaces": "Выберите режим, укажите количество столов или перечислите имена в нужном порядке.",
    "window_rule[].default_workspace": "Укажите номер стола или его имя. Числовое имя сохраняется как строка в режиме «Текст».",
    "security_context_rule[].allow_globals": "Перечислите разрешённые интерфейсы Wayland. Для правила нужен непустой список.",
    "effects.pool.<name>.choose": "Имена предустановок должны соответствовать типу набора.",
    "keybinds.<name>.allow_when_locked": "Действие будет доступно и при заблокированном экране."
}

const formats = {
    effect: "Введите имя предустановки или набора эффектов.",
    curve: "Укажите кривую движения, например easeout или spring:1,900.",
    action: "Укажите действие Umbriel с аргументами, например spawn kitty или window-close.",
    regex: "Регулярное выражение для сопоставления. В списке укажите по одному выражению в строке.",
    path: "Укажите путь без кавычек TOML.", pci_address: "Адрес устройства PCI, например 0000:01:00.0.",
    output_mode: "Введите разрешение и частоту в формате 2560x1440@144.",
    accel_profile: "Выберите профиль или введите custom, шаг и точки через пробел.",
    bezier: "Координаты двух контрольных точек в порядке X₁, Y₁, X₂, Y₂."
}

const types = {
    bool: "Переключатель", color: "Цвет • #RRGGBB или #RRGGBBAA", enum: "Выбор значения",
    int: "Целое число", float: "Число", string: "Строка", int_array: "Список целых чисел",
    float_array: "Список чисел", string_array: "Список строк", string_or_table: "Действие или таблица",
    float_or_table: "Общий множитель или по осям", enum_or_array: "Одно или несколько значений",
    int_or_string: "Число или имя", int_or_string_array: "Режим, число или имена", string_or_string_array: "Строка или список"
}

function normalized(text) {
    return text.toLowerCase().replace(/ё/g, "е").trim()
}

function catalog(schema) {
    const sections = []
    const fields = []
    for (const opt of schema) {
        if (["table", "map", "array_of_tables"].includes(opt.type)) continue
        const parts = opt.path.split(".")
        const section = parts[0].replace("[]", "")
        if (!sections.includes(section)) sections.push(section)
        const name = title(opt.path)
        const parents = parts.slice(0, -1).map((p, i) => title(parts.slice(0, i + 1).join(".")))
        const trail = parents.join("  ·  ")
        const tip = tips[opt.path] || formats[opt.format] || ""
        const kind = types[opt.type] || opt.type
        const index = parts.findIndex(part => part.endsWith("[]"))
        const array = index < 0 ? [] : parts.slice(0, index + 1).map(p => p.replace("[]", ""))
        const names = []
        parts.forEach((part, i) => { if (part === "<name>") names.push(i) })
        const searchable = normalized([opt.path, opt.path.replace(/\[\]|\.<name>/g, ""), name, trail, tip, kind].join(" "))
        fields.push({opt, section, name, trail, tip, kind, searchable, parts, names, array})
    }
    return {sections, fields}
}

// A click on a search result may supply a concrete name or array index,
// whereas the compositor describes only output.<name>.scale and window_rule[].
function addressed(fields, query) {
    const path = query.trim()
    if (!path.includes(".") || path.includes("<name>")) return null
    const parts = path.match(/(?:[^."]+|"[^"]*")+/g) ?? []
    const indexed = parts.find(p => /\[\d+\]$/.test(p))
    const row = indexed ? Number(indexed.match(/\[(\d+)\]$/)[1]) : 0
    const keys = parts.map(p => p.replace(/\[\d+\]$/, "[]").replace(/^"(.*)"$/, "$1"))
    for (const f of fields) {
        if ((!f.names.length && !indexed) || keys.length !== f.parts.length) continue
        if (f.parts.every((p, i) => p === "<name>" || keys[i].toLowerCase() === p))
            return {path: f.opt.path, names: f.names.map(i => keys[i]), row}
    }
    return null
}

function filter(fields, section, query) {
    const text = normalized(query)
    const words = text.split(/\s+/)
    const matches = fields.filter(f => (!section || section === f.section) && words.every(word => f.searchable.includes(word)))
    // Точное совпадение должно открываться первым даже у похожих полей, например input.mouse.scroll_factor.
    const exact = matches.findIndex(f => f.opt.path === text || normalized(f.name) === text)
    if (exact > 0) matches.unshift(matches.splice(exact, 1)[0])
    return matches
}

const choices = {
    MouseBack: "Назад", MouseForward: "Вперёд", MouseLeft: "Левая", MouseMiddle: "Средняя", MouseRight: "Правая",
    adaptive: "Адаптивный", after_active: "За активной", all: "Все", always: "Всегда", auto: "Авто",
    button_areas: "Зоны кнопок", center: "По центру", clickfinger: "По числу пальцев", column: "Колонка",
    disabled: "Отключено", dynamic: "Динамически", edge: "У края", edges: "До краёв", end: "В конце",
    fade: "Затухание", flat: "Без ускорения", flipped: "Зеркально", "flipped-90": "Зеркально 90°",
    "flipped-180": "Зеркально 180°", "flipped-270": "Зеркально 270°", floating: "Плавающие",
    forced: "Принудительно", fullscreen: "На весь экран", fullscreen_any: "Любое полноэкранное окно",
    game: "Игра", global: "Общий", hover: "При наведении", indicator: "Индикатор", left_middle_right: "Левая, средняя, правая",
    left_right_middle: "Левая, правая, средняя", native: "Собственный", negotiated: "По согласованию",
    never: "Никогда", none: "Нет", normal: "Обычный", off: "Выкл.", on: "Вкл.", on_overflow: "При переполнении",
    overview_spread: "Обзор окон", photo: "Фото", pinned: "Закреплённые", popin: "Появление",
    pull: "Перенос", random: "Случайно", region: "Область", reveal: "Раскрытие", round_robin: "По очереди",
    scroll: "Прокручивать", shrink: "Сжимать", slide: "Сдвиг", sloppy: "При движении", sticky: "Постоянно",
    tabbed: "Вкладки", tiled: "Плитки", timeout: "По таймеру", two_finger: "Два пальца",
    unused_first: "Сначала свободные", video: "Видео"
}

function choice(value) {
    return choices[value] || labels[value] || value
}
