use crate::i18n as tr;
use serde_json::{Value, json};

const COMMANDS: &[(&str, &str, &str)] = &[
    (
        tr::HEADING_GENERAL,
        "upgrade hoshira|system|all",
        tr::HELP_UPGRADE_HOSHIRA_SYSTEM_ALL,
    ),
    (
        tr::HEADING_GENERAL,
        "upgrade hoshira|system --gui",
        tr::HELP_UPGRADE_HOSHIRA_SYSTEM_GUI,
    ),
    (
        tr::HEADING_GENERAL,
        "upgrade all --gui --allow-aur-builds",
        tr::HELP_UPGRADE_AUR_GUI,
    ),
    (tr::HEADING_GENERAL, "help [--json]", tr::HELP_ALL_COMMANDS),
    (tr::HEADING_GENERAL, "ai-usage", tr::HELP_AI_USAGE),
    (
        tr::HEADING_GENERAL,
        "ai-usage --openrouter-only",
        tr::HELP_AI_USAGE_OPENROUTER_ONLY,
    ),
    (
        tr::HEADING_GENERAL,
        "ai-usage --codex-only",
        tr::HELP_AI_USAGE_CODEX_ONLY,
    ),
    (tr::HEADING_GENERAL, "doctor", tr::HELP_DOCTOR),
    (
        tr::HEADING_GENERAL,
        "updates status [0|6|12|24]",
        tr::HELP_UPDATES_STATUS,
    ),
    (
        tr::HEADING_GENERAL,
        "updates due [0|6|12|24 [all]]",
        tr::HELP_UPDATES_DUE,
    ),
    (
        tr::HEADING_GENERAL,
        "updates check [hoshira|pacman|aur|all]",
        tr::HELP_UPDATES_CHECK,
    ),
    (tr::HEADING_GENERAL, "diagnostics", tr::HELP_DIAGNOSTICS),
    (
        tr::HEADING_GENERAL,
        "performance top cpu|ram",
        tr::HELP_PERFORMANCE_TOP_CPU_RAM,
    ),
    (tr::HEADING_GENERAL, "performance", tr::HELP_PERFORMANCE),
    (
        tr::HEADING_GENERAL,
        "game [off|auto|on]",
        tr::HELP_GAME_OFF_AUTO_ON,
    ),
    (tr::HEADING_GENERAL, "models list", tr::HELP_MODELS_LIST),
    (
        tr::HEADING_GENERAL,
        "models install|remove ID",
        tr::HELP_MODELS_INSTALL_REMOVE_ID,
    ),
    (
        tr::HEADING_GENERAL,
        "translate en_ru|ru_en",
        tr::HELP_TRANSLATE_EN_RU_RU_EN,
    ),
    (tr::HEADING_GENERAL, "settings", tr::HELP_OPEN_SETTINGS),
    (
        tr::HEADING_APPEARANCE,
        "integrations list|preview <app>|sync",
        tr::HELP_INTEGRATIONS,
    ),
    (tr::HEADING_NETWORK, "rawline key", tr::HELP_RAWLINE_KEY),
    (
        tr::HEADING_NETWORK,
        "ngate status|open|connect|disconnect",
        tr::HELP_NGATE,
    ),
    (tr::HEADING_GENERAL, "lock", tr::HELP_LOCK),
    (
        tr::HEADING_GENERAL,
        "login-sync PATH ACCENT TINT",
        tr::HELP_LOGIN_SYNC_PATH_ACCENT_TINT,
    ),
    (
        tr::HEADING_GENERAL,
        "assistant toggle",
        tr::HELP_ASSISTANT_TOGGLE,
    ),
    (tr::HEADING_GENERAL, "assistant", tr::HELP_ASSISTANT),
    (tr::HEADING_GENERAL, "umbriel get", tr::HELP_UMBRIEL_GET),
    (
        tr::HEADING_GENERAL,
        "umbriel apply REV",
        tr::HELP_UMBRIEL_APPLY_REV,
    ),
    (tr::HEADING_GENERAL, "config get", tr::HELP_CONFIG_GET),
    (
        tr::HEADING_GENERAL,
        "config set KEY JSON",
        tr::HELP_CONFIG_SET_KEY_JSON,
    ),
    (
        tr::HEADING_SERVICES,
        "status [core|ui]",
        tr::HELP_STATUS_CORE_UI,
    ),
    (
        tr::HEADING_SERVICES,
        "start [core|ui]",
        tr::HELP_START_CORE_UI,
    ),
    (
        tr::HEADING_SERVICES,
        "stop [core|ui]",
        tr::HELP_STOP_CORE_UI,
    ),
    (
        tr::HEADING_SERVICES,
        "restart [core|ui]",
        tr::HELP_RESTART_CORE_UI,
    ),
    (tr::HEADING_SERVICES, "reload [ui]", tr::HELP_RELOAD_UI),
    (
        tr::HEADING_SERVICES,
        "logs [core|ui]",
        tr::HELP_LOGS_CORE_UI,
    ),
    (tr::HEADING_SERVICES, "rebuild", tr::HELP_REBUILD),
    (tr::HEADING_SERVICES, "core", tr::HELP_CORE),
    (tr::HEADING_DESKTOP, "desktop get", tr::HELP_DESKTOP_GET),
    (tr::HEADING_DESKTOP, "activity get", tr::ACTIVITY_LAST_MONTH),
    (
        tr::HEADING_DESKTOP,
        "activity clear",
        tr::HELP_ACTIVITY_CLEAR,
    ),
    (
        tr::HEADING_DESKTOP,
        "progress set ID TITLE [0..100|busy] [DETAIL]",
        tr::HELP_PROGRESS_SET,
    ),
    (
        tr::HEADING_DESKTOP,
        "progress update ID 0..100|busy [DETAIL]",
        tr::HELP_PROGRESS_UPDATE,
    ),
    (
        tr::HEADING_DESKTOP,
        "progress finish ID [DETAIL]",
        tr::HELP_PROGRESS_FINISH,
    ),
    (
        tr::HEADING_DESKTOP,
        "progress remove ID",
        tr::HELP_PROGRESS_REMOVE,
    ),
    (tr::HEADING_DESKTOP, "progress list", tr::HELP_PROGRESS_LIST),
    (tr::HEADING_DESKTOP, "desktop open", tr::HELP_DESKTOP_OPEN),
    (
        tr::HEADING_DESKTOP,
        "magnifier toggle|on|off|tap|zoom-in|zoom-out|grow|shrink",
        tr::HELP_MAGNIFIER,
    ),
    (
        tr::HEADING_DESKTOP,
        "open-app DESKTOP_ID [--focus] [--workspace NAME]",
        tr::HELP_OPEN_APP,
    ),
    (
        tr::HEADING_DESKTOP,
        "wallpaper list PATH",
        tr::HELP_WALLPAPER_LIST_PATH,
    ),
    (
        tr::HEADING_DESKTOP,
        "wallpaper thumbnails PATH...",
        tr::HELP_WALLPAPER_THUMBNAILS_PATH,
    ),
    (
        tr::HEADING_DESKTOP,
        "shelf preview PATH",
        tr::HELP_SHELF_PREVIEW_PATH,
    ),
    (
        tr::HEADING_DESKTOP,
        "desktop widgets",
        tr::HELP_DESKTOP_WIDGETS,
    ),
    (
        tr::HEADING_DESKTOP,
        "desktop clipboard",
        tr::HELP_DESKTOP_CLIPBOARD,
    ),
    (
        tr::HEADING_DESKTOP,
        "desktop capture",
        tr::HELP_DESKTOP_CAPTURE,
    ),
    (
        tr::HEADING_DESKTOP,
        "desktop screenshot",
        tr::HELP_DESKTOP_SCREENSHOT,
    ),
    (
        tr::HEADING_DESKTOP,
        "desktop record",
        tr::HELP_DESKTOP_RECORD,
    ),
    (
        tr::HEADING_DESKTOP,
        "focus workspace|window ID",
        tr::HELP_FOCUS_WORKSPACE_WINDOW_ID,
    ),
    (
        tr::HEADING_HISTORY,
        "launcher history",
        tr::HEADING_LAUNCHES,
    ),
    (
        tr::HEADING_HISTORY,
        "launcher forget ID",
        tr::HELP_LAUNCHER_FORGET_ID,
    ),
    (
        tr::HEADING_HISTORY,
        "launcher clear",
        tr::HELP_LAUNCHER_CLEAR,
    ),
    (
        tr::HEADING_HISTORY,
        "notifications list",
        tr::HELP_NOTIFICATIONS_LIST,
    ),
    (
        tr::HEADING_HISTORY,
        "notifications clear",
        tr::HELP_NOTIFICATIONS_CLEAR,
    ),
    (tr::HEADING_AUDIO, "audio list", tr::HELP_AUDIO_LIST),
    (
        tr::HEADING_AUDIO,
        "audio apply JSON",
        tr::HELP_AUDIO_APPLY_JSON,
    ),
    (tr::HEADING_DISPLAYS, "brightness", tr::HELP_BRIGHTNESS),
    (
        tr::HEADING_DISPLAYS,
        "brightness up|down",
        tr::HELP_BRIGHTNESS_UP_DOWN,
    ),
    (
        tr::HEADING_DISPLAYS,
        "brightness ID LEVEL",
        tr::HELP_BRIGHTNESS_ID_LEVEL,
    ),
    (
        tr::HEADING_DISPLAYS,
        "displays list",
        tr::HELP_DISPLAYS_LIST,
    ),
    (
        tr::HEADING_DISPLAYS,
        "displays preview JSON",
        tr::HELP_DISPLAYS_PREVIEW_JSON,
    ),
    (
        tr::HEADING_DISPLAYS,
        "displays profiles",
        tr::HELP_DISPLAYS_PROFILES,
    ),
    (
        tr::HEADING_DISPLAYS,
        "displays profiles save NAME JSON",
        tr::HELP_PROFILE_SAVE,
    ),
    (
        tr::HEADING_DISPLAYS,
        "displays profiles delete NAME",
        tr::HELP_PROFILE_DELETE,
    ),
    (
        tr::HEADING_NIRI_BIRI,
        "preset SECTION [REVISION PATCH_JSON]",
        tr::HELP_PRESET,
    ),
    (
        tr::HEADING_NIRI_BIRI,
        "preset migrate-rules",
        tr::HELP_PRESET_MIGRATE_RULES,
    ),
    (
        tr::HEADING_NIRI_BIRI,
        "effects detect",
        tr::HELP_EFFECTS_DETECT,
    ),
    (tr::HEADING_NIRI_BIRI, "effects get", tr::HELP_EFFECTS_GET),
    (
        tr::HEADING_NIRI_BIRI,
        "effects set REVISION KEY VALUE",
        tr::HELP_EFFECTS_SET,
    ),
    (
        tr::HEADING_CAPTURE_CLIPBOARD,
        "clipboard watch",
        tr::HELP_CLIPBOARD_WATCH,
    ),
    (
        tr::HEADING_CAPTURE_CLIPBOARD,
        "clipboard image PATH",
        tr::HELP_CLIPBOARD_IMAGE_PATH,
    ),
    (
        tr::HEADING_CAPTURE_CLIPBOARD,
        "capture compress PATH LIMIT_MB",
        tr::HELP_CAPTURE_COMPRESS,
    ),
    (
        tr::HEADING_CAPTURE_CLIPBOARD,
        "capture shot screen|window|area POINTER",
        tr::HELP_CAPTURE_SHOT,
    ),
    (
        tr::HEADING_CAPTURE_CLIPBOARD,
        "capture record OUTPUT|@window POINTER",
        tr::HELP_CAPTURE_RECORD,
    ),
    (
        tr::HEADING_CAPTURE_CLIPBOARD,
        "capture freeze OUTPUT POINTER",
        tr::HELP_CAPTURE_FREEZE,
    ),
    (
        tr::HEADING_CAPTURE_CLIPBOARD,
        "capture shot-region OUTPUT POINTER X Y WIDTH HEIGHT CANVAS_WIDTH CANVAS_HEIGHT",
        tr::HELP_CAPTURE_SHOT_REGION,
    ),
    (
        tr::HEADING_CAPTURE_CLIPBOARD,
        "capture record-region OUTPUT POINTER X Y WIDTH HEIGHT CANVAS_WIDTH CANVAS_HEIGHT",
        tr::HELP_CAPTURE_RECORD_REGION,
    ),
    (tr::HEADING_INTERNAL, "startup JSON", tr::HELP_STARTUP_JSON),
    (
        tr::HEADING_INTERNAL,
        "spectrum [SINK]",
        tr::HELP_SPECTRUM_SINK,
    ),
    (
        tr::HEADING_INTERNAL,
        "assistant resume",
        tr::HELP_ASSISTANT_RESUME,
    ),
    (
        tr::HEADING_INTERNAL,
        "assistant-shell [guard]",
        tr::HELP_ASSISTANT_SHELL_GUARD,
    ),
    (
        tr::HEADING_INTERNAL,
        "assistant-context DIR QUERY",
        tr::HELP_ASSISTANT_CONTEXT_DIR_QUERY,
    ),
    (
        tr::HEADING_INTERNAL,
        "assistant-context --paste",
        tr::HELP_ASSISTANT_CONTEXT_PASTE,
    ),
    (
        tr::HEADING_INTERNAL,
        "displays guard JSON",
        tr::HELP_DISPLAYS_GUARD_JSON,
    ),
];

// The machine-readable command catalog keeps its original groups and order.
// Split the broad "Общее" group by task for interactive navigation.
fn section(group: &'static str, command: &str) -> (u8, &'static str) {
    match command {
        "help" | "doctor" | "diagnostics" | "performance" | "game" => (1, tr::HEADING_DIAGNOSTICS),
        "settings" | "config" | "audio" | "integrations" | "login-sync" => {
            (2, tr::HEADING_SETTINGS)
        }
        "activity" | "desktop" | "open-app" | "focus" | "wallpaper" | "shelf" | "lock" => {
            (3, tr::HEADING_DESKTOP)
        }
        "launcher" | "notifications" => (4, tr::HEADING_NOTIFICATIONS),
        "brightness" | "displays" if group != tr::HEADING_INTERNAL => (5, tr::HEADING_DISPLAYS),
        "preset" | "effects" => (6, tr::HEADING_NIRI_BIRI),
        "capture" | "clipboard" => (7, tr::HEADING_CAPTURE_CLIPBOARD),
        "ngate" | "rawline" => (8, tr::HEADING_NETWORK),
        "ai-usage" | "assistant" | "models" | "translate" if group != tr::HEADING_INTERNAL => {
            (9, tr::HEADING_AI)
        }
        "updates" | "upgrade" => (10, tr::HEADING_UPDATES),
        _ if group == tr::HEADING_SERVICES => (11, tr::HEADING_SERVICES),
        _ => (12, tr::HEADING_INTERNAL_COMMANDS),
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
        tr::template!(help_title),
        commands.len(),
        heading = heading,
        reset = reset
    )?;
    wrap(&mut out, tr::HELP_USAGE, 0, width)?;
    writeln!(out)?;
    wrap(&mut out, tr::HELP_OUTPUT_FORMAT, 0, width)?;
    writeln!(
        out,
        tr::template!(help_quick_start),
        heading = heading,
        reset = reset
    )?;
    for (cmd, desc) in [
        ("doctor", tr::HELP_CHECK_ENVIRONMENT),
        ("settings", tr::HELP_OPEN_SETTINGS),
        ("updates status", tr::HELP_READ_UPDATES),
    ] {
        write!(out, "  {bold}hoshira {cmd:14}{reset}  ")?;
        wrap(&mut out, desc, 24, width)?;
        writeln!(out)?;
    }
    writeln!(
        out,
        tr::template!(help_sections),
        heading = heading,
        reset = reset
    )?;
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
