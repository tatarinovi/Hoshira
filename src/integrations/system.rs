//! Desktop appearance. The parent owns file transactions, this module owns
//! the small GSettings snapshot needed to undo writes outside those files.
use super::Palette;
use crate::config::{Error, Result, absolute, replace};
use crate::preset;
use serde_json::{Value, json};
use std::{
    collections::{BTreeMap, BTreeSet},
    env, fs,
    path::{Path, PathBuf},
    process::Command,
};

const SCHEMA: &str = "org.gnome.desktop.interface";
const KEYS: &[&str] = &[
    "color-scheme",
    "accent-color",
    "gtk-theme",
    "font-name",
    "monospace-font-name",
    "cursor-size",
    "cursor-theme",
    "icon-theme",
];

fn theme_name(name: &str) -> bool {
    !name.starts_with('.')
        && name.len() <= 128
        && name.trim() == name
        && name
            .chars()
            .all(|c| c.is_alphanumeric() || "-_. +".contains(c))
}

fn themes() -> (BTreeSet<String>, BTreeSet<String>) {
    let mut roots = Vec::new();
    if let Some(home) = absolute("HOME") {
        roots.push(home.join(".icons"));
        roots.push(
            absolute("XDG_DATA_HOME")
                .unwrap_or_else(|| home.join(".local/share"))
                .join("icons"),
        );
    }
    let data = env::var_os("XDG_DATA_DIRS")
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "/usr/local/share:/usr/share".into());
    roots.extend(
        env::split_paths(&data)
            .filter(|p| p.is_absolute())
            .map(|p| p.join("icons")),
    );
    let (mut cursors, mut icons) = (BTreeSet::new(), BTreeSet::new());
    for entry in roots
        .iter()
        .filter_map(|path| fs::read_dir(path).ok())
        .flatten()
        .flatten()
    {
        let Ok(name) = entry.file_name().into_string() else {
            continue;
        };
        if !theme_name(&name) {
            continue;
        }
        if entry.path().join("cursors/left_ptr").is_file() {
            cursors.insert(name.clone());
        }
        if name != "hicolor"
            && fs::read_to_string(entry.path().join("index.theme")).is_ok_and(|s| {
                s.lines().any(|l| {
                    l.trim_start().starts_with("Directories=") && !l.trim_end().ends_with('=')
                })
            })
        {
            icons.insert(name);
        }
    }
    (cursors, icons)
}

fn query(program: &str, args: &[&str]) -> Option<String> {
    let out = Command::new(program).args(args).output().ok()?;
    out.status
        .success()
        .then(|| String::from_utf8_lossy(&out.stdout).trim().to_owned())
}

pub fn discover() -> Value {
    let (cursors, icons) = themes();
    let get = |k: &str| {
        query("gsettings", &["get", SCHEMA, k])
            .unwrap_or_default()
            .trim_matches('\'')
            .to_owned()
    };
    let mut cursor = get("cursor-theme");
    let mut size = get("cursor-size").parse::<u32>().unwrap_or(24);
    if let Ok(root) = preset::root()
        && let Ok(text) = fs::read_to_string(root.join("config.kdl"))
        && let Ok(tree) = preset::nodes::parse(&text)
        && let Ok(Some(block)) = tree.single("cursor")
    {
        for n in &block.children {
            if let [arg] = n.args.as_slice() {
                let val = text[arg.clone()].trim_matches('"');
                match n.name {
                    "xcursor-theme" => cursor = val.to_string(),
                    "xcursor-size" => size = val.parse().unwrap_or(size),
                    _ => {}
                }
            }
        }
    }
    let portal = env::var_os("DBUS_SESSION_BUS_ADDRESS")
        .and_then(|_| {
            query(
                "gdbus",
                &[
                    "call",
                    "--session",
                    "--timeout",
                    "1",
                    "--dest",
                    "org.freedesktop.portal.Desktop",
                    "--object-path",
                    "/org/freedesktop/portal/desktop",
                    "--method",
                    "org.freedesktop.portal.Settings.Read",
                    "org.freedesktop.appearance",
                    "color-scheme",
                ],
            )
        })
        .map(|s| {
            if s.contains("uint32 1") {
                "dark"
            } else if s.contains("uint32 2") {
                "light"
            } else {
                "default"
            }
        });
    json!({"cursors":cursors,"icons":icons,"cursor":cursor,"cursor_size":size,"icons_current":get("icon-theme"),"portal":portal})
}

fn rgb(color: &str) -> [u8; 3] {
    let [_, r, g, b] = u32::from_str_radix(color.trim_start_matches('#'), 16)
        .unwrap_or_default()
        .to_be_bytes();
    [r, g, b]
}

fn triplet(color: &str) -> String {
    let [r, g, b] = rgb(color);
    format!("{r},{g},{b}")
}

fn ink(p: &Palette) -> &'static str {
    let [r, g, b] = rgb(&p.accent).map(u32::from);
    if 299 * r + 587 * g + 114 * b >= 136000 {
        "#101010"
    } else {
        "#ffffff"
    }
}

// Compare hue, not luminosity: light pastel accents still map to saturated GNOME colors.
fn accent(color: &str) -> &'static str {
    let [r, g, b] = rgb(color).map(f64::from);
    let hi = r.max(g).max(b);
    let delta = hi - r.min(g).min(b);
    if delta < 17. {
        return "slate";
    }
    let hue = 60.
        * if hi == r {
            ((g - b) / delta).rem_euclid(6.)
        } else if hi == g {
            2. + (b - r) / delta
        } else {
            4. + (r - g) / delta
        };
    match hue as u16 {
        15..=37 => "orange",
        38..=74 => "yellow",
        75..=156 => "green",
        157..=189 => "teal",
        190..=251 => "blue",
        252..=305 => "purple",
        306..=347 => "pink",
        _ => "red",
    }
}

fn gtk_theme(light: bool) -> &'static str {
    if Path::new("/usr/share/themes/Breeze-Dark/gtk-3.0").is_dir() {
        if light { "Breeze" } else { "Breeze-Dark" }
    } else if light {
        "Adwaita"
    } else {
        "Adwaita-dark"
    }
}

// Change one key without serializing other groups, comments or localized keys.
fn put(text: &mut String, group: &str, key: &str, value: &str) {
    let header = format!("[{group}]");
    let mut in_group = false;
    let mut insertion = None;
    let mut at = 0;
    let mut found = None;
    for line in text.split_inclusive('\n') {
        let trimmed = line.trim();
        if trimmed.starts_with('[') && trimmed.ends_with(']') {
            in_group = trimmed == header;
        } else if in_group
            && trimmed
                .split_once('=')
                .is_some_and(|(k, _)| k.trim() == key)
        {
            found = Some(at..at + line.trim_end_matches(['\n', '\r']).len());
        }
        at += line.len();
        if in_group {
            insertion = Some(at);
        }
    }
    let assignment = format!("{key}={value}");
    if let Some(range) = found {
        text.replace_range(range, &assignment);
        return;
    }
    let nl = if text.contains("\r\n") { "\r\n" } else { "\n" };
    let pos = insertion.unwrap_or(text.len());
    let mut addition = String::new();
    if pos > 0 && !text[..pos].ends_with('\n') {
        addition.push_str(nl);
    }
    if insertion.is_none() {
        addition.push_str(&header);
        addition.push_str(nl);
    }
    addition.push_str(&assignment);
    addition.push_str(nl);
    text.insert_str(pos, &addition);
}

fn kde(text: &mut String, p: &Palette) {
    put(
        text,
        "General",
        "ColorScheme",
        if p.light { "BreezeLight" } else { "BreezeDark" },
    );
    put(text, "General", "AccentColor", &triplet(&p.accent));
    for (key, family) in [("font", &p.ui), ("fixed", &p.mono)] {
        put(
            text,
            "General",
            key,
            &format!("{family},{},-1,5,50,0,0,0,0,0", p.size),
        );
    }
    if !p.icons.is_empty() {
        put(text, "Icons", "Theme", &p.icons);
    }
    for role in ["Window", "Button", "View", "Header", "Selection", "Tooltip"] {
        let section = format!("Colors:{role}");
        let selection = role == "Selection";
        let fg = if selection { ink(p) } else { &p.foreground };
        let bg = if selection { &p.accent } else { &p.background };
        for (key, color) in [
            ("BackgroundNormal", bg.as_str()),
            ("BackgroundAlternate", bg),
            ("ForegroundNormal", fg),
            ("ForegroundInactive", &p.muted),
            ("ForegroundLink", &p.accent),
            ("DecorationFocus", &p.accent),
            ("DecorationHover", &p.secondary),
        ] {
            put(text, &section, key, &triplet(color));
        }
    }
}

fn cursor_config(original: &str, p: &Palette) -> Result<String> {
    let tree = preset::nodes::parse(original)?;
    let block = tree.single("cursor")?;
    let mut insert = String::new();
    let mut edits = Vec::new();
    for (key, value) in [
        ("xcursor-theme", format!("\"{}\"", p.cursor)),
        ("xcursor-size", p.cursor_size.to_string()),
    ] {
        if key == "xcursor-theme" && p.cursor.is_empty()
            || key == "xcursor-size" && p.cursor_size == 0
        {
            continue;
        }
        if let Some(n) = block.map(|b| b.single(key)).transpose()?.flatten() {
            let [arg] = n.args.as_slice() else {
                return Err(Error::new(
                    "unsupported_preset",
                    "Не удалось распознать параметры курсора",
                ));
            };
            edits.push((arg.clone(), value));
        } else {
            insert.push_str(&format!("    {key} {value}\n"));
        }
    }
    let mut next = original.to_owned();
    if !insert.is_empty() {
        if let Some(b) = block {
            next.insert_str(b.body()?.end, &format!("\n{insert}"));
        } else {
            next.push_str(&format!("\ncursor {{\n{insert}}}\n"));
        }
    }
    edits.sort_by_key(|(r, _)| std::cmp::Reverse(r.start));
    for (range, value) in edits {
        next.replace_range(range, &value);
    }
    Ok(next)
}

// Reverse only our cursor edits. Replacing the whole old KDL would also undo
// the user's changes to hotkeys, display rules or even cursor behaviour.
pub fn rebase_cursor(original: &str, applied: &str, current: &str) -> Option<String> {
    if applied == original {
        return Some(current.to_owned());
    }
    let trees = [original, applied, current].map(preset::nodes::parse);
    let [Ok(orig), Ok(last), Ok(now)] = trees else {
        return None;
    };
    let old = orig.single("cursor").ok()?;
    let prev = last.single("cursor").ok()??;
    let live = now.single("cursor").ok()??;
    let mut result = current.to_owned();
    if applied[prev.span()] == current[live.span()] {
        if let Some(old) = old {
            result.replace_range(live.span(), &original[old.span()]);
        } else {
            // cursor_config appends one leading and one trailing newline.
            let mut range = live.span();
            if current[..range.start].ends_with("\n\n")
                || &current[..range.start] == "\n"
                || &current[range.end..] == "\n" && current[..range.start].ends_with('\n')
            {
                range.start -= 1;
            }
            if current[range.end..].starts_with('\n') {
                range.end += 1;
            }
            result.replace_range(range, "");
        }
    } else {
        let mut edits = Vec::new();
        for key in ["xcursor-theme", "xcursor-size"] {
            let before = old.map(|n| n.single(key)).transpose().ok()?.flatten();
            let after = prev.single(key).ok()?;
            let value = |n: &preset::nodes::Node<'_>| match n.args.as_slice() {
                [arg] => Some(arg.clone()),
                _ => None,
            };
            let a = before.and_then(value).map(|r| &original[r]);
            let b = after.and_then(value).map(|r| &applied[r]);
            if a == b {
                continue;
            }
            let n = live.single(key).ok()??;
            let arg = value(n)?;
            if Some(&current[arg.clone()]) != b {
                return None;
            }
            if let Some(previous) = a {
                edits.push((arg, previous));
            } else {
                edits.push((n.span(), ""));
            }
        }
        edits.sort_by_key(|(r, _)| std::cmp::Reverse(r.start));
        for (range, value) in edits {
            result.replace_range(range, value);
        }
    }
    preset::nodes::parse(&result).ok()?;
    Some(result)
}

pub fn plan(
    _app: &str,
    config: &Path,
    p: &Palette,
    read: &dyn Fn(&Path) -> Result<Option<String>>,
) -> Result<Vec<(PathBuf, String)>> {
    if !theme_name(&p.cursor) || !theme_name(&p.icons) {
        return Err(Error::new(
            "invalid_value",
            "Недопустимое имя темы курсора или значков",
        ));
    }
    let mut files = Vec::new();
    for gtk in ["gtk-3.0", "gtk-4.0"] {
        let path = config.join(gtk).join("settings.ini");
        let mut ini = read(&path)?.unwrap_or_default();
        let mut set = |key: &str, value: &str| put(&mut ini, "Settings", key, value);
        set(
            "gtk-application-prefer-dark-theme",
            if p.light { "false" } else { "true" },
        );
        set("gtk-font-name", &format!("{} {}", p.ui, p.size));
        if gtk == "gtk-3.0" {
            set("gtk-theme-name", gtk_theme(p.light));
        }
        if !p.icons.is_empty() {
            set("gtk-icon-theme-name", &p.icons);
        }
        if !p.cursor.is_empty() {
            set("gtk-cursor-theme-name", &p.cursor);
        }
        if p.cursor_size != 0 {
            set("gtk-cursor-theme-size", &p.cursor_size.to_string());
        }
        files.push((path, ini));
        let path = config.join(gtk).join("gtk.css");
        let mut css = read(&path)?.unwrap_or_default();
        css.push_str("\n/* Hoshira */\n");
        for (key, color) in [
            ("accent_color", p.accent.as_str()),
            ("accent_bg_color", &p.accent),
            ("accent_fg_color", ink(p)),
            ("theme_selected_bg_color", &p.accent),
            ("theme_selected_fg_color", ink(p)),
            ("theme_selected_bg_color_breeze", &p.accent),
            ("theme_selected_fg_color_breeze", ink(p)),
            ("theme_bg_color_breeze", &p.background),
            ("theme_fg_color_breeze", &p.foreground),
            ("theme_view_bg_color_breeze", &p.background),
            ("theme_view_fg_color_breeze", &p.foreground),
        ] {
            css.push_str(&format!("@define-color {key} {color};\n"));
        }
        files.push((path, css));
    }
    let path = config.join("kdeglobals");
    let mut ini = read(&path)?.unwrap_or_default();
    kde(&mut ini, p);
    files.push((path, ini));
    if !p.cursor.is_empty() || p.cursor_size != 0 {
        let path = config.join("kcminputrc");
        let mut ini = read(&path)?.unwrap_or_default();
        if !p.cursor.is_empty() {
            put(&mut ini, "Mouse", "cursorTheme", &p.cursor);
        }
        if p.cursor_size != 0 {
            put(&mut ini, "Mouse", "cursorSize", &p.cursor_size.to_string());
        }
        files.push((path, ini));
        let root = config.join("niri");
        let path = root.join("config.kdl");
        if let Some(text) = read(&path)? {
            let next = cursor_config(&text, p)?;
            if text != next {
                preset::validate(&root, "config.kdl", &next)?;
                files.push((path, next));
            }
        }
    }
    Ok(files)
}

type Values = BTreeMap<String, Option<String>>;

fn settings(p: &Palette) -> Values {
    let mut values = Values::new();
    let mut string = |key: &str, value: &str| {
        // Match GLib's canonical choice of quotes for names like O'Brien.
        let quote = if value.contains('\'') { '"' } else { '\'' };
        let escaped = value
            .replace('\\', "\\\\")
            .replace(quote, &format!("\\{quote}"));
        values.insert(key.into(), Some(format!("{quote}{escaped}{quote}")));
    };
    string(
        "color-scheme",
        if p.light {
            "prefer-light"
        } else {
            "prefer-dark"
        },
    );
    string("accent-color", accent(&p.accent));
    string("gtk-theme", gtk_theme(p.light));
    string("font-name", &format!("{} {}", p.ui, p.size));
    string("monospace-font-name", &format!("{} {}", p.mono, p.size));
    if !p.cursor.is_empty() {
        string("cursor-theme", &p.cursor);
    }
    if !p.icons.is_empty() {
        string("icon-theme", &p.icons);
    }
    if p.cursor_size != 0 {
        values.insert("cursor-size".into(), Some(p.cursor_size.to_string()));
    }
    values
}

fn settings_error() -> Error {
    Error::new(
        "desktop_settings",
        "Не удалось изменить тему рабочего стола через GSettings",
    )
}

fn current(key: &str) -> Result<Option<String>> {
    // An unset dconf value must stay unset after restoration, even if the
    // schema's default has changed since enabling the integration.
    if env::var_os("GSETTINGS_BACKEND").is_none_or(|v| v == "dconf")
        && let Some(value) = query(
            "dconf",
            &["read", &format!("/org/gnome/desktop/interface/{key}")],
        )
    {
        return Ok((!value.is_empty()).then_some(value));
    }
    query("gsettings", &["get", SCHEMA, key])
        .map(Some)
        .ok_or_else(settings_error)
}

fn set(key: &str, value: &Option<String>) -> Result<()> {
    let ok = if let Some(v) = value {
        query("gsettings", &["set", SCHEMA, key, v])
    } else {
        query("gsettings", &["reset", SCHEMA, key])
    };
    // A backend write can report success despite a missing session bus.
    if ok.is_none() || &current(key)? != value {
        return Err(settings_error());
    }
    Ok(())
}

pub fn apply(palette: Option<&Palette>, state: &Path) -> Result<()> {
    let path = state.join("gsettings.json");
    let mut original: Values = match fs::read(&path) {
        Ok(bytes) => serde_json::from_slice(&bytes).map_err(|_| settings_error())?,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound && palette.is_none() => return Ok(()),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Values::new(),
        Err(e) => return Err(e.into()),
    };
    let Some(keys) = query("gsettings", &["list-keys", SCHEMA]) else {
        return if original.is_empty() {
            Ok(())
        } else {
            Err(settings_error())
        };
    };
    let mut target = palette.map(settings).unwrap_or_default();
    target.retain(|k, _| keys.lines().any(|key| key == k));
    for (k, v) in &original {
        if !KEYS.contains(&k.as_str()) {
            return Err(settings_error());
        }
        target.entry(k.clone()).or_insert_with(|| v.clone());
    }
    let mut changes = Vec::new();
    for (k, v) in &target {
        let old = current(k)?;
        original.entry(k.clone()).or_insert_with(|| old.clone());
        if &old != v {
            changes.push((k, v, old));
        }
    }
    if palette.is_some() {
        fs::create_dir_all(state)?;
        replace(
            &path,
            &serde_json::to_vec(&original).map_err(|_| settings_error())?,
        )?;
    }
    for (idx, (key, val, _)) in changes.iter().enumerate() {
        if let Err(err) = set(key, val) {
            for (k, _, old) in changes[..=idx].iter().rev() {
                let _ = set(k, old);
            }
            return Err(err);
        }
    }
    if palette.is_none() {
        fs::remove_file(path)?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn palette() -> Palette {
        Palette {
            light: false,
            accent: "#54b8a8".into(),
            secondary: "#9966ee".into(),
            background: "#222222".into(),
            foreground: "#ffffff".into(),
            muted: "#aaaaaa".into(),
            warning: "#ff4422".into(),
            ui: "Onest".into(),
            mono: "Monospace".into(),
            size: 11,
            opacity: 82,
            logo: String::new(),
            cursor: "".into(),
            cursor_size: 0,
            icons: "breeze".into(),
        }
    }

    #[test]
    fn preserve_other_keys_and_groups() {
        let mut ini = "[Other]\r\nfont=old\r\n[General]\r\n# note\r\nfont = old\r\n[Extra]\r\nx=y"
            .to_string();
        put(&mut ini, "General", "font", "Onest");
        put(&mut ini, "General", "color", "1,2,3");
        assert_eq!(
            ini,
            "[Other]\r\nfont=old\r\n[General]\r\n# note\r\nfont=Onest\r\ncolor=1,2,3\r\n[Extra]\r\nx=y"
        );
    }

    #[test]
    fn gtk_and_kde_apply_from_original() {
        let mut p = palette();
        let root = Path::new("/config");
        for light in [false, true] {
            p.light = light;
            let files = plan("system", root, &p, &|path| {
                Ok(if path.ends_with("gtk.css") {
                    Some("@import 'local.css';".into())
                } else {
                    None
                })
            })
            .unwrap()
            .into_iter()
            .collect::<BTreeMap<_, _>>();
            assert_eq!(files.len(), 5);
            let gtk = &files[&root.join("gtk-3.0/settings.ini")];
            assert!(gtk.contains(&format!("gtk-application-prefer-dark-theme={}", !light)));
            assert!(!gtk.contains("cursor"));
            assert!(files[&root.join("gtk-4.0/gtk.css")].starts_with("@import 'local.css';\n"));
            let kde = &files[&root.join("kdeglobals")];
            assert!(kde.contains("AccentColor=84,184,168"));
            assert!(kde.contains("fixed=Monospace,11,"));
            assert!(kde.contains("Theme=breeze"));
        }
        p.cursor = "../bad".into();
        assert!(plan("system", root, &p, &|_| Ok(None)).is_err());
    }

    #[test]
    fn cursor_patch_preserves_comments_and_other_nodes() {
        let mut p = palette();
        p.cursor = "Vimix-cursors".into();
        p.cursor_size = 32;
        let source =
            "cursor {\n  xcursor-theme \"Old\" // keep\n  hide-when-typing\n  xcursor-size 16\n}\n";
        let after = cursor_config(source, &p).unwrap();
        assert_eq!(
            after,
            source.replace("Old", "Vimix-cursors").replace("16", "32")
        );
        assert!(cursor_config(&source.repeat(2), &p).is_err());
        assert!(cursor_config("", &p).unwrap().contains("xcursor-size 32"));
    }

    #[test]
    fn rebase_keeps_external_edits_and_detects_conflicts() {
        let mut p = palette();
        p.cursor_size = 32;
        let src = "cursor {\n  xcursor-size 24\n  xcursor-theme \"First\"\n}\n";
        let applied = cursor_config(src, &p).unwrap();
        for (from, to) in [
            ("First", "Second"),
            ("}\n", "}\ninclude \"cfg/input.kdl\"\n"),
            ("32", "32 // my comment"),
        ] {
            let current = applied.replace(from, to);
            let expected = if from == "32" {
                src.replace("24", "24 // my comment")
            } else {
                src.replace(from, to)
            };
            assert_eq!(rebase_cursor(src, &applied, &current), Some(expected));
        }
        assert!(rebase_cursor(src, &applied, &applied.replace("32", "48")).is_none());
        let src = "input {}\n";
        let applied = cursor_config(src, &p).unwrap();
        assert_eq!(
            rebase_cursor(src, &applied, &format!("{applied}layout {{}}\n")),
            Some("input {}\nlayout {}\n".into())
        );
    }

    #[test]
    fn gsettings_round_trip() {
        // No process-wide environment writes and no contact with the real bus.
        if env::var_os("HOSHIRA_TEST_KEYFILE").is_none() {
            if query("gsettings", &["list-keys", SCHEMA]).is_none() {
                return;
            }
            let path = env::temp_dir().join(format!("hoshira-system-{}", std::process::id()));
            fs::create_dir(&path).unwrap();
            let status = Command::new(env::current_exe().unwrap())
                .args([
                    "--exact",
                    "integrations::system::tests::gsettings_round_trip",
                    "--nocapture",
                ])
                .env("HOSHIRA_TEST_KEYFILE", "1")
                .env("GSETTINGS_BACKEND", "keyfile")
                .env_remove("DBUS_SESSION_BUS_ADDRESS")
                .env_remove("DISPLAY")
                .env_remove("WAYLAND_DISPLAY")
                .env("HOME", &path)
                .env("XDG_CONFIG_HOME", &path)
                .env("XDG_RUNTIME_DIR", &path)
                .env("XDG_CACHE_HOME", &path)
                .env("XDG_DATA_HOME", &path)
                .status()
                .unwrap();
            let passed = path.join("ok").exists();
            fs::remove_dir_all(path).unwrap();
            assert!(status.success() && passed);
            return;
        }
        assert_eq!(env::var("GSETTINGS_BACKEND").unwrap(), "keyfile");
        let root = absolute("XDG_CONFIG_HOME").unwrap();
        assert!(
            root.file_name()
                .unwrap()
                .to_string_lossy()
                .starts_with("hoshira-system-")
        );
        let state = root.join("snapshot");
        let original = current("color-scheme").unwrap();
        let mut p = palette();
        p.ui = "O'Brien Sans".into();
        apply(Some(&p), &state).unwrap();
        assert_eq!(
            current("color-scheme").unwrap().as_deref(),
            Some("'prefer-dark'")
        );
        p.light = true;
        apply(Some(&p), &state).unwrap();
        assert_eq!(
            current("color-scheme").unwrap().as_deref(),
            Some("'prefer-light'")
        );
        apply(None, &state).unwrap();
        assert_eq!(current("color-scheme").unwrap(), original);
        assert!(!state.join("gsettings.json").exists());
        fs::write(root.join("ok"), "").unwrap();
    }
}
