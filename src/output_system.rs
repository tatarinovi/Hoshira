//! Terminal views for settings, maintenance and system information.
use serde_json::Value;
use std::fmt::Display;

#[derive(Default)]
struct View(Vec<String>);

impl View {
    fn section(&mut self, title: impl Into<String>) {
        if !self.0.is_empty() {
            self.0.push(String::new());
        }
        self.0.push(title.into());
    }
    fn line(&mut self, text: impl Display) {
        self.0.push(format!("  {text}"));
    }
    fn field(&mut self, label: &str, value: impl Display) {
        self.line(format!("{label:<22}  {value}"));
    }
}

fn list(value: &Value) -> &[Value] {
    value.as_array().map(Vec::as_slice).unwrap_or_default()
}

fn text(value: &Value) -> &str {
    value.as_str().filter(|s| !s.is_empty()).unwrap_or("—")
}

fn scalar(value: &Value) -> String {
    match value {
        Value::Bool(true) => "да".into(),
        Value::Bool(false) => "нет".into(),
        Value::Number(n) => n.to_string(),
        _ => text(value).into(),
    }
}

fn mode(raw: &str) -> &str {
    match raw {
        "auto" => "автоматический",
        "on" => "включён",
        "off" => "выключен",
        other => other,
    }
}

fn label(key: &str) -> &str {
    match key {
        "surface_opacity" => "Непрозрачность",
        "ai_usage_enabled" => "Лимиты ИИ",
        "ai_chatgpt" => "Лимиты ChatGPT",
        "ai_openrouter" => "Расходы OpenRouter",
        "ai_usage_percent" => "Остаток ChatGPT в панели",
        "ai_usage_minutes" => "Обновление лимитов ИИ, мин",
        "show_seconds" => "Секунды",
        "do_not_disturb" => "Не беспокоить",
        "layouts" => "Панели по экранам",
        "panel_style" => "Стиль панелей",
        "wallpapers" => "Обои",
        "overview_blur" => "Размытие в обзоре",
        "fonts" => "Шрифты",
        "ui" => "Интерфейс",
        "mono" => "Моноширинный",
        "heading" => "Заголовки",
        "numbers" => "Цифры",
        "top_left" => "Сверху слева",
        "top_center" => "Сверху по центру",
        "top_right" => "Сверху справа",
        "bottom_left" => "Снизу слева",
        "bottom_center" => "Снизу по центру",
        "bottom_right" => "Снизу справа",
        "*" => "По умолчанию",
        "game_mode" => "Игровой режим",
        "game_apps" => "Правила игр",
        "game_scope" => "Экраны для игр",
        "game_pause_sound" => "Без звука уведомлений",
        "game_pause_motion" => "Без анимаций",
        "game_pause_notifications" => "Без баннеров",
        "game_pause_visualizers" => "Пауза визуализаторов",
        "integrations" => "Интеграции",
        "activity_tracking" => "Статистика активности",
        "mic_ducking" => "Приглушение при работе микрофона",
        "auto_width" => "Автоширина окон",
        "pinned_sessions" => "Закреплённые диалоги",
        "opencode_model" => "Модель по умолчанию",
        "opencode_activity" => "Показывать работу OpenCode в острове",
        "island" => "Динамический остров",
        "order" => "Порядок карточек",
        "hidden" => "Скрытые карточки",
        "cycle_seconds" => "Смена карточек",
        "compact_player" => "Уменьшать плеер",
        "pause_seconds" => "После паузы",
        "meeting_minutes" => "До встречи",
        "shelf_middle" => "Открывать полку средней кнопкой",
        "pinned_models" => "Закреплённые модели",
        "recent_models" => "Недавние модели",
        "hidden_indicators" => "Скрытые индикаторы",
        "indicator_order" => "Порядок индикаторов",
        "widgets" => "Виджеты",
        "calendar" => "Календарь",
        "clipboard_history" => "История буфера",
        "privacy" => "Приватность при демонстрации",
        "enabled" => "Включать автоматически",
        "notifications" => "Уведомления",
        "clipboard" => "Буфер обмена",
        "notes" => "Заметки",
        "naomi" => "Наоми",
        "lyrics_lrclib" => "Тексты из LRCLIB",
        "weather_city" => "Город",
        "primary_output" => "Основной экран",
        "naomi_3d" => "Гардероб Наоми 3D",
        "outfit" => "Комплект",
        "ears" => "Ушки",
        "clips" => "Заколки",
        "headphones" => "Наушники",
        "ornaments" => "Украшения костюма",
        "naomi_enabled" => "Показывать Наоми",
        "naomi_output" => "Монитор Наоми",
        "naomi_scale" => "Масштаб Наоми",
        "naomi_base" => "Базовый образ Наоми",
        "naomi_outfit" => "Комплект Наоми",
        "naomi_upper" => "Верх Наоми",
        "naomi_ears" => "Ушки Наоми",
        "naomi_headphones" => "Наушники Наоми",
        "naomi_hide_fullscreen" => "Скрывать в полном экране",
        "wireguard_uuid" => "Профиль WireGuard",
        "cursor_motion_blur" => "Шлейф курсора",
        "switcher" => "Окна Alt+Tab",
        "thumbnail_scale" => "Размер миниатюр",
        "magnifier" => "Лупа",
        "osd" => "Экранные индикаторы",
        "zoom" => "Увеличение",
        "size" => "Размер",
        "shape" => "Форма",
        "crisp" => "Чёткие пиксели",
        "clock_12h" => "12-часовой формат",
        "date_format" => "Формат даты",
        "current_workspace_only" => "Только текущий стол",
        "record_launches" => "История запусков",
        "hidden_tray" => "Скрыто в трее",
        "notice_rules" => "Правила уведомлений",
        "notice_sound" => "Звук уведомлений",
        "persist_notifications" => "История уведомлений на диске",
        "quiet_until_ms" => "Временная тишина до (Unix, мс)",
        "retention_minutes" => "Хранение уведомлений",
        "quiet_schedule" => "Тишина по расписанию",
        "quiet_start" => "Начало тишины",
        "quiet_end" => "Конец тишины",
        "night_mode" => "Ночной свет",
        "night_filter" => "Фильтр",
        "night_kelvin" => "Температура",
        "night_start" => "Включение",
        "night_end" => "Выключение",
        "night_transition" => "Плавный переход",
        "idle_lock_minutes" => "Блокировка",
        "idle_screen_minutes" => "Выключение экрана",
        "idle_sleep_minutes" => "Сон",
        "update_interval_hours" => "Проверка обновлений",
        "update_aur" => "Проверять AUR",
        "attachment_limit_mb" => "Размер вложения",
        "recording" => "Запись экрана",
        "format" => "Формат видео",
        "fps" => "Частота кадров",
        "shot_weight" => "Толщина линии",
        "shot_color" => "Цвет разметки",
        "theme" => "Тема",
        "theme_mode" => "Выбор темы",
        "light_start" => "Светлая тема с",
        "dark_start" => "Тёмная тема с",
        "accent" => "Акцент",
        "auto_accent" => "Акцент из обоев",
        "tint" => "Оттенок стекла",
        "auto_tint" => "Стекло из обоев",
        "text_size" => "Размер текста",
        "spacing" => "Интервалы",
        "radius" => "Скругление",
        "motion" => "Длительность анимаций",
        "motion_durations" => "Отдельные переходы",
        "hover_ms" => "Задержка наведения",
        "fox_tracking" => "Лиса следит за мышью",
        "recent_first" => "Сначала недавние",
        "tray_all" => "Все значки трея",
        "task_width" => "Ширина приложения",
        "banner_seconds" => "Показ баннера",
        "gallery_folder" => "Папка галереи",
        "rotation_folder" => "Папка смены обоев",
        "rotation_minutes" => "Смена обоев",
        "system" => "Системная тема",
        "frame" => "Рамка окон",
        "logo" => "Логотип",
        "opacity" => "Непрозрачность",
        "cursor" => "Курсор",
        "cursor_size" => "Размер курсора",
        "icons" => "Значки",
        "banner" => "Баннер",
        "sound" => "Звук",
        "history" => "История",
        "progress" => "Прогресс",
        "url" => "Адрес",
        "user" => "Пользователь",
        "kind" => "Виджет",
        "width" => "Ширина",
        "height" => "Высота",
        "text" => "Текст",
        "locked" => "Закреплён",
        "show_date" => "Дата",
        "show_weekday" => "День недели",
        "local_contrast" => "Контраст по фону",
        "visualizer_style" => "Стиль визуализатора",
        "full_width" => "На всю ширину",
        "gain" => "Усиление",
        "smoothing" => "Сглаживание",
        "angle" => "Наклон",
        "gradient" => "Градиент",
        "idle_wave" => "Волна в покое",
        _ => key,
    }
}

fn setting(key: &str, v: &Value) -> String {
    if let Some(s) = v.as_str() {
        return match (key, s) {
            ("game_mode", mode_name) => mode(mode_name),
            ("game_scope", "game") => "экран игры",
            ("game_scope", "all") => "все экраны",
            ("theme", "light") => "светлая",
            ("theme", "dark") => "тёмная",
            ("theme_mode", "manual") => "вручную",
            ("theme_mode", "wallpaper") => "по обоям",
            ("theme_mode" | "night_mode", "schedule") => "по расписанию",
            ("night_mode", "on") => "включён",
            ("night_mode", "off") => "выключен",
            ("night_filter", "warm") => "тёплый",
            ("night_filter", "mono") => "оттенки серого",
            ("shape", "circle") => "круг",
            ("shape", "square") => "квадрат",
            ("panel_style", "capsules") => "капсулы",
            ("panel_style", "solid") => "сплошная",
            ("shot_color", "") => "системный акцент",
            ("kind", "clock") => "часы",
            ("kind", "calendar") => "календарь",
            ("kind", "weather") => "погода",
            ("kind", "visualizer") => "визуализатор",
            ("kind", "note") => "заметка",
            ("text", "") => "—",
            ("text", _) => "скрыт",
            ("url" | "user", _) => "задано",
            ("primary_output", "") => "по фокусу",
            ("naomi_output", "") => "активный при запуске",
            ("outfit", "eclipse") => "Eclipse",
            ("outfit", "nova") => "Nova",
            ("outfit", "lunaria") => "Lunaria",
            ("outfit", "afterglow") => "Afterglow",
            ("outfit", "auto") => "По расписанию",
            ("naomi_outfit", "cargo") => "Карго",
            ("naomi_outfit", "iris") => "Ирис",
            ("naomi_upper", "top") => "Топ",
            ("naomi_upper", "tank") => "Майка",
            ("format", "mkv") => "MKV",
            ("format", "mp4") => "MP4",
            ("format", "webm") => "WebM",
            ("date_format", "short") => "короткая",
            ("date_format", "numeric") => "числовая",
            ("date_format", "weekday") => "с днём недели",
            ("date_format", "iso") => "ISO",
            _ => text(v),
        }
        .into();
    }
    if let Some(n) = v.as_u64() {
        return match key {
            "night_kelvin" => format!("{n} К"),
            "night_transition" => format!("{n} мин"),
            "light_start" | "dark_start" | "quiet_start" | "quiet_end" | "night_start"
            | "night_end" => {
                format!("{:02}:{:02}", n / 60, n % 60)
            }
            "surface_opacity" | "opacity" | "motion" | "naomi_scale" | "zoom"
            | "thumbnail_scale" => format!("{n} %"),
            "hover_ms" => format!("{n} мс"),
            "banner_seconds" | "cycle_seconds" | "pause_seconds" => {
                format!("{n} с")
            }
            "attachment_limit_mb" => format!("{n} МБ"),
            "fps" => format!("{n} кадров/с"),
            "update_interval_hours" if n == 0 => "вручную".into(),
            "update_interval_hours" => format!("каждые {n} ч"),
            "retention_minutes" if n == 0 => "по умолчанию".into(),
            "quiet_until_ms" if n == 0 => "выключена".into(),
            key if key.ends_with("_minutes") && n == 0 => "выключено".into(),
            key if key.ends_with("_minutes") => format!("{n} мин"),
            "cursor_size" if n == 0 => "системный".into(),
            "text_size" | "task_width" | "shot_weight" | "radius" | "spacing" | "cursor_size"
            | "size" => {
                format!("{n} px")
            }
            _ => n.to_string(),
        };
    }
    scalar(v)
}

fn config_item(out: &mut View, key: &str, v: &Value, depth: usize) {
    let pad = "  ".repeat(depth);
    let name = label(key);
    let suffix = if depth == 0 && name != key {
        format!("  ({key})")
    } else {
        String::new()
    };
    if let Some(map) = v.as_object().filter(|m| !m.is_empty()) {
        out.line(format!("{pad}{name}{suffix}"));
        for (k, value) in map {
            config_item(out, k, value, depth + 1);
        }
    } else if list(v).iter().any(Value::is_object) {
        out.line(format!("{pad}{name}{suffix}"));
        for (i, item) in list(v).iter().enumerate() {
            config_item(out, &format!("№ {}", i + 1), item, depth + 1);
        }
    } else {
        let value = if !list(v).is_empty() {
            list(v).iter().map(scalar).collect::<Vec<_>>().join(" · ")
        } else if v.is_array() || v.is_object() {
            "нет".into()
        } else {
            setting(key, v)
        };
        out.line(format!("{pad}{name:<22}  {value}{suffix}"));
    }
}

fn category(key: &str) -> &'static str {
    match key {
        "accent" | "auto_accent" | "auto_tint" | "tint" | "theme" | "theme_mode"
        | "light_start" | "dark_start" | "text_size" | "spacing" | "radius" | "motion"
        | "motion_durations" | "hover_ms" | "cursor_motion_blur" | "magnifier" | "osd"
        | "switcher" => "Оформление и движение",
        "activity_tracking" | "mic_ducking" | "auto_width" | "primary_output"
        | "gallery_folder" | "rotation_folder" | "rotation_minutes" | "widgets"
        | "weather_city" | "calendar" | "clock_12h" | "date_format" | "island" => "Рабочий стол",
        "notice_rules"
        | "notice_sound"
        | "quiet_schedule"
        | "quiet_start"
        | "quiet_end"
        | "retention_minutes"
        | "banner_seconds"
        | "persist_notifications"
        | "quiet_until_ms" => "Уведомления",
        "opencode_model" | "opencode_activity" | "recent_models" | "pinned_models"
        | "pinned_sessions" => "OpenCode",
        "shot_color"
        | "shot_weight"
        | "recording"
        | "attachment_limit_mb"
        | "clipboard_history"
        | "privacy" => "Снимки и буфер обмена",
        k if k.starts_with("game_") => "Игры",
        k if k.starts_with("night_") => "Ночной свет",
        k if k.starts_with("naomi_") => "Наоми",
        k if k.starts_with("idle_")
            || k.starts_with("update_")
            || matches!(k, "integrations" | "wireguard_uuid") =>
        {
            "Система"
        }
        _ => "Панели и приложения",
    }
}

fn config(out: &mut View, args: &[&str], r: &Value) {
    let cfg = &r["config"];
    if let ["config", "set", key, raw] = args {
        out.section(if r["changed"] == true {
            "Сохранено"
        } else {
            "Без изменений"
        });
        let prefs = &cfg["preferences"];
        match *key {
            "game_rule" => config_item(out, "game_apps", &prefs["game_apps"], 0),
            "reset_appearance" => out.line("Оформление по умолчанию"),
            "preferences" => {
                if let Ok(Value::Object(patch)) = serde_json::from_str(raw) {
                    for (k, value) in patch {
                        if k == "integrations"
                            && let Some(apps) = value.as_object()
                        {
                            for app in apps.keys() {
                                config_item(out, app, &prefs[&k][app], 0);
                            }
                        } else {
                            config_item(out, &k, &prefs[&k], 0);
                        }
                    }
                }
            }
            _ => config_item(out, key, &cfg[*key], 0),
        }
        return;
    }
    out.section("Настройки Hoshira");
    if let Some(fields) = cfg.as_object() {
        for (key, v) in fields {
            if key != "preferences" && key != "version" {
                config_item(out, key, v, 0);
            }
        }
    }
    if let Some(fields) = cfg["preferences"].as_object() {
        let mut rows: Vec<_> = fields.iter().collect();
        rows.sort_by_key(|(key, _)| (category(key), label(key)));
        let mut previous = "";
        for (key, value) in rows {
            let group = category(key);
            if previous != group {
                out.section(group);
                previous = group;
            }
            config_item(out, key, value, 0);
        }
    }
}

fn doctor(out: &mut View, r: &Value) {
    let core = &r["core"];
    let env = &r["environment"];
    out.section("Диагностика Hoshira");
    if core.is_object() {
        let compatibility = &r["compatibility"];
        out.field(
            "Ядро",
            format!(
                "{} · PID {} · подключений {}",
                text(&core["version"]),
                scalar(&core["pid"]),
                scalar(&core["watchers"])
            ),
        );
        out.field(
            "API ядра",
            format!(
                "{} · CLI {} · {}",
                scalar(&compatibility["core_api"]),
                scalar(&compatibility["cli_api"]),
                if compatibility["matched"] == true {
                    "совместимы"
                } else {
                    "обновите ядро или CLI"
                }
            ),
        );
        let startup = match core["startup"].as_str() {
            Some("created") => "созданы",
            Some("loaded") => "загружены",
            Some("recovered") => "восстановлены из копии",
            _ => "нет данных",
        };
        out.field(
            "Настройки",
            format!("{} · {startup}", text(&core["config_path"])),
        );
        out.field("Сокет", text(&core["socket"]));
        if let Some(name) = core["compositor"].as_str() {
            out.field("Композитор", name);
            out.field("Данные рабочего стола", scalar(&core["desktop_connected"]));
        } else {
            out.field("Подключение к Niri", scalar(&core["niri"]));
        }
    } else {
        out.field("Ядро", "нет связи · проверьте hoshira status core");
    }
    out.field("Wayland", text(&env["wayland"]));
    out.field(
        "Портал ScreenCast",
        match env["screencast_portal"].as_bool() {
            Some(true) => "интерфейс доступен",
            Some(false) if core["compositor"] == "umbriel" => {
                "нет интерфейса · проверьте xdg-desktop-portal-umbriel"
            }
            Some(false) => "нет интерфейса · в Niri/Biri проверьте xdg-desktop-portal-gnome",
            None => "нет данных",
        },
    );
    for (key, name) in [
        ("quickshell", "Quickshell"),
        ("managed_quickshell", "Quickshell Hoshira"),
    ] {
        let q = &env[key];
        if !q.is_object() {
            out.field(name, "не найден");
            continue;
        }
        out.field(
            name,
            format!("{} · {}", text(&q["version"]), text(&q["binary"])),
        );
        let qt = &q["qt"];
        if qt.is_object() {
            out.field(
                "  Qt",
                format!(
                    "{} · сборка {} · {}",
                    text(&qt["runtime"]),
                    text(&qt["built"]),
                    if qt["compatible"] == true {
                        "совпадают"
                    } else {
                        "требуется пересборка"
                    }
                ),
            );
        }
    }
    for (key, title) in [("services", "Службы D-Bus"), ("tools", "Утилиты")] {
        if let Some(map) = env[key].as_object() {
            out.section(title);
            for (name, found) in map {
                out.field(name, scalar(found));
            }
        }
    }
}

fn state(s: &str) -> &str {
    match s {
        "active" => "работает",
        "inactive" => "остановлена",
        "failed" => "сбой",
        "activating" => "запускается",
        "deactivating" => "останавливается",
        "reloading" => "перезагружается",
        "missing" | "not-found" => "не установлена",
        "unknown" => "нет данных",
        _ => s,
    }
}

fn services(out: &mut View, r: &Value) {
    out.section("Службы Hoshira");
    if r["available"] == false {
        out.line("Пользовательский systemd недоступен");
    } else if let Some(map) = r["services"].as_object() {
        for (unit, service) in map {
            let mut details = if service["LoadState"] == "not-found" {
                state("not-found").into()
            } else {
                state(text(&service["ActiveState"])).to_owned()
            };
            if let Some(pid) = service["MainPID"]
                .as_str()
                .filter(|s| !s.is_empty() && *s != "0")
            {
                details.push_str(&format!(" · PID {pid}"));
            }
            if let Some(result) = service["Result"]
                .as_str()
                .filter(|s| !s.is_empty() && *s != "success")
            {
                details.push_str(&format!(" · {result}"));
            }
            out.field(unit, details);
        }
        out.field("Связь с ядром", scalar(&r["connected"]));
    } else {
        for service in list(&r["services"]) {
            let mut details = state(text(&service["state"])).to_owned();
            match service["enabled"].as_str() {
                Some("enabled") => details.push_str(" · автозапуск включён"),
                Some("disabled") => details.push_str(" · автозапуск выключен"),
                Some("masked") => details.push_str(" · заблокирована"),
                _ => (),
            }
            if let Some(reason) = service["result"]
                .as_str()
                .filter(|s| !s.is_empty() && *s != "success")
            {
                details.push_str(&format!(" · {reason}"));
            }
            out.field(text(&service["title"]), details);
        }
        if list(&r["services"]).is_empty() {
            out.line("Службы не найдены");
        }
    }
}

fn metric(v: &Value, unit: &str) -> String {
    v.as_f64()
        .map_or_else(|| "нет данных".into(), |x| format!("{x:.1} {unit}"))
}

fn performance(out: &mut View, r: &Value) {
    let samples = list(&r["performance"]);
    let Some(last) = samples.last() else {
        out.section("Нагрузка системы");
        out.line("Замеров пока нет");
        return;
    };
    out.section(format!("Нагрузка системы · замеров {}", samples.len()));
    for (key, label) in [("cpu", "Процессор"), ("gpu", "Видеокарта")] {
        let mut parts = vec![];
        if let Some(name) = last[format!("{key}_name")]
            .as_str()
            .filter(|n| !n.is_empty())
        {
            parts.push(name.to_owned());
        }
        parts.push(metric(&last[key], "%"));
        let temperature = &last[format!("{key}_temp")];
        if temperature.is_number() {
            parts.push(metric(temperature, "°C"));
        }
        if samples.len() > 1
            && let Some(peak) = samples
                .iter()
                .filter_map(|row| row[key].as_f64())
                .reduce(f64::max)
        {
            parts.push(format!("пик {peak:.1} %"));
        }
        out.field(label, parts.join(" · "));
    }
    for (key, label) in [("ram", "Память"), ("vram", "Видеопамять")] {
        let memory = &last[key];
        match (memory["used"].as_f64(), memory["total"].as_f64()) {
            (Some(used), Some(total)) if total > 0. => out.field(
                label,
                format!(
                    "{:.2} из {:.2} ГиБ · {:.1} %",
                    used / 1073741824.,
                    total / 1073741824.,
                    used * 100. / total
                ),
            ),
            _ => out.field(label, "нет данных"),
        }
    }
}

fn processes(out: &mut View, r: &Value) {
    let (name, unit) = if r["unit"] == "%" {
        ("Процессы по нагрузке на CPU", "%")
    } else {
        ("Процессы по расходу памяти", "МиБ")
    };
    out.section(name);
    if list(&r["processes"]).is_empty() {
        out.line("Нет данных о процессах");
    }
    for p in list(&r["processes"]) {
        let mut name = text(&p["name"]).to_owned();
        if let Some(n) = p["count"].as_u64().filter(|n| *n > 1) {
            name.push_str(&format!(" × {n}"));
        }
        out.field(&name, metric(&p["value"], unit));
    }
}

fn updates(out: &mut View, r: &Value) {
    out.section("Обновления");
    for (key, name) in [
        ("hoshira", "Hoshira"),
        ("pacman", "Система"),
        ("aur", "AUR"),
    ] {
        let source = &r["sources"][key];
        let mut state = match source["state"].as_str() {
            Some("current") => "актуально",
            Some("available") => "есть обновления",
            Some("local_ahead") => "локальная ветка впереди",
            Some("diverged") => "ветки разошлись",
            Some("different") => "версии различаются",
            Some("error") => "ошибка проверки",
            _ => "нет данных",
        }
        .to_owned();
        let items = list(&source["items"]);
        if !items.is_empty() {
            state.push_str(&format!(" · пакетов {}", items.len()));
        }
        if source["stale"] == true && source["checked_at"].is_number() {
            state.push_str(" · устаревшие данные");
        }
        out.field(name, state);
        if let Some(error) = source["error"]["message"].as_str() {
            out.line(format!("  {error}"));
        }
        if key == "hoshira" && source["current"].as_str().is_some_and(|s| !s.is_empty()) {
            out.field(
                "  Коммиты",
                format!(
                    "локально {:.10} · main {:.10}",
                    text(&source["current"]),
                    text(&source["latest"])
                ),
            );
        }
        for item in items {
            out.field(
                &format!("  {}", text(&item["name"])),
                format!("{} → {}", text(&item["current"]), text(&item["latest"])),
            );
        }
    }
}

fn models(out: &mut View, args: &[&str], r: &Value) {
    out.section(match args {
        [_, "install", id] => format!("Модель {id} установлена"),
        [_, "remove", id] => format!("Модель {id} удалена из Hoshira"),
        _ => "Языковые модели".into(),
    });
    if list(&r["models"]).is_empty() {
        out.line("Список моделей пуст");
    }
    for m in list(&r["models"]) {
        let status = if m["installed"] != true {
            "не установлена"
        } else if m["managed"] == true {
            "установлена в Hoshira"
        } else {
            "системная"
        };
        let kind = if m["kind"] == "ocr" {
            "OCR"
        } else {
            "Перевод"
        };
        out.field(
            &format!("{kind} · {}", text(&m["id"])),
            format!(
                "{} · {:.1} МиБ · {status}",
                text(&m["title"]),
                m["bytes"].as_f64().unwrap_or_default() / 1048576.
            ),
        );
    }
    if let Some(error) = r["runtime_error"].as_str().filter(|s| !s.is_empty()) {
        out.line(error);
    } else if let Some(bytes) = r["runtime_bytes"].as_u64().filter(|n| *n > 0) {
        out.line(format!(
            "При первой установке перевода движок займёт ещё {:.1} МиБ",
            bytes as f64 / 1048576.
        ));
    }
}

fn integrations(out: &mut View, args: &[&str], r: &Value) {
    match args {
        [_, "list"] => {
            out.section("Доступность интеграций");
            if let Some(apps) = r["installed"].as_object() {
                for (app, installed) in apps {
                    out.field(label(app), scalar(installed));
                }
            }
            out.section("Оформление системы");
            out.field(
                "Тема портала",
                match r["portal"].as_str() {
                    Some("light") => "светлая",
                    Some("dark") => "тёмная",
                    Some("default") => "по умолчанию",
                    _ => "нет данных",
                },
            );
            out.field(
                "Курсор",
                format!("{} · {} px", text(&r["cursor"]), scalar(&r["cursor_size"])),
            );
            out.field("Значки", text(&r["icons_current"]));
            for (key, title) in [("cursors", "Темы курсоров"), ("icons", "Темы значков")]
            {
                let values = list(&r[key]);
                if !values.is_empty() {
                    out.section(title);
                    for item in values {
                        out.line(text(item));
                    }
                }
            }
        }
        [_, "preview", app, ..] => {
            out.section(format!("План изменений · {}", label(app)));
            let files = list(&r["files"]);
            if files.is_empty() {
                out.line("Нет изменений");
            }
            for file in files {
                out.line(text(file));
            }
        }
        _ => {
            if let Some(issues) = r["issues"].as_object().filter(|s| !s.is_empty()) {
                out.section("Ошибки синхронизации");
                for (key, issue) in issues {
                    out.field(label(key), text(issue));
                }
            } else {
                out.section("Интеграции синхронизированы");
            }
        }
    }
}

fn core_result(out: &mut View, r: &Value) {
    if r["pid"].is_number() {
        out.field("PID ядра", scalar(&r["pid"]));
    }
    if r["binary"].is_string() {
        out.field("Исполняемый файл", text(&r["binary"]));
    }
    if r["transferred"].is_boolean() {
        out.field("Состояние перенесено", scalar(&r["transferred"]));
    }
}

pub fn render(args: &[&str], r: &Value) -> Option<String> {
    let mut out = View::default();
    match args {
        ["config", ..] => config(&mut out, args, r),
        ["doctor"] => doctor(&mut out, r),
        ["status" | "diagnostics", ..] => services(&mut out, r),
        ["game", ..] => {
            out.section("Игровой режим");
            out.field("Режим", mode(text(&r["mode"])));
            out.field("Активен", scalar(&r["active"]));
            if r["returning"] == true {
                out.line("Ожидается возврат к обычному режиму");
            }
            for source in list(&r["sources"]) {
                out.field("Приложение", text(source));
            }
        }
        ["performance"] => performance(&mut out, r),
        ["performance", "top", _] => processes(&mut out, r),
        ["logs", ..] => {
            out.section("Журнал Hoshira");
            let lines = list(&r["lines"]);
            if lines.is_empty() || (lines.len() == 1 && lines[0] == "-- No entries --") {
                out.line("Записей нет");
            } else {
                for line in lines {
                    out.line(text(line));
                }
            }
        }
        ["rebuild"] => {
            out.section("Ядро и интерфейс обновлены");
            core_result(&mut out, r);
        }
        [action @ ("start" | "stop" | "restart" | "reload"), ..] => {
            out.section(match *action {
                "start" => "Запуск выполнен",
                "stop" => "Остановка выполнена",
                "restart" => "Перезапуск выполнен",
                _ => "Интерфейс перезагружен",
            });
            for unit in list(&r["units"]) {
                out.line(text(unit));
            }
            core_result(&mut out, r);
        }
        ["upgrade", "hoshira", ..] if r["changed"] == false => {
            out.section("Hoshira уже обновлена до последней версии")
        }
        ["upgrade", "hoshira", ..] => {
            out.section("Hoshira обновлена");
            out.field("Коммит", text(&r["commit"]));
            core_result(&mut out, &r["core"]);
        }
        ["upgrade", "system", ..] => out.section("Системные пакеты обновлены"),
        ["upgrade", "all", ..] => out.section("Системные пакеты и AUR обновлены"),
        ["updates", ..] => updates(&mut out, r),
        ["models", ..] => models(&mut out, args, r),
        ["translate", ..] => return Some(text(&r["text"]).to_owned()),
        ["integrations", ..] => integrations(&mut out, args, r),
        _ => return None,
    }
    Some(out.0.join("\n"))
}
