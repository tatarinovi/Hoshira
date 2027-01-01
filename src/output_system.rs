//! Terminal views for settings, maintenance and system information.
use crate::i18n as tr;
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
        Value::Bool(true) => tr::YES.into(),
        Value::Bool(false) => tr::NO.into(),
        Value::Number(n) => n.to_string(),
        _ => text(value).into(),
    }
}

fn mode(raw: &str) -> &str {
    match raw {
        "auto" => tr::MODE_AUTOMATIC,
        "on" => tr::ENABLED,
        "off" => tr::MODE_OFF,
        other => other,
    }
}

fn label(key: &str) -> &str {
    match key {
        "surface_opacity" => tr::OPACITY,
        "ai_usage_enabled" => tr::SETTING_AI_USAGE_ENABLED,
        "ai_chatgpt" => tr::SETTING_AI_CHATGPT,
        "ai_openrouter" => tr::SETTING_AI_OPENROUTER,
        "ai_usage_percent" => tr::SETTING_AI_USAGE_PERCENT,
        "ai_usage_minutes" => tr::SETTING_AI_USAGE_MINUTES,
        "show_seconds" => tr::SETTING_SHOW_SECONDS,
        "do_not_disturb" => tr::SETTING_DO_NOT_DISTURB,
        "layouts" => tr::SETTING_LAYOUTS,
        "panel_mode" => tr::SETTING_PANEL_MODE,
        "line_layouts" => tr::SETTING_LINE_LAYOUTS,
        "line_favorites" => tr::SETTING_LINE_FAVORITES,
        "panel_style" => tr::SETTING_PANEL_STYLE,
        "wallpapers" => tr::SETTING_WALLPAPERS,
        "overview_blur" => tr::SETTING_OVERVIEW_BLUR,
        "fonts" => tr::SETTING_FONTS,
        "ui" => tr::SETTING_UI,
        "mono" => tr::SETTING_MONO,
        "heading" => tr::SETTING_HEADING,
        "numbers" => tr::SETTING_NUMBERS,
        "top_left" => tr::SETTING_TOP_LEFT,
        "top_center" => tr::SETTING_TOP_CENTER,
        "top_right" => tr::SETTING_TOP_RIGHT,
        "bottom_left" => tr::SETTING_BOTTOM_LEFT,
        "bottom_center" => tr::SETTING_BOTTOM_CENTER,
        "bottom_right" => tr::SETTING_BOTTOM_RIGHT,
        "*" => tr::DEFAULT,
        "game_mode" => tr::SETTING_GAME_MODE,
        "game_apps" => tr::SETTING_GAME_APPS,
        "game_scope" => tr::SETTING_GAME_SCOPE,
        "game_pause_sound" => tr::SETTING_GAME_PAUSE_SOUND,
        "game_pause_motion" => tr::SETTING_GAME_PAUSE_MOTION,
        "game_pause_notifications" => tr::SETTING_GAME_PAUSE_NOTIFICATIONS,
        "game_pause_visualizers" => tr::SETTING_GAME_PAUSE_VISUALIZERS,
        "integrations" => tr::SETTING_INTEGRATIONS,
        "activity_tracking" => tr::SETTING_ACTIVITY_TRACKING,
        "mic_ducking" => tr::SETTING_MIC_DUCKING,
        "auto_width" => tr::SETTING_AUTO_WIDTH,
        "pinned_sessions" => tr::SETTING_PINNED_SESSIONS,
        "opencode_model" => tr::SETTING_OPENCODE_MODEL,
        "opencode_activity" => tr::SETTING_OPENCODE_ACTIVITY,
        "island" => tr::SETTING_ISLAND,
        "order" => tr::SETTING_ORDER,
        "hidden" => tr::SETTING_HIDDEN,
        "cycle_seconds" => tr::SETTING_CYCLE_SECONDS,
        "compact_player" => tr::SETTING_COMPACT_PLAYER,
        "pause_seconds" => tr::SETTING_PAUSE_SECONDS,
        "meeting_minutes" => tr::SETTING_MEETING_MINUTES,
        "shelf_middle" => tr::SETTING_SHELF_MIDDLE,
        "pinned_models" => tr::SETTING_PINNED_MODELS,
        "recent_models" => tr::SETTING_RECENT_MODELS,
        "hidden_indicators" => tr::SETTING_HIDDEN_INDICATORS,
        "indicator_order" => tr::SETTING_INDICATOR_ORDER,
        "widgets" => tr::SETTING_WIDGETS,
        "calendar" => tr::SETTING_CALENDAR,
        "clipboard_history" => tr::SETTING_CLIPBOARD_HISTORY,
        "privacy" => tr::SETTING_PRIVACY,
        "enabled" => tr::SETTING_ENABLED,
        "notifications" => tr::SETTING_NOTIFICATIONS,
        "clipboard" => tr::SETTING_CLIPBOARD,
        "notes" => tr::SETTING_NOTES,
        "naomi" => tr::NAOMI,
        "lyrics_lrclib" => tr::SETTING_LYRICS_LRCLIB,
        "weather_city" => tr::SETTING_WEATHER_CITY,
        "primary_output" => tr::SETTING_PRIMARY_OUTPUT,
        "naomi_3d" => tr::SETTING_NAOMI_3D,
        "outfit" => tr::SETTING_OUTFIT,
        "ears" => tr::SETTING_EARS,
        "clips" => tr::SETTING_CLIPS,
        "headphones" => tr::SETTING_HEADPHONES,
        "ornaments" => tr::SETTING_ORNAMENTS,
        "naomi_enabled" => tr::SETTING_NAOMI_ENABLED,
        "naomi_output" => tr::SETTING_NAOMI_OUTPUT,
        "naomi_dock_left" => tr::SETTING_NAOMI_DOCK_LEFT,
        "naomi_scale" => tr::SETTING_NAOMI_SCALE,
        "naomi_base" => tr::SETTING_NAOMI_BASE,
        "naomi_outfit" => tr::SETTING_NAOMI_OUTFIT,
        "naomi_upper" => tr::SETTING_NAOMI_UPPER,
        "naomi_ears" => tr::SETTING_NAOMI_EARS,
        "naomi_headphones" => tr::SETTING_NAOMI_HEADPHONES,
        "naomi_hide_fullscreen" => tr::SETTING_NAOMI_HIDE_FULLSCREEN,
        "wireguard_uuid" => tr::SETTING_WIREGUARD_UUID,
        "cursor_motion_blur" => tr::SETTING_CURSOR_MOTION_BLUR,
        "switcher" => tr::SETTING_SWITCHER,
        "thumbnail_scale" => tr::SETTING_THUMBNAIL_SCALE,
        "magnifier" => tr::SETTING_MAGNIFIER,
        "osd" => tr::SETTING_OSD,
        "zoom" => tr::SETTING_ZOOM,
        "size" => tr::SIZE,
        "shape" => tr::SETTING_SHAPE,
        "crisp" => tr::SETTING_CRISP,
        "clock_12h" => tr::SETTING_CLOCK_12H,
        "date_format" => tr::SETTING_DATE_FORMAT,
        "current_workspace_only" => tr::SETTING_CURRENT_WORKSPACE_ONLY,
        "record_launches" => tr::HEADING_LAUNCHES,
        "hidden_tray" => tr::SETTING_HIDDEN_TRAY,
        "notice_rules" => tr::SETTING_NOTICE_RULES,
        "notice_sound" => tr::SETTING_NOTICE_SOUND,
        "persist_notifications" => tr::SETTING_PERSIST_NOTIFICATIONS,
        "quiet_until_ms" => tr::SETTING_QUIET_UNTIL,
        "retention_minutes" => tr::SETTING_RETENTION_MINUTES,
        "quiet_schedule" => tr::SETTING_QUIET_SCHEDULE,
        "quiet_start" => tr::SETTING_QUIET_START,
        "quiet_end" => tr::SETTING_QUIET_END,
        "night_mode" => tr::SETTING_NIGHT_MODE,
        "night_filter" => tr::SETTING_NIGHT_FILTER,
        "night_kelvin" => tr::SETTING_NIGHT_KELVIN,
        "night_start" => tr::SETTING_NIGHT_START,
        "night_end" => tr::SETTING_NIGHT_END,
        "night_transition" => tr::SETTING_NIGHT_TRANSITION,
        "idle_lock_minutes" => tr::SETTING_IDLE_LOCK_MINUTES,
        "idle_screen_minutes" => tr::SETTING_IDLE_SCREEN_MINUTES,
        "idle_sleep_minutes" => tr::SETTING_IDLE_SLEEP_MINUTES,
        "update_interval_hours" => tr::SETTING_UPDATE_INTERVAL_HOURS,
        "update_aur" => tr::SETTING_UPDATE_AUR,
        "attachment_limit_mb" => tr::SETTING_ATTACHMENT_LIMIT_MB,
        "recording" => tr::SETTING_RECORDING,
        "format" => tr::SETTING_FORMAT,
        "fps" => tr::SETTING_FPS,
        "shot_weight" => tr::SETTING_SHOT_WEIGHT,
        "shot_color" => tr::SETTING_SHOT_COLOR,
        "theme" => tr::SETTING_THEME,
        "theme_mode" => tr::SETTING_THEME_MODE,
        "light_start" => tr::SETTING_LIGHT_START,
        "dark_start" => tr::SETTING_DARK_START,
        "accent" => tr::SETTING_ACCENT,
        "auto_accent" => tr::SETTING_AUTO_ACCENT,
        "tint" => tr::SETTING_TINT,
        "auto_tint" => tr::SETTING_AUTO_TINT,
        "text_size" => tr::SETTING_TEXT_SIZE,
        "spacing" => tr::SETTING_SPACING,
        "radius" => tr::SETTING_RADIUS,
        "motion" => tr::SETTING_MOTION,
        "motion_durations" => tr::SETTING_MOTION_DURATIONS,
        "hover_ms" => tr::SETTING_HOVER_MS,
        "fox_tracking" => tr::SETTING_FOX_TRACKING,
        "recent_first" => tr::SETTING_RECENT_FIRST,
        "tray_all" => tr::SETTING_TRAY_ALL,
        "task_width" => tr::SETTING_TASK_WIDTH,
        "banner_seconds" => tr::SETTING_BANNER_SECONDS,
        "gallery_folder" => tr::SETTING_GALLERY_FOLDER,
        "rotation_folder" => tr::SETTING_ROTATION_FOLDER,
        "rotation_minutes" => tr::SETTING_ROTATION_MINUTES,
        "system" => tr::SETTING_SYSTEM,
        "frame" => tr::SETTING_FRAME,
        "logo" => tr::SETTING_LOGO,
        "opacity" => tr::OPACITY,
        "cursor" => tr::SETTING_CURSOR,
        "cursor_size" => tr::SETTING_CURSOR_SIZE,
        "icons" => tr::SETTING_ICONS,
        "banner" => tr::SETTING_BANNER,
        "sound" => tr::HEADING_AUDIO,
        "history" => tr::HEADING_HISTORY,
        "progress" => tr::SETTING_PROGRESS,
        "url" => tr::SETTING_URL,
        "user" => tr::SETTING_USER,
        "kind" => tr::SETTING_KIND,
        "width" => tr::WIDTH,
        "height" => tr::HEIGHT,
        "text" => tr::SETTING_TEXT,
        "locked" => tr::SETTING_LOCKED,
        "show_date" => tr::SETTING_SHOW_DATE,
        "show_weekday" => tr::SETTING_SHOW_WEEKDAY,
        "local_contrast" => tr::SETTING_LOCAL_CONTRAST,
        "visualizer_style" => tr::SETTING_VISUALIZER_STYLE,
        "full_width" => tr::SETTING_FULL_WIDTH,
        "gain" => tr::STRENGTH,
        "smoothing" => tr::SETTING_SMOOTHING,
        "angle" => tr::SETTING_ANGLE,
        "gradient" => tr::SETTING_GRADIENT,
        "idle_wave" => tr::SETTING_IDLE_WAVE,
        _ => key,
    }
}

fn setting(key: &str, v: &Value) -> String {
    if let Some(s) = v.as_str() {
        return match (key, s) {
            ("game_mode", mode_name) => mode(mode_name),
            ("game_scope", "game") => tr::OPTION_GAME_OUTPUT,
            ("game_scope", "all") => tr::OPTION_ALL_OUTPUTS,
            ("theme", "light") => tr::OPTION_LIGHT,
            ("theme", "dark") => tr::OPTION_DARK,
            ("theme_mode", "manual") => tr::OPTION_MANUAL,
            ("theme_mode", "wallpaper") => tr::OPTION_WALLPAPER,
            ("theme_mode" | "night_mode", "schedule") => tr::OPTION_SCHEDULE,
            ("night_mode", "on") => tr::ENABLED,
            ("night_mode", "off") => tr::MODE_OFF,
            ("night_filter", "warm") => tr::OPTION_WARM,
            ("night_filter", "mono") => tr::OPTION_GRAYSCALE,
            ("shape", "circle") => tr::OPTION_CIRCLE,
            ("shape", "square") => tr::OPTION_SQUARE,
            ("panel_style", "capsules") => tr::OPTION_CAPSULES,
            ("panel_style", "solid") => tr::OPTION_SOLID,
            ("shot_color", "") => tr::OPTION_SYSTEM_ACCENT,
            ("kind", "clock") => tr::OPTION_CLOCK,
            ("kind", "calendar") => tr::OPTION_CALENDAR,
            ("kind", "weather") => tr::OPTION_WEATHER,
            ("kind", "visualizer") => tr::OPTION_VISUALIZER,
            ("kind", "note") => tr::OPTION_NOTE,
            ("text", "") => "—",
            ("text", _) => tr::OPTION_HIDDEN,
            ("url" | "user", _) => tr::OPTION_CUSTOM,
            ("primary_output", "") => tr::OPTION_FOCUSED,
            ("naomi_output", "") => tr::OPTION_STARTUP_OUTPUT,
            ("outfit", "eclipse") => "Eclipse",
            ("outfit", "nova") => "Nova",
            ("outfit", "lunaria") => "Lunaria",
            ("outfit", "afterglow") => "Afterglow",
            ("outfit", "auto") => tr::SETTING_SCHEDULED,
            ("naomi_outfit", "cargo") => tr::OUTFIT_CARGO,
            ("naomi_outfit", "iris") => tr::OUTFIT_IRIS,
            ("naomi_upper", "top") => tr::OUTFIT_TOP,
            ("naomi_upper", "tank") => tr::OUTFIT_TANK,
            ("format", "mkv") => "MKV",
            ("format", "mp4") => "MP4",
            ("format", "webm") => "WebM",
            ("date_format", "short") => tr::DATE_SHORT,
            ("date_format", "numeric") => tr::DATE_NUMERIC,
            ("date_format", "weekday") => tr::DATE_WEEKDAY,
            ("date_format", "iso") => "ISO",
            _ => text(v),
        }
        .into();
    }
    if let Some(n) = v.as_u64() {
        return match key {
            "night_kelvin" => format!(tr::template!(unit_kelvin), n = n),
            "night_transition" => format!(tr::template!(unit_minutes), n = n),
            "light_start" | "dark_start" | "quiet_start" | "quiet_end" | "night_start"
            | "night_end" => {
                format!("{:02}:{:02}", n / 60, n % 60)
            }
            "surface_opacity" | "opacity" | "motion" | "naomi_scale" | "zoom"
            | "thumbnail_scale" => format!("{n} %"),
            "hover_ms" => format!(tr::template!(unit_milliseconds), n = n),
            "banner_seconds" | "cycle_seconds" | "pause_seconds" => {
                format!(tr::template!(unit_seconds), n = n)
            }
            "attachment_limit_mb" => format!(tr::template!(unit_megabytes), n = n),
            "fps" => format!(tr::template!(unit_fps), n = n),
            "update_interval_hours" if n == 0 => tr::OPTION_MANUAL.into(),
            "update_interval_hours" => format!(tr::template!(unit_every_hours), n = n),
            "retention_minutes" if n == 0 => tr::OPTION_DEFAULT.into(),
            "quiet_until_ms" if n == 0 => tr::OPTION_QUIET_OFF.into(),
            key if key.ends_with("_minutes") && n == 0 => tr::OPTION_OFF.into(),
            key if key.ends_with("_minutes") => format!(tr::template!(unit_minutes), n = n),
            "cursor_size" if n == 0 => tr::OPTION_SYSTEM.into(),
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
            tr::NO.into()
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
        | "switcher" => tr::CATEGORY_APPEARANCE,
        "activity_tracking" | "mic_ducking" | "auto_width" | "primary_output"
        | "gallery_folder" | "rotation_folder" | "rotation_minutes" | "widgets"
        | "weather_city" | "calendar" | "clock_12h" | "date_format" | "island" => {
            tr::HEADING_DESKTOP
        }
        "notice_rules"
        | "notice_sound"
        | "quiet_schedule"
        | "quiet_start"
        | "quiet_end"
        | "retention_minutes"
        | "banner_seconds"
        | "persist_notifications"
        | "quiet_until_ms" => tr::SETTING_NOTIFICATIONS,
        "opencode_model" | "opencode_activity" | "recent_models" | "pinned_models"
        | "pinned_sessions" => "OpenCode",
        "shot_color"
        | "shot_weight"
        | "recording"
        | "attachment_limit_mb"
        | "clipboard_history"
        | "privacy" => tr::CATEGORY_CAPTURE,
        k if k.starts_with("game_") => tr::CATEGORY_GAMES,
        k if k.starts_with("night_") => tr::SETTING_NIGHT_MODE,
        k if k.starts_with("naomi_") => tr::NAOMI,
        k if k.starts_with("idle_")
            || k.starts_with("update_")
            || matches!(k, "integrations" | "wireguard_uuid") =>
        {
            tr::CATEGORY_SYSTEM
        }
        _ => tr::CATEGORY_PANELS,
    }
}

fn config(out: &mut View, args: &[&str], r: &Value) {
    let cfg = &r["config"];
    if let ["config", "set", key, raw] = args {
        out.section(if r["changed"] == true {
            tr::SETTINGS_SAVED
        } else {
            tr::SETTINGS_UNCHANGED
        });
        let prefs = &cfg["preferences"];
        match *key {
            "game_rule" => config_item(out, "game_apps", &prefs["game_apps"], 0),
            "reset_appearance" => out.line(tr::SETTINGS_DEFAULT_APPEARANCE),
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
    out.section(tr::SETTINGS_TITLE);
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
    out.section(tr::DIAGNOSTICS_TITLE);
    if core.is_object() {
        let compatibility = &r["compatibility"];
        out.field(
            tr::DIAGNOSTICS_CORE,
            format!(
                tr::template!(diagnostics_core_status),
                text(&core["version"]),
                scalar(&core["pid"]),
                scalar(&core["watchers"])
            ),
        );
        out.field(
            tr::DIAGNOSTICS_CORE_API,
            format!(
                "{} · CLI {} · {}",
                scalar(&compatibility["core_api"]),
                scalar(&compatibility["cli_api"]),
                if compatibility["matched"] == true {
                    tr::DIAGNOSTICS_COMPATIBLE
                } else {
                    tr::DIAGNOSTICS_UPDATE_REQUIRED
                }
            ),
        );
        let startup = match core["startup"].as_str() {
            Some("created") => tr::DIAGNOSTICS_CREATED,
            Some("loaded") => tr::DIAGNOSTICS_LOADED,
            Some("recovered") => tr::DIAGNOSTICS_RESTORED,
            _ => tr::NO_DATA,
        };
        out.field(
            tr::DIAGNOSTICS_SETTINGS,
            format!("{} · {startup}", text(&core["config_path"])),
        );
        out.field(tr::DIAGNOSTICS_SOCKET, text(&core["socket"]));
        if let Some(name) = core["compositor"].as_str() {
            out.field(tr::DIAGNOSTICS_COMPOSITOR, name);
            out.field(tr::DIAGNOSTICS_DESKTOP, scalar(&core["desktop_connected"]));
        } else {
            out.field(tr::DIAGNOSTICS_NIRI, scalar(&core["niri"]));
        }
    } else {
        out.field(tr::DIAGNOSTICS_CORE, tr::DIAGNOSTICS_DISCONNECTED);
    }
    out.field("Wayland", text(&env["wayland"]));
    out.field(
        tr::DIAGNOSTICS_SCREENCAST,
        match env["screencast_portal"].as_bool() {
            Some(true) => tr::DIAGNOSTICS_AVAILABLE,
            Some(false) if core["compositor"] == "umbriel" => {
                tr::DIAGNOSTICS_UMBRIEL_PORTAL_MISSING
            }
            Some(false) => tr::DIAGNOSTICS_NIRI_PORTAL_MISSING,
            None => tr::NO_DATA,
        },
    );
    for (key, name) in [
        ("quickshell", "Quickshell"),
        ("managed_quickshell", "Quickshell Hoshira"),
    ] {
        let q = &env[key];
        if !q.is_object() {
            out.field(name, tr::DIAGNOSTICS_MISSING);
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
                    tr::template!(diagnostics_build),
                    text(&qt["runtime"]),
                    text(&qt["built"]),
                    if qt["compatible"] == true {
                        tr::DIAGNOSTICS_MATCHES
                    } else {
                        tr::DIAGNOSTICS_REBUILD_REQUIRED
                    }
                ),
            );
        }
    }
    for (key, title) in [
        ("services", tr::DIAGNOSTICS_DBUS),
        ("tools", tr::DIAGNOSTICS_TOOLS),
    ] {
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
        "active" => tr::SERVICE_ACTIVE,
        "inactive" => tr::SERVICE_INACTIVE,
        "failed" => tr::SERVICE_FAILED,
        "activating" => tr::SERVICE_ACTIVATING,
        "deactivating" => tr::SERVICE_DEACTIVATING,
        "reloading" => tr::SERVICE_RELOADING,
        "missing" | "not-found" => tr::SERVICE_MISSING,
        "unknown" => tr::NO_DATA,
        _ => s,
    }
}

fn services(out: &mut View, r: &Value) {
    out.section(tr::SERVICE_TITLE);
    if r["available"] == false {
        out.line(tr::SERVICE_SYSTEMD_UNAVAILABLE);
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
        out.field(tr::SERVICE_CORE_CONNECTION, scalar(&r["connected"]));
    } else {
        for service in list(&r["services"]) {
            let mut details = state(text(&service["state"])).to_owned();
            match service["enabled"].as_str() {
                Some("enabled") => details.push_str(tr::SERVICE_AUTOSTART_ENABLED),
                Some("disabled") => details.push_str(tr::SERVICE_AUTOSTART_DISABLED),
                Some("masked") => details.push_str(tr::SERVICE_BLOCKED),
                _ => (),
            }
            if let Some(reason) = service["result"]
                .as_str()
                .filter(|s| !s.is_empty() && *s != "success")
            {
                details.push_str(&format!(" · {reason}"));
            }
            if let Some(percent) = service["cpu_percent"].as_f64() {
                details.push_str(&format!(" · CPU {percent:.1}%"));
            }
            if let Some(bytes) = service["memory_bytes"].as_u64() {
                details.push_str(&format!(
                    " · {:.1} {}",
                    bytes as f64 / 1048576.,
                    tr::PERFORMANCE_MIB
                ));
            }
            out.field(text(&service["title"]), details);
        }
        if list(&r["services"]).is_empty() {
            out.line(tr::SERVICE_NONE);
        }
    }
}

fn metric(v: &Value, unit: &str) -> String {
    v.as_f64()
        .map_or_else(|| tr::NO_DATA.into(), |x| format!("{x:.1} {unit}"))
}

fn performance(out: &mut View, r: &Value) {
    let samples = list(&r["performance"]);
    let Some(last) = samples.last() else {
        out.section(tr::PERFORMANCE_TITLE);
        out.line(tr::PERFORMANCE_EMPTY);
        return;
    };
    out.section(format!(tr::template!(performance_samples), samples.len()));
    for (key, label) in [
        ("cpu", tr::PERFORMANCE_PROCESSOR),
        ("gpu", tr::PERFORMANCE_GPU),
    ] {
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
            parts.push(format!(tr::template!(performance_peak), peak = peak));
        }
        out.field(label, parts.join(" · "));
    }
    for (key, label) in [
        ("ram", tr::PERFORMANCE_MEMORY),
        ("vram", tr::PERFORMANCE_VIDEO_MEMORY),
    ] {
        let memory = &last[key];
        match (memory["used"].as_f64(), memory["total"].as_f64()) {
            (Some(used), Some(total)) if total > 0. => out.field(
                label,
                format!(
                    tr::template!(performance_memory_usage),
                    used / 1073741824.,
                    total / 1073741824.,
                    used * 100. / total
                ),
            ),
            _ => out.field(label, tr::NO_DATA),
        }
    }
}

fn processes(out: &mut View, r: &Value) {
    let (name, unit) = if r["unit"] == "%" {
        (tr::PERFORMANCE_TOP_CPU, "%")
    } else {
        (tr::PERFORMANCE_TOP_RAM, tr::PERFORMANCE_MIB)
    };
    out.section(name);
    if list(&r["processes"]).is_empty() {
        out.line(tr::PERFORMANCE_NO_PROCESSES);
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
    out.section(tr::HEADING_UPDATES);
    for (key, name) in [
        ("hoshira", "Hoshira"),
        ("pacman", tr::CATEGORY_SYSTEM),
        ("aur", "AUR"),
    ] {
        let source = &r["sources"][key];
        let mut state = match source["state"].as_str() {
            Some("current") => tr::UPDATES_CURRENT,
            Some("available") => tr::UPDATES_AVAILABLE,
            Some("local_ahead") => tr::UPDATES_AHEAD,
            Some("diverged") => tr::UPDATES_DIVERGED,
            Some("different") => tr::UPDATES_MISMATCH,
            Some("error") => tr::UPDATES_FAILED,
            _ => tr::NO_DATA,
        }
        .to_owned();
        let items = list(&source["items"]);
        if !items.is_empty() {
            state.push_str(&format!(tr::template!(updates_packages), items.len()));
        }
        if source["stale"] == true && source["checked_at"].is_number() {
            state.push_str(tr::UPDATES_STALE);
        }
        out.field(name, state);
        if let Some(error) = source["error"]["message"].as_str() {
            out.line(format!("  {error}"));
        }
        if key == "hoshira" && source["current"].as_str().is_some_and(|s| !s.is_empty()) {
            out.field(
                tr::UPDATES_COMMITS,
                format!(
                    tr::template!(updates_revisions),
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
        [_, "install", id] => format!(tr::template!(models_installed), id = id),
        [_, "remove", id] => format!(tr::template!(models_removed), id = id),
        _ => tr::MODELS_TITLE.into(),
    });
    if list(&r["models"]).is_empty() {
        out.line(tr::MODELS_EMPTY);
    }
    for m in list(&r["models"]) {
        let status = if m["installed"] != true {
            tr::SERVICE_MISSING
        } else if m["managed"] == true {
            tr::MODELS_LOCAL
        } else {
            tr::MODELS_SYSTEM
        };
        let kind = if m["kind"] == "ocr" {
            "OCR"
        } else {
            tr::MODELS_TRANSLATION
        };
        out.field(
            &format!("{kind} · {}", text(&m["id"])),
            format!(
                tr::template!(models_summary),
                text(&m["title"]),
                m["bytes"].as_f64().unwrap_or_default() / 1048576.,
                status = status
            ),
        );
    }
    if let Some(error) = r["runtime_error"].as_str().filter(|s| !s.is_empty()) {
        out.line(error);
    } else if let Some(bytes) = r["runtime_bytes"].as_u64().filter(|n| *n > 0) {
        out.line(format!(
            tr::template!(models_engine_size),
            bytes as f64 / 1048576.
        ));
    }
}

fn integrations(out: &mut View, args: &[&str], r: &Value) {
    match args {
        [_, "list"] => {
            out.section(tr::INTEGRATIONS_AVAILABILITY);
            if let Some(apps) = r["installed"].as_object() {
                for (app, installed) in apps {
                    out.field(label(app), scalar(installed));
                }
            }
            out.section(tr::INTEGRATIONS_APPEARANCE);
            out.field(
                tr::INTEGRATIONS_PORTAL_THEME,
                match r["portal"].as_str() {
                    Some("light") => tr::OPTION_LIGHT,
                    Some("dark") => tr::OPTION_DARK,
                    Some("default") => tr::DEFAULT_LABEL,
                    _ => tr::NO_DATA,
                },
            );
            out.field(
                tr::SETTING_CURSOR,
                format!("{} · {} px", text(&r["cursor"]), scalar(&r["cursor_size"])),
            );
            out.field(tr::SETTING_ICONS, text(&r["icons_current"]));
            for (key, title) in [
                ("cursors", tr::INTEGRATIONS_CURSOR_THEMES),
                ("icons", tr::INTEGRATIONS_ICON_THEMES),
            ] {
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
            out.section(format!(tr::template!(integrations_plan), label(app)));
            let files = list(&r["files"]);
            if files.is_empty() {
                out.line(tr::INTEGRATIONS_UNCHANGED);
            }
            for file in files {
                out.line(text(file));
            }
        }
        _ => {
            if let Some(issues) = r["issues"].as_object().filter(|s| !s.is_empty()) {
                out.section(tr::INTEGRATIONS_SYNC_ERRORS);
                for (key, issue) in issues {
                    out.field(label(key), text(issue));
                }
            } else {
                out.section(tr::INTEGRATIONS_SYNCED);
            }
        }
    }
}

fn core_result(out: &mut View, r: &Value) {
    if r["pid"].is_number() {
        out.field(tr::REBUILD_PID, scalar(&r["pid"]));
    }
    if r["binary"].is_string() {
        out.field(tr::REBUILD_EXECUTABLE, text(&r["binary"]));
    }
    if r["transferred"].is_boolean() {
        out.field(tr::REBUILD_MIGRATED, scalar(&r["transferred"]));
    }
}

pub fn render(args: &[&str], r: &Value) -> Option<String> {
    let mut out = View::default();
    match args {
        ["config", ..] => config(&mut out, args, r),
        ["doctor"] => doctor(&mut out, r),
        ["status" | "diagnostics", ..] => services(&mut out, r),
        ["game", ..] => {
            out.section(tr::SETTING_GAME_MODE);
            out.field(tr::GAME_MODE, mode(text(&r["mode"])));
            out.field(tr::GAME_ACTIVE, scalar(&r["active"]));
            if r["returning"] == true {
                out.line(tr::GAME_RETURN_PENDING);
            }
            for source in list(&r["sources"]) {
                out.field(tr::APPLICATION, text(source));
            }
        }
        ["performance"] => performance(&mut out, r),
        ["performance", "top", _] => processes(&mut out, r),
        ["logs", ..] => {
            out.section(tr::LOGS_TITLE);
            let lines = list(&r["lines"]);
            if lines.is_empty() || (lines.len() == 1 && lines[0] == "-- No entries --") {
                out.line(tr::LOGS_EMPTY);
            } else {
                for line in lines {
                    out.line(text(line));
                }
            }
        }
        ["rebuild"] => {
            out.section(tr::SERVICE_REBUILT);
            core_result(&mut out, r);
        }
        [action @ ("start" | "stop" | "restart" | "reload"), ..] => {
            out.section(match *action {
                "start" => tr::SERVICE_STARTED,
                "stop" => tr::SERVICE_STOPPED,
                "restart" => tr::SERVICE_RESTARTED,
                _ => tr::SERVICE_RELOADED,
            });
            for unit in list(&r["units"]) {
                out.line(text(unit));
            }
            core_result(&mut out, r);
        }
        ["upgrade", "hoshira", ..] if r["changed"] == false => out.section(tr::UPGRADE_CURRENT),
        ["upgrade", "hoshira", ..] => {
            out.section(tr::UPGRADE_UPDATED);
            out.field(tr::UPGRADE_COMMIT, text(&r["commit"]));
            core_result(&mut out, &r["core"]);
        }
        ["upgrade", "system", ..] => out.section(tr::UPGRADE_PACKAGES_UPDATED),
        ["upgrade", "all", ..] => out.section(tr::UPGRADE_AUR_UPDATED),
        ["updates", ..] => updates(&mut out, r),
        ["models", ..] => models(&mut out, args, r),
        ["translate", ..] => return Some(text(&r["text"]).to_owned()),
        ["integrations", ..] => integrations(&mut out, args, r),
        _ => return None,
    }
    Some(out.0.join("\n"))
}
