//! Typed scalar fields stored in existing Niri nodes. Preserve unrelated paths.
use super::{Result, Value, invalid, json, parse, unsupported};
use std::path::Path;

#[derive(Clone, Copy)]
enum Kind {
    Flag,
    Number(f64, f64, f64),
    Text(&'static str),
    Choice(&'static [&'static str]),
    Color(&'static str),
    Widths,
    InitialWidth,
}
use Kind::*;
type Spec = (&'static str, &'static str, Kind);
const ACCEL: Kind = Choice(&["", "flat", "adaptive"]);
const INPUT: &[Spec] = &[
    ("layouts", "input.keyboard.xkb.layout", Text("")),
    ("options", "input.keyboard.xkb.options", Text("")),
    ("variants", "input.keyboard.xkb.variant", Text("")),
    (
        "repeat_delay",
        "input.keyboard.repeat-delay",
        Number(600., 100., 2000.),
    ),
    (
        "repeat_rate",
        "input.keyboard.repeat-rate",
        Number(25., 0., 100.),
    ),
    (
        "track",
        "input.keyboard.track-layout",
        Choice(&["global", "window"]),
    ),
    ("pointer_focus", "input.focus-follows-mouse", Flag),
    (
        "workspace_back",
        "input.workspace-auto-back-and-forth",
        Flag,
    ),
    (
        "mouse_speed",
        "input.mouse.accel-speed",
        Number(0., -1., 1.),
    ),
    ("mouse_accel", "input.mouse.accel-profile", ACCEL),
    ("mouse_natural", "input.mouse.natural-scroll", Flag),
    ("left_handed", "input.mouse.left-handed", Flag),
    (
        "pad_speed",
        "input.touchpad.accel-speed",
        Number(0., -1., 1.),
    ),
    ("pad_accel", "input.touchpad.accel-profile", ACCEL),
    ("tap", "input.touchpad.tap", Flag),
    ("pad_natural", "input.touchpad.natural-scroll", Flag),
    ("pad_lock", "input.touchpad.drag-lock", Flag),
    ("pad_typing", "input.touchpad.dwt", Flag),
    (
        "pad_external",
        "input.touchpad.disabled-on-external-mouse",
        Flag,
    ),
    (
        "pad_scroll",
        "input.touchpad.scroll-method",
        Choice(&["", "two-finger", "edge", "no-scroll"]),
    ),
    (
        "pad_click",
        "input.touchpad.click-method",
        Choice(&["", "button-areas", "clickfinger"]),
    ),
    (
        "pad_pinch",
        "input.touchpad.pinch-sensitivity",
        Number(1., 0.1, 3.),
    ),
    ("corners_off", "gestures.hot-corners.off", Flag),
    (
        "scroll_delay",
        "gestures.dnd-edge-view-scroll.delay-ms",
        Number(100., 0., 1000.),
    ),
    (
        "workspace_delay",
        "gestures.dnd-edge-workspace-switch.delay-ms",
        Number(100., 0., 1000.),
    ),
];
const WINDOWS: &[Spec] = &[
    (
        "focus_color",
        "layout.focus-ring.active-color",
        Color("#7fc8ff"),
    ),
    (
        "focus_inactive",
        "layout.focus-ring.inactive-color",
        Color("#505050"),
    ),
    (
        "border_color",
        "layout.border.active-color",
        Color("#ffc87f"),
    ),
    (
        "border_inactive",
        "layout.border.inactive-color",
        Color("#505050"),
    ),
    (
        "centering",
        "layout.center-focused-column",
        Choice(&["never", "on-overflow", "always"]),
    ),
    ("single_center", "layout.always-center-single-column", Flag),
    ("initial_width", "layout.default-column-width", InitialWidth),
    ("widths", "layout.preset-column-widths", Widths),
];

pub(super) fn read(s: &str, input: bool) -> Result<Value> {
    let tree = parse(s)?;
    let mut result = json!({});
    for &(name, path, kind) in if input { INPUT } else { WINDOWS } {
        let mut node = Some(&tree);
        for part in path.split('.') {
            let Some(parent) = node else {
                break;
            };
            node = parent.single(part)?;
            if part == "keyboard" && node.is_some_and(|n| !n.args.is_empty()) {
                return Err(unsupported());
            }
        }
        let arg = || -> Result<&str> {
            let [a] = node.ok_or_else(invalid)?.args.as_slice() else {
                return Err(unsupported());
            };
            Ok(&s[a.clone()])
        };
        result[name] = match kind {
            Flag => json!(node.is_some()),
            Widths | InitialWidth => match node {
                None if name == "initial_width" => json!("50%"),
                None => json!("33.3333%, 50%, 66.6667%"),
                Some(group) => {
                    let widths = group
                        .children
                        .iter()
                        .map(|w| {
                            let [a] = w.args.as_slice() else {
                                return Err(unsupported());
                            };
                            let value = &s[a.clone()];
                            match w.name {
                                "fixed" => Ok(value.to_owned()),
                                "proportion" => Ok(format!(
                                    "{}%",
                                    (value.parse::<f64>().map_err(|_| unsupported())? * 1_000_000.)
                                        .round()
                                        / 10000.
                                )),
                                _ => Err(unsupported()),
                            }
                        })
                        .collect::<Result<Vec<_>>>()?;
                    json!(widths.join(", "))
                }
            },
            Number(default, _, _) => {
                if node.is_none() {
                    json!(default)
                } else {
                    json!(arg()?.parse::<f64>().map_err(|_| unsupported())?)
                }
            }
            _ if node.is_some() => {
                Value::String(serde_json::from_str(arg()?).map_err(|_| unsupported())?)
            }
            Text(default) | Color(default) => json!(default),
            Choice(opts) => json!(opts[0]),
        };
    }
    Ok(result)
}

fn encode_widths(values: &str) -> Result<String> {
    let mut rows = Vec::new();
    for token in values.split(',').map(str::trim) {
        if rows.len() >= 24 {
            return Err(invalid());
        }
        if let Some(percent) = token.strip_suffix('%') {
            let p = percent.parse::<f64>().map_err(|_| invalid())?;
            if !(1.0..=100.0).contains(&p) {
                return Err(invalid());
            }
            rows.push(format!("proportion {}", p / 100.0));
        } else {
            let pixels = token.parse::<u16>().map_err(|_| invalid())?;
            if pixels == 0 {
                return Err(invalid());
            }
            rows.push(format!("fixed {pixels}"));
        }
    }
    Ok(format!("{{\n        {}\n    }}", rows.join("\n        ")))
}
fn encode(name: &str, kind: Kind, v: &Value) -> Result<Option<String>> {
    match kind {
        Flag => return Ok(v.as_bool().ok_or_else(invalid)?.then(String::new)),
        Number(_, min, max) => {
            let value = v
                .as_f64()
                .filter(|x| (min..=max).contains(x))
                .ok_or_else(invalid)?;
            return Ok(Some(value.to_string()));
        }
        _ => (),
    }
    let raw = v
        .as_str()
        .filter(|v| v.len() <= 1024 && !v.chars().any(char::is_control))
        .ok_or_else(invalid)?;
    match kind {
        Choice(options) if !options.contains(&raw) => return Err(invalid()),
        Color(_)
            if !raw.starts_with('#')
                || !matches!(raw.len(), 7 | 9)
                || !raw[1..].bytes().all(|b| b.is_ascii_hexdigit()) =>
        {
            return Err(invalid());
        }
        Widths => return encode_widths(raw).map(Some),
        InitialWidth if raw.is_empty() => return Ok(Some("{}".into())),
        InitialWidth if raw.contains(',') => return Err(invalid()),
        InitialWidth => return encode_widths(raw).map(Some),
        _ => (),
    }
    if raw.is_empty() {
        return Ok(None);
    }
    if name == "layouts" {
        if raw.split(',').count() > 4 {
            return Err(invalid());
        }
        for layout in raw.split(',') {
            let dir = Path::new("/usr/share/X11/xkb/symbols");
            if layout.is_empty()
                || !layout
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || b"_-".contains(&b))
                || (dir.is_dir() && !dir.join(layout).is_file())
            {
                return Err(super::Error::new(
                    "invalid_value",
                    "Не найдена раскладка XKB. Укажите коды без пробелов, например us,ru.",
                ));
            }
        }
    }
    Ok(Some(v.to_string()))
}

pub(super) fn remove(s: &mut String, mut span: std::ops::Range<usize>) {
    if s[span.end..].starts_with(';') {
        span.end += 1;
    }
    s.replace_range(span, "");
}
pub(super) fn set(s: &str, path: &str, value: Option<String>) -> Result<String> {
    let tree = parse(s)?;
    let parts: Vec<_> = path.split('.').collect();
    let mut node = &tree;
    let mut next = s.to_owned();
    for (i, key) in parts.iter().enumerate() {
        if let Some(child) = node.single(key)? {
            node = child;
            continue;
        }
        let Some(arg) = value else { return Ok(next) };
        let mut entry = parts.last().unwrap().to_string();
        if !arg.is_empty() {
            entry.push(' ');
            entry.push_str(&arg);
        }
        for j in (i..parts.len() - 1).rev() {
            let indent = "    ".repeat(j);
            entry = format!("{} {{\n{indent}    {entry}\n{indent}}}", parts[j]);
        }
        let indent = "    ".repeat(i);
        if i == 0 {
            next.push_str(&format!("\n{entry}\n"));
        } else {
            let at = node.body()?.start;
            let end = if next[at..].starts_with('\n') {
                ""
            } else {
                "\n"
            };
            next.insert_str(at, &format!("\n{indent}{entry}{end}"));
        }
        return Ok(next);
    }
    match value {
        None => remove(&mut next, node.span()),
        Some(arg) if arg.starts_with('{') => {
            let body = node.body()?;
            if s[body.clone()].contains("//")
                || s[body.clone()].contains("/*")
                || s[body.clone()].contains("/-")
            {
                return Err(unsupported());
            }
            next.replace_range(body.start - 1..body.end + 1, &arg);
        }
        Some(arg) if !arg.is_empty() => {
            let [a] = node.args.as_slice() else {
                return Err(unsupported());
            };
            next.replace_range(a.clone(), &arg);
        }
        Some(_) => (),
    }
    Ok(next)
}
pub(super) fn update(mut s: String, patch: &Value, input: bool) -> Result<String> {
    for (field, val) in patch.as_object().ok_or_else(invalid)? {
        let specs = if input { INPUT } else { WINDOWS };
        let Some(&(name, path, kind)) = specs.iter().find(|f| f.0 == field) else {
            return Err(invalid());
        };
        s = set(&s, path, encode(name, kind, val)?)?;
    }
    Ok(s)
}
