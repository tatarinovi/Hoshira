//! Human output for desktop tools. Select public fields explicitly. In particular,
//! never copy command arguments, message text, window titles or previews into a terminal.
use crate::i18n as tr;
use serde_json::Value;
use std::{cmp::Reverse, fmt::Display};

fn list(value: &Value) -> &[Value] {
    value.as_array().map(Vec::as_slice).unwrap_or_default()
}

fn text(v: &Value) -> &str {
    v.as_str().filter(|s| !s.is_empty()).unwrap_or("—")
}

fn line(out: &mut String, label: impl Display, value: impl Display) {
    out.push_str(&format!("\n  {label:<23}  {value}"));
}

fn field(v: &Value) -> String {
    match v {
        Value::Bool(true) => tr::YES.into(),
        Value::Bool(false) => tr::NO.into(),
        Value::Number(n) => n.to_string().trim_end_matches(".0").into(),
        _ => text(v).into(),
    }
}

fn fields(out: &mut String, v: &Value, labels: &[(&str, &str)]) {
    for &(key, label) in labels {
        if !v[key].is_null() && v[key] != "" {
            line(out, label, field(&v[key]));
        }
    }
}

fn desktop(d: &Value) -> String {
    if !d.is_object() {
        return tr::DESKTOP_UNAVAILABLE.into();
    }
    let mut out = tr::HEADING_DESKTOP.to_owned();
    fields(
        &mut out,
        d,
        &[
            ("keyboard", tr::DESKTOP_KEYBOARD_LAYOUT),
            ("overview", tr::DESKTOP_OVERVIEW),
        ],
    );
    if d["casts_ready"] == false {
        line(&mut out, tr::DESKTOP_SCREENCASTS, tr::NO_DATA);
    } else {
        fields(&mut out, d, &[("active_casts", tr::DESKTOP_SCREENCASTS)]);
    }
    let spaces = list(&d["workspaces"]);
    let windows = list(&d["windows"]);
    out.push_str(&format!(
        tr::template!(desktop_workspace_count),
        spaces.len()
    ));
    for w in spaces {
        let state = if w["focused"] == true {
            tr::DESKTOP_FOCUSED
        } else if w["active"] == true {
            tr::DESKTOP_ACTIVE
        } else {
            ""
        };
        let label = format!("{} · №{}", text(&w["output"]), field(&w["index"]));
        let mut parts = vec![format!("ID {}", text(&w["id"]))];
        if let Some(name) = w["name"].as_str().filter(|s| !s.is_empty()) {
            parts.push(name.into());
        }
        if !state.is_empty() {
            parts.push(state.into());
        }
        line(&mut out, label, parts.join(" · "));
    }
    if windows.is_empty() {
        out.push_str(tr::DESKTOP_NO_WINDOWS);
    } else {
        out.push_str(&format!(tr::template!(desktop_window_count), windows.len()));
        for w in windows {
            let focused = if w["focused"] == true {
                tr::DESKTOP_FOCUS_SUFFIX
            } else {
                ""
            };
            line(
                &mut out,
                format!("ID {}", text(&w["id"])),
                format!(
                    tr::template!(desktop_window_workspace),
                    text(&w["app_id"]),
                    text(&w["workspace"]),
                    focused = focused
                ),
            );
        }
    }
    out
}

fn history(h: &Value) -> String {
    let mut counts: Vec<_> = h["counts"].as_object().into_iter().flatten().collect();
    if counts.is_empty() {
        return tr::LAUNCHER_EMPTY.into();
    }
    let recent = list(&h["recent"]);
    counts.sort_by_key(|(app, n)| {
        (
            recent
                .iter()
                .position(|a| a == app.as_str())
                .unwrap_or(usize::MAX),
            Reverse(n.as_u64()),
        )
    });
    let mut out = format!(tr::template!(launcher_application_count), counts.len());
    for (app, n) in counts {
        line(
            &mut out,
            app,
            format!(tr::template!(launcher_launch_count), field(n)),
        );
    }
    out
}

fn notifications(r: &Value) -> String {
    let messages = list(&r["notifications"]);
    if messages.is_empty() {
        return tr::NOTIFICATIONS_EMPTY.into();
    }
    let unread = r["unread_count"].as_u64().unwrap_or(0) as usize;
    let mut out = format!(
        tr::template!(notifications_summary),
        messages.len(),
        unread = unread
    );
    for (i, msg) in messages.iter().enumerate() {
        line(
            &mut out,
            text(&msg["app"]),
            if i < unread {
                tr::NOTIFICATIONS_NEW
            } else {
                tr::NOTIFICATIONS_READ
            },
        );
    }
    out
}

fn gallery(r: &Value, thumbs: bool) -> String {
    let files = list(&r["files"]);
    let mut out = if thumbs {
        let count = files.iter().filter(|f| f.is_string()).count();
        format!(
            tr::template!(wallpaper_thumbnails),
            files.len(),
            count = count
        )
    } else if files.is_empty() {
        tr::WALLPAPER_NO_IMAGES.into()
    } else {
        format!(tr::template!(wallpaper_count), files.len())
    };
    for (i, file) in files.iter().enumerate() {
        out.push_str(&format!(
            "\n  {:>3}  {}",
            i + 1,
            file.as_str().unwrap_or(tr::WALLPAPER_UNAVAILABLE)
        ));
    }
    if r["truncated"] == true {
        out.push_str(tr::WALLPAPER_TRUNCATED);
    }
    out
}

fn capture(r: &Value) -> String {
    let mut out = match text(&r["event"]) {
        "requested" => {
            return format!(
                tr::template!(capture_requested),
                match text(&r["target"]) {
                    "screen" => tr::CAPTURE_SCREEN,
                    "window" => tr::CAPTURE_WINDOW,
                    _ => tr::CAPTURE_REGION,
                }
            );
        }
        "saved" => tr::CAPTURE_SAVED,
        "compressed" => tr::CAPTURE_COMPRESSED,
        "fits" => tr::CAPTURE_WITHIN_LIMIT,
        _ => tr::CAPTURE_TITLE,
    }
    .to_owned();
    line(&mut out, tr::FILE, text(&r["path"]));
    if let Some(bytes) = r["bytes"].as_u64() {
        line(
            &mut out,
            tr::SIZE,
            format!(tr::template!(capture_size_mib), bytes as f64 / 1_048_576.),
        );
    }
    out
}

fn brightness(r: &Value) -> String {
    let devices = if r["level"].is_number() {
        std::slice::from_ref(r)
    } else {
        list(&r["devices"])
    };
    if devices.is_empty() {
        return tr::BRIGHTNESS_NO_CONTROLS.into();
    }
    let mut out = tr::BRIGHTNESS_TITLE.to_owned();
    for device in devices {
        let name = device["output"]
            .as_str()
            .unwrap_or_else(|| text(&device["id"]));
        line(&mut out, name, format!("{} %", field(&device["level"])));
    }
    out
}

fn displays(r: &Value) -> String {
    let mut out = tr::HEADING_DISPLAYS.to_owned();
    let Some(outputs) = r["outputs"].as_object().filter(|o| !o.is_empty()) else {
        return tr::DISPLAYS_EMPTY.into();
    };
    for (port, output) in outputs {
        let plan = &r["plan"][port];
        let model = text(&output["model"]);
        if plan.is_null() {
            line(
                &mut out,
                port,
                format!(tr::template!(displays_disabled), model = model),
            );
            continue;
        }
        let mode = &plan["mode"];
        let hz = mode["refresh_rate"].as_u64().unwrap_or(0) as f64 / 1000.;
        line(
            &mut out,
            port,
            format!(
                tr::template!(displays_mode),
                field(&mode["width"]),
                field(&mode["height"]),
                model = model,
                hz = hz
            ),
        );
        let mut info = format!(
            tr::template!(displays_position),
            field(&plan["x"]),
            field(&plan["y"]),
            field(&plan["scale"])
        );
        if plan["transform"] != "normal" {
            info.push_str(&format!(
                tr::template!(displays_transform),
                text(&plan["transform"])
            ));
        }
        if output["vrr_supported"] == true {
            info.push_str(if plan["vrr"] == true {
                tr::DISPLAYS_VRR_ON
            } else {
                tr::DISPLAYS_VRR_OFF
            });
        }
        line(&mut out, "", info);
    }
    out
}

fn profiles(r: &Value) -> String {
    let Some(profiles) = r["profiles"].as_object().filter(|p| !p.is_empty()) else {
        return tr::DISPLAYS_PROFILES_EMPTY.into();
    };
    let mut out = tr::DISPLAYS_PROFILES.to_owned();
    for (name, profile) in profiles {
        let outputs = profile["plan"]
            .as_object()
            .into_iter()
            .flat_map(|p| p.keys().map(String::as_str))
            .collect::<Vec<_>>();
        line(&mut out, name, outputs.join(" · "));
    }
    out
}

fn ngate(op: &str, r: &Value) -> String {
    let mut out = match op {
        "connect" => tr::NGATE_CONNECT_REQUESTED,
        "disconnect" => tr::NGATE_DISCONNECT_REQUESTED,
        "open" => tr::NGATE_OPEN_REQUESTED,
        _ => "NGate",
    }
    .to_owned();
    let vpn = if r["busy"] == true {
        tr::NGATE_WAITING
    } else if r["known"] != true || r["available"] != true {
        tr::NGATE_UNKNOWN
    } else if r["active"] == true {
        tr::NGATE_CONNECTED
    } else {
        tr::DISABLED
    };
    fields(
        &mut out,
        r,
        &[
            ("installed", tr::NGATE_INSTALLED),
            ("running", tr::NGATE_RUNNING),
        ],
    );
    line(&mut out, "VPN", vpn);
    out
}

fn effects(r: &Value, operation: &str) -> String {
    let fork = r["biri"] == true;
    if operation == "detect" {
        return if fork {
            tr::EFFECTS_BIRI_DETECTED
        } else {
            tr::EFFECTS_BIRI_MISSING
        }
        .into();
    }
    let mut out = match operation {
        "set" => tr::EFFECTS_SAVED,
        _ if fork => tr::EFFECTS_BIRI,
        _ => tr::EFFECTS_NIRI,
    }
    .to_owned();
    fields(
        &mut out,
        r,
        &[
            ("revision", tr::EFFECTS_REVISION),
            ("blur", tr::EFFECTS_BLUR),
            ("motion_enabled", tr::EFFECTS_ANIMATIONS),
            ("speed", tr::EFFECTS_SLOWDOWN),
        ],
    );
    if fork {
        line(
            &mut out,
            tr::EFFECTS_ELASTICITY,
            if r["elastic"].as_f64() == Some(1.) {
                tr::YES
            } else {
                tr::NO
            },
        );
        fields(
            &mut out,
            r,
            &[
                ("stiffness", tr::EFFECTS_STIFFNESS),
                ("damping", tr::EFFECTS_DAMPING),
                ("coupling", tr::EFFECTS_COUPLING),
                ("pointer", tr::EFFECTS_POINTER_RESPONSE),
                ("pull", tr::EFFECTS_ATTRACTION),
                ("gain", tr::STRENGTH),
                ("decay", tr::EFFECTS_FALLOFF),
            ],
        );
        fields(
            &mut out,
            &r["filters"],
            &[
                ("display", tr::EFFECTS_SCREEN_FILTER),
                ("kelvin", tr::EFFECTS_TEMPERATURE),
                ("window", tr::EFFECTS_WINDOW_FILTER),
                ("app", tr::APPLICATION),
            ],
        );
    }
    for motion in list(&r["motion_controls"]) {
        if motion["kind"] == "default" && motion["enabled"] == true {
            continue;
        }
        let value = match text(&motion["kind"]) {
            _ if motion["enabled"] == false => tr::EFFECTS_OFF.into(),
            "duration" => format!(tr::template!(effects_milliseconds), field(&motion["value"])),
            "spring" => format!(tr::template!(effects_spring), field(&motion["value"])),
            _ => tr::DEFAULT_LABEL.into(),
        };
        let label = match text(&motion["name"]) {
            "workspace-switch" => tr::ANIMATION_WORKSPACE_SWITCH,
            "window-open" => tr::ANIMATION_WINDOW_OPEN,
            "window-close" => tr::ANIMATION_WINDOW_CLOSE,
            "horizontal-view-movement" => tr::ANIMATION_COLUMN_SCROLL,
            "window-movement" => tr::ANIMATION_WINDOW_MOVE,
            "window-resize" => tr::ANIMATION_RESIZE,
            "config-notification-open-close" => tr::ANIMATION_CONFIG_NOTIFICATION,
            "screenshot-ui-open" => tr::ANIMATION_SCREENSHOT_PANEL,
            "overview-open-close" => tr::ANIMATION_OVERVIEW,
            "recent-windows-close" => tr::ANIMATION_RECENT_WINDOWS,
            "focus-ring" => tr::ANIMATION_FOCUS_OUTLINE,
            name => name,
        };
        line(&mut out, label, value);
    }
    out
}

const INPUT: &[(&str, &str)] = &[
    ("layouts", tr::INPUT_LAYOUTS),
    ("options", tr::INPUT_XKB_OPTIONS),
    ("variants", tr::INPUT_VARIANTS),
    ("track", tr::INPUT_LAYOUT_SWITCH),
    ("repeat_delay", tr::INPUT_REPEAT_DELAY),
    ("repeat_rate", tr::INPUT_REPEAT_RATE),
    ("pointer_focus", tr::INPUT_FOCUS_FOLLOWS_MOUSE),
    ("workspace_back", tr::INPUT_WORKSPACE_RETURN),
    ("mouse_speed", tr::INPUT_MOUSE_SPEED),
    ("mouse_accel", tr::INPUT_MOUSE_ACCELERATION),
    ("mouse_natural", tr::INPUT_NATURAL_SCROLL),
    ("left_handed", tr::INPUT_LEFT_HANDED),
    ("pad_speed", tr::INPUT_TOUCHPAD_SPEED),
    ("pad_accel", tr::INPUT_TOUCHPAD_ACCELERATION),
    ("tap", tr::INPUT_TAP_TO_CLICK),
    ("pad_natural", tr::INPUT_TOUCHPAD_NATURAL_SCROLL),
    ("pad_lock", tr::INPUT_DRAG_LOCK),
    ("pad_typing", tr::INPUT_DISABLE_WHILE_TYPING),
    ("pad_external", tr::INPUT_DISABLE_WITH_MOUSE),
    ("pad_scroll", tr::INPUT_TOUCHPAD_SCROLL),
    ("pad_click", tr::INPUT_TOUCHPAD_CLICK),
    ("pad_pinch", tr::INPUT_GESTURE_ZOOM),
    ("corners_off", tr::INPUT_DISABLE_CORNERS),
    ("scroll_delay", tr::INPUT_SCROLL_DELAY),
    ("workspace_delay", tr::INPUT_WORKSPACE_DELAY),
];
const WINDOWS: &[(&str, &str)] = &[
    ("gaps", tr::LAYOUT_GAP),
    ("focus", tr::ANIMATION_FOCUS_OUTLINE),
    ("focus_width", tr::LAYOUT_OUTLINE_WIDTH),
    ("focus_color", tr::LAYOUT_ACTIVE_OUTLINE),
    ("focus_inactive", tr::LAYOUT_INACTIVE_OUTLINE),
    ("border", tr::LAYOUT_BORDER),
    ("border_width", tr::LAYOUT_BORDER_WIDTH),
    ("border_color", tr::LAYOUT_ACTIVE_BORDER),
    ("border_inactive", tr::LAYOUT_INACTIVE_BORDER),
    ("shadow", tr::LAYOUT_SHADOW),
    ("softness", tr::LAYOUT_SHADOW_SOFTNESS),
    ("spread", tr::LAYOUT_SHADOW_SPREAD),
    ("centering", tr::LAYOUT_CENTERING),
    ("single_center", tr::LAYOUT_CENTER_SINGLE_COLUMN),
    ("initial_width", tr::LAYOUT_INITIAL_WIDTH),
    ("widths", tr::LAYOUT_COLUMN_WIDTHS),
];

// Never show the KDL source or arguments passed to an application.
fn action(s: &str) -> &str {
    s.split_whitespace()
        .next()
        .filter(|name| name.chars().all(|c| c.is_ascii_lowercase() || c == '-'))
        .unwrap_or(tr::PRESET_ACTION)
}

fn preset(section: &str, writing: bool, r: &Value) -> String {
    let title = match section {
        "input" => tr::PRESET_INPUT,
        "geometry" => tr::PRESET_LAYOUT,
        "workspaces" => tr::PRESET_WORKSPACES,
        "shortcuts" => tr::HEADING_SHORTCUTS,
        "rules" => tr::HEADING_RULES,
        "autostart" => tr::PRESET_AUTOSTART,
        _ => tr::PRESET_MIGRATE_RULES,
    };
    let mut out = title.to_owned();
    if writing || section == "migrate-rules" {
        out.push_str(if r["changed"] == true {
            tr::PRESET_SAVED
        } else {
            tr::PRESET_UNCHANGED
        });
    }
    fields(
        &mut out,
        r,
        &[
            ("file", tr::FILE),
            ("revision", tr::EFFECTS_REVISION),
            ("modifier", tr::PRESET_MODIFIER),
        ],
    );
    let v = &r["value"];
    if section == "input" || section == "geometry" {
        fields(
            &mut out,
            v,
            if section == "input" { INPUT } else { WINDOWS },
        );
    } else if v.is_array() {
        if list(v).is_empty() {
            out.push_str(tr::PRESET_EMPTY);
        }
        for (i, row) in list(v).iter().enumerate() {
            let index = i + 1;
            if row["readonly"] == true {
                line(&mut out, index, tr::PRESET_READ_ONLY);
                continue;
            }
            match section {
                "workspaces" => line(
                    &mut out,
                    text(&row["name"]),
                    row["output"]
                        .as_str()
                        .filter(|s| !s.is_empty())
                        .unwrap_or(tr::PRESET_ANY_OUTPUT),
                ),
                "shortcuts" => line(&mut out, text(&row["key"]), action(text(&row["action"]))),
                "autostart" => {
                    let kind = if row["shell"] == true {
                        tr::PRESET_SCRIPT
                    } else {
                        tr::PRESET_APPLICATION
                    };
                    line(
                        &mut out,
                        format!("{index} · {kind}"),
                        if row["enabled"] == true {
                            tr::PRESET_ON
                        } else {
                            tr::EFFECTS_OFF
                        },
                    );
                }
                "rules" => {
                    line(
                        &mut out,
                        format!(tr::template!(rule_numbered), index = index),
                        row["app"]
                            .as_str()
                            .filter(|s| !s.is_empty())
                            .unwrap_or(tr::RULE_NO_ID_FILTER),
                    );
                    let count = list(&row["matches"]).len();
                    if count > 1 {
                        line(&mut out, tr::RULE_CONDITIONS, count);
                    }
                    let excluded = list(&row["excludes"]).len();
                    if excluded > 0 {
                        line(&mut out, tr::RULE_EXCEPTIONS, excluded);
                    }
                    fields(
                        &mut out,
                        row,
                        &[
                            ("workspace", tr::RULE_WORKSPACE),
                            ("output", tr::RULE_MONITOR),
                            ("fullscreen", tr::RULE_FULLSCREEN),
                            ("width", tr::WIDTH),
                            ("height", tr::HEIGHT),
                            ("x", "X"),
                            ("y", "Y"),
                            ("floating", tr::RULE_FLOATING),
                            ("maximized", tr::RULE_MAXIMIZED),
                            ("opacity", tr::OPACITY),
                            ("radius", tr::RULE_RADIUS),
                            ("clip", tr::RULE_CLIP),
                        ],
                    );
                }
                _ => (),
            }
        }
    }
    out
}

pub fn render(args: &[&str], r: &Value) -> Option<String> {
    Some(match args {
        ["desktop", "get"] => desktop(&r["desktop"]),
        ["magnifier", _] => {
            let opts = &r["magnifier"]["options"];
            if r["magnifier"]["active"] == true {
                format!(
                    tr::template!(desktop_magnifier_enabled),
                    opts["zoom"], opts["size"]
                )
            } else {
                tr::DESKTOP_MAGNIFIER_DISABLED.into()
            }
        }
        ["desktop", "open"] => tr::DESKTOP_MENU_REQUESTED.into(),
        ["open-app", app, ..] if r["focused"] == true => {
            format!(tr::template!(desktop_focus_app), app = app)
        }
        ["open-app", app, ..] => format!(tr::template!(desktop_launch_app), app = app),
        ["desktop", "widgets"] => tr::DESKTOP_WIDGETS_REQUESTED.into(),
        ["desktop", "clipboard"] => tr::DESKTOP_CLIPBOARD_REQUESTED.into(),
        ["desktop", "capture" | "screenshot"] => tr::DESKTOP_SCREENSHOT_REQUESTED.into(),
        ["desktop", "record"] => tr::DESKTOP_RECORDING_REQUESTED.into(),
        ["focus", "workspace", id] => format!(tr::template!(desktop_focus_workspace), id = id),
        ["focus", "window", id] => format!(tr::template!(desktop_focus_window), id = id),
        ["wallpaper", op, ..] => gallery(r, *op == "thumbnails"),
        ["shelf", "preview", ..] => match text(&r["kind"]) {
            "text" => format!(
                tr::template!(desktop_text_preview),
                r["text"].as_str().unwrap_or_default().chars().count()
            ),
            "video" => tr::DESKTOP_VIDEO_FRAME_READY.into(),
            _ => tr::DESKTOP_THUMBNAIL_READY.into(),
        },
        ["launcher", "history"] => history(&r["history"]),
        ["launcher", "forget", app] => format!(tr::template!(desktop_launch_forgotten), app = app),
        ["launcher", "clear"] => tr::DESKTOP_HISTORY_CLEARED.into(),
        ["notifications", "list"] => notifications(r),
        ["notifications", "clear"] => tr::DESKTOP_NOTIFICATIONS_CLEARED.into(),
        ["clipboard", "image", ..] => tr::DESKTOP_PNG_TRANSFERRED.into(),
        ["capture", "compress" | "shot" | "shot-region", ..] => capture(r),
        ["displays", "list"] => displays(r),
        ["displays", "profiles", "save", name, ..] => {
            format!(tr::template!(desktop_profile_saved), name = name)
        }
        ["displays", "profiles", "delete", name] => {
            format!(tr::template!(desktop_profile_deleted), name = name)
        }
        ["displays", "profiles"] => profiles(r),
        ["brightness", ..] => brightness(r),
        ["effects", op, ..] => effects(r, op),
        ["startup", _] => tr::DESKTOP_WORKSPACE_LAUNCH.into(),
        ["preset", section, rest @ ..] => preset(section, !rest.is_empty(), r),
        ["ngate", op] => ngate(op, r),
        ["rawline", "key"] => tr::DESKTOP_RAWLINE_KEY_SAVED.into(),
        ["login-sync", ..] if r["published"] == true => tr::DESKTOP_LOGIN_UPDATED.into(),
        ["login-sync", ..] => tr::DESKTOP_LOGIN_SKIPPED.into(),
        _ => return None,
    })
}
