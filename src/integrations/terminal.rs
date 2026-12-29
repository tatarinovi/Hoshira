//! Render from the saved original, never from an already tinted copy.
use super::Palette;
use crate::config::{Error, Result};
use serde_json::{Value, json};
use std::{
    fmt::Write,
    path::{Path, PathBuf},
};

pub fn plan(
    app: &str,
    config: &Path,
    palette: &Palette,
    read: &dyn Fn(&Path) -> Result<Option<String>>,
) -> Result<Vec<(PathBuf, String)>> {
    let p = palette;
    let name = match app {
        "kitty" => "kitty/kitty.conf",
        "btop" => "btop/btop.conf",
        "starship" => "starship.toml",
        "fastfetch" => "fastfetch/config.jsonc",
        _ => return Err(invalid("Неизвестная интеграция терминала")),
    };
    let target = config.join(name);
    let original = read(&target)?.unwrap_or_default();
    let mut files = Vec::new();
    let updated = match app {
        "kitty" => {
            if p.mono.chars().any(char::is_control) || p.mono.trim().is_empty() {
                return Err(invalid("Неверное имя шрифта Kitty"));
            }
            files.push((config.join("kitty/sorae.conf"), kitty(p)));
            let base = if original.trim().is_empty() {
                include_str!("../../integrations/kitty.conf")
            } else {
                &original
            };
            format!("{base}\n# Sorae\ninclude sorae.conf\n")
        }
        "btop" => {
            files.push((config.join("btop/themes/Sorae.theme"), btop(p)));
            // btop rewrites sparse files on exit. Seed new files with its own
            // complete defaults so the backup manager can recognize them.
            let original = if original.trim().is_empty() {
                std::process::Command::new("/usr/bin/btop")
                    .arg("--default-config")
                    .output()
                    .ok()
                    .filter(|r| r.status.success())
                    .and_then(|r| String::from_utf8(r.stdout).ok())
                    .filter(|v| {
                        v.starts_with("#? Config file for btop") && v.contains("color_theme =")
                    })
                    .unwrap_or_default()
            } else {
                original
            };
            let mut text = String::new();
            let mut found = false;
            for line in original.split_inclusive('\n') {
                if line
                    .split_once('=')
                    .is_some_and(|(key, _)| key.trim() == "color_theme")
                {
                    text.push_str("color_theme = \"Sorae\"\n");
                    found = true;
                } else {
                    text.push_str(line);
                }
            }
            if !found {
                text.push_str("\ncolor_theme = \"Sorae\"\n");
            }
            text
        }
        "starship" => starship(&original, p)?,
        _ => fastfetch(&original, p)?,
    };
    files.push((target, updated));
    Ok(files)
}

fn invalid(message: &str) -> Error {
    Error::new("invalid_value", message)
}

fn kitty(p: &Palette) -> String {
    let mut text = format!(
        "# Sorae\nfont_family {}\nfont_size {}\nbackground_opacity {:.2}\ndynamic_background_opacity yes\nforeground {}\nbackground {}\ncursor {}\ncursor_text_color {}\nselection_background {}\nselection_foreground {}\nactive_border_color {}\ninactive_border_color {}\nactive_tab_background {}\nactive_tab_foreground {}\ninactive_tab_background {}\ninactive_tab_foreground {}\n",
        p.mono,
        p.size,
        f32::from(p.opacity) / 100.,
        p.foreground,
        p.background,
        p.accent,
        p.background,
        p.accent,
        p.background,
        p.accent,
        p.muted,
        p.accent,
        p.background,
        p.background,
        p.muted
    );
    text.push_str("symbol_map U+E7A8,U+E718,U+E73C,U+F017,U+F044,U+F055,U+F071,U+F07C,U+F252,U+F418 MesloLGS Nerd Font\n");
    // Retain the terminal's semantic red / green / yellow distinction.
    let (red, green, yellow, purple, black, white) = if p.light {
        (
            "#ac3040", "#28774a", "#926200", "#883a9e", "#252833", "#f5f6fa",
        )
    } else {
        (
            "#ff8296", "#84daa0", "#f7ce78", "#d6a5f6", "#1d2029", "#e6eaf0",
        )
    };
    for (i, color) in [
        black,
        red,
        green,
        yellow,
        &p.secondary,
        purple,
        &p.accent,
        white,
        &p.muted,
        &p.warning,
        green,
        yellow,
        &p.secondary,
        purple,
        &p.accent,
        white,
    ]
    .iter()
    .enumerate()
    {
        writeln!(text, "color{i} {color}").unwrap();
    }
    text
}

fn btop(p: &Palette) -> String {
    let mut text = String::from("# Sorae\n");
    for (color, keys) in [
        (&p.background, "main_bg selected_fg followed_fg"),
        (&p.foreground, "main_fg title graph_text"),
        (&p.accent, "selected_bg hi_fg cpu_box proc_box proc_misc"),
        (&p.secondary, "mem_box net_box followed_bg"),
        (&p.muted, "inactive_fg div_line meter_bg"),
    ] {
        for key in keys.split_whitespace() {
            writeln!(text, "theme[{key}]=\"{color}\"").unwrap();
        }
    }
    for key in [
        "temp",
        "cpu",
        "free",
        "cached",
        "available",
        "used",
        "download",
        "upload",
        "process",
    ] {
        let end = if matches!(key, "temp" | "cpu" | "used" | "process") {
            &p.warning
        } else {
            &p.foreground
        };
        writeln!(
            text,
            "theme[{key}_start]=\"{}\"\ntheme[{key}_mid]=\"{}\"\ntheme[{key}_end]=\"{end}\"",
            p.secondary, p.accent
        )
        .unwrap();
    }
    text
}

fn tint(base: &str, overlay: &str) -> String {
    let mut color = String::from("#");
    for i in [1, 3, 5] {
        let channel = |s: &str| u16::from_str_radix(&s[i..i + 2], 16).unwrap();
        write!(color, "{:02x}", (3 * channel(base) + channel(overlay)) / 4).unwrap();
    }
    color
}

fn starship(original: &str, p: &Palette) -> Result<String> {
    let default_prompt = original.trim().is_empty();
    let original = if default_prompt {
        include_str!("../../integrations/starship.toml")
    } else {
        original
    };
    // Only touch the root palette selector. Never rewrite module bodies.
    let mut result = String::new();
    let mut selected = false;
    let mut body = false;
    let mut multiline = None;
    for line in original.split_inclusive('\n') {
        let code = line.trim_start();
        if let Some(delimiter) = multiline {
            if code.contains(delimiter) {
                multiline = None;
            }
        } else if !body && !code.starts_with('#') {
            if code.starts_with('[') {
                body = true;
            } else if let Some((key, value)) = code.split_once('=') {
                let key = key.trim().trim_matches(['\'', '"']);
                if key == "palettes" {
                    return Err(invalid(
                        "В Starship уже есть встроенная таблица palettes. Используйте отдельные секции палитр.",
                    ));
                }
                if key == "palette" {
                    if selected {
                        return Err(invalid("Повторяющаяся настройка palette в Starship"));
                    }
                    selected = true;
                    result.push_str("palette = \"sorae\"\n");
                    continue;
                }
                for marker in ["\"\"\"", "'''"] {
                    if value
                        .trim_start()
                        .strip_prefix(marker)
                        .is_some_and(|s| !s.contains(marker))
                    {
                        multiline = Some(marker);
                    }
                }
            }
        }
        result.push_str(line);
    }
    if multiline.is_some()
        || original.lines().any(|l| {
            l.split('#')
                .next()
                .unwrap_or("")
                .replace([' ', '\t', '"', '\''], "")
                .starts_with("[palettes.sorae]")
        })
    {
        return Err(invalid(
            "Проверьте конфигурацию Starship и освободите имя palettes.sorae",
        ));
    }
    if !selected {
        result.insert_str(0, "palette = \"sorae\"\n");
    }
    writeln!(result, "\n[palettes.sorae]").unwrap();
    if default_prompt {
        writeln!(result, "soft = \"{}\"", tint(&p.muted, &p.background)).unwrap();
    }
    for (color, names) in [
        (&p.accent, "cyan bright-cyan green bright-green"),
        (
            &p.secondary,
            "blue bright-blue purple bright-purple magenta bright-magenta",
        ),
        (&p.warning, "red bright-red"),
        (&p.muted, "bright-black"),
    ] {
        for name in names.split_whitespace() {
            writeln!(result, "{name} = \"{color}\"").unwrap();
        }
    }
    Ok(result)
}

// Mirrored half-sprite, two pixel rows per terminal cell. Only the wordmark
// follows the theme; the fur keeps its colours on light and dark backgrounds.
fn fox_logo(accent: &str) -> String {
    let colors = [
        "492d35", "c05131", "ed703a", "ff994d", "ffbc64", "ffba97", "974138", "fff1cf", "edbc87",
        "211e2b",
    ];
    let rgb = |hex: &str| {
        let n = u32::from_str_radix(hex, 16).unwrap();
        format!("{};{};{}", n >> 16, (n >> 8) & 255, n & 255)
    };
    let colors = colors.map(rgb);
    let mut logo = String::new();
    let mut rows = include_str!("fox.txt").lines();
    while let (Some(top), Some(bottom)) = (rows.next(), rows.next()) {
        let mut last = None;
        for x in (0..19).chain((0..19).rev()) {
            let pixel = |row: &str| {
                row.as_bytes()
                    .get(x)
                    .and_then(|v| b"dcfahpmwek".iter().position(|c| c == v))
            };
            let (a, b) = (pixel(top), pixel(bottom));
            let style = (a.or(b), b.filter(|_| a.is_some() && a != b));
            if last != Some(style) {
                logo.push_str("\x1b[0m");
                if let Some(fg) = style.0 {
                    write!(logo, "\x1b[38;2;{}m", colors[fg]).unwrap();
                }
                if let Some(bg) = style.1 {
                    write!(logo, "\x1b[48;2;{}m", colors[bg]).unwrap();
                }
                last = Some(style);
            }
            logo.push(match (a, b) {
                (None, None) => ' ',
                (None, Some(_)) => '▄',
                _ if a == b => '█',
                _ => '▀',
            });
        }
        logo.push_str("\x1b[0m\n");
    }
    write!(
        logo,
        "\n         \x1b[38;2;{}mH  O  S  H  I  R  A\x1b[0m",
        rgb(&accent[1..])
    )
    .unwrap();
    logo
}

fn fastfetch(original: &str, p: &Palette) -> Result<String> {
    let (kind, source) = match p.logo.as_str() {
        "sorae" => ("data-raw", fox_logo(&p.accent)),
        "none" => ("none", String::new()),
        _ => ("auto", String::new()),
    };
    let mut patch = json!({
        "logo":{"type":kind,"source":source,"color":{"1":p.accent,"2":p.secondary}},
        "display":{"color":{"keys":p.accent,"title":p.secondary,"output":p.foreground,"separator":p.muted}}
    });
    if original.trim().is_empty() {
        let track = tint(&p.background, &p.muted);
        patch["display"]["separator"] = json!("  ");
        patch["display"]["key"] = json!({"width":12});
        patch["display"]["percent"] = json!({"type":3});
        patch["display"]["bar"] = json!({"width":14,"char":{"elapsed":"━","total":"━"},"color":{"elapsed":p.secondary,"total":track},"border":{"left":"","right":""}});
        patch["logo"]["padding"] = json!({"top":1,"right":6});
        patch["modules"] = json!([
            "break",
            {"type":"title","format":"{user-name-colored}  ·  {host-name-colored}"},
            "break",
            {"type":"os","key":"OS","format":"{name}"},
            {"type":"kernel","key":"Kernel","format":"{release}"},
            {"type":"packages","key":"Packages","format":"{all}"},
            {"type":"uptime","key":"Uptime","format":"{?days}{days}d {?}{hours}h {minutes}m"},
            "break",
            {"type":"wm","key":"Session","format":"{pretty-name}  /  {protocol-name}"},
            {"type":"shell","key":"Shell","format":"{pretty-name} {version}"},
            {"type":"terminal","key":"Terminal","format":"{pretty-name} {version}"},
            "break",
            {"type":"cpu","key":"CPU","format":"{name}"},
            {"type":"gpu","key":"GPU","format":"{name:36}"},
            "break",
            {"type":"cpuusage","key":"CPU load","format":"{avg-bar}  {avg}"},
            {"type":"memory","key":"Memory","format":"{percentage-bar}  {percentage}   {used} / {total}"},
            {"type":"disk","key":"{mountpoint}","format":"{size-percentage-bar}  {size-percentage}   {size-used} / {size-total}","showExternal":true,"showSubvolumes":false}
        ]);
        return Ok(format!("{patch:#}\n"));
    }
    let clean = clean_jsonc(original)?;
    merge_object(original, &clean, &patch)
}

fn bad_json() -> Error {
    invalid("Проверьте формат JSONC в fastfetch/config.jsonc")
}

// Keep byte offsets stable so comments, custom modules and whitespace outside
// managed values survive edits. Parse the masked representation with serde.
pub(super) fn clean_jsonc(input: &str) -> Result<String> {
    let mut bytes = input.as_bytes().to_vec();
    let mut i = 0;
    let mut comma = None;
    while i < bytes.len() {
        match bytes[i] {
            b'/' if bytes.get(i + 1) == Some(&b'/') => {
                while i < bytes.len() && bytes[i] != b'\n' {
                    bytes[i] = b' ';
                    i += 1;
                }
            }
            b'/' if bytes.get(i + 1) == Some(&b'*') => {
                let start = i;
                i += 2;
                while i + 1 < bytes.len() && &bytes[i..i + 2] != b"*/" {
                    i += 1;
                }
                if i + 1 >= bytes.len() {
                    return Err(bad_json());
                }
                i += 2;
                bytes[start..i].fill(b' ');
            }
            b'"' => {
                comma = None;
                i += 1;
                while i < bytes.len() && bytes[i] != b'"' {
                    i += if bytes[i] == b'\\' { 2 } else { 1 };
                }
                i += 1;
            }
            c => {
                if !c.is_ascii_whitespace() {
                    if matches!(c, b'}' | b']')
                        && let Some(k) = comma
                    {
                        bytes[k] = b' ';
                    }
                    comma = (c == b',').then_some(i);
                }
                i += 1;
            }
        }
    }
    let clean = String::from_utf8(bytes).map_err(|_| bad_json())?;
    serde_json::from_str::<Value>(&clean).map_err(|_| bad_json())?;
    Ok(clean)
}

pub(super) fn merge_object(original: &str, clean: &str, patch: &Value) -> Result<String> {
    let mut keys = patch.as_object().ok_or_else(bad_json)?.clone();
    let mut edits = Vec::new();
    let start = clean.find('{').ok_or_else(bad_json)? + 1;
    if !clean.trim_start().starts_with('{') {
        return Err(bad_json());
    }
    let mut tail = clean[start..].trim_start();
    let has_keys = !tail.starts_with('}');
    let mut seen = std::collections::HashSet::new();
    while !tail.starts_with('}') {
        let mut stream = serde_json::Deserializer::from_str(tail).into_iter::<String>();
        let key = stream
            .next()
            .ok_or_else(bad_json)?
            .map_err(|_| bad_json())?;
        tail = tail[stream.byte_offset()..]
            .trim_start()
            .strip_prefix(':')
            .ok_or_else(bad_json)?
            .trim_start();
        let from = clean.len() - tail.len();
        let mut stream = serde_json::Deserializer::from_str(tail).into_iter::<Value>();
        let value = stream
            .next()
            .ok_or_else(bad_json)?
            .map_err(|_| bad_json())?;
        let to = from + stream.byte_offset();
        if !seen.insert(key.clone()) {
            return Err(bad_json());
        }
        if let Some(update) = keys.remove(&key) {
            let replacement = if update.is_object() && value.is_object() {
                merge_object(&original[from..to], &clean[from..to], &update)?
            } else {
                update.to_string()
            };
            edits.push((from..to, replacement));
        }
        tail = clean[to..].trim_start();
        if let Some(next) = tail.strip_prefix(',') {
            tail = next.trim_start();
        }
    }
    let mut result = original.to_owned();
    for (range, replacement) in edits.into_iter().rev() {
        result.replace_range(range, &replacement);
    }
    if !keys.is_empty() {
        let add = Value::Object(keys).to_string();
        if has_keys {
            result.insert(start, ',');
        }
        result.insert_str(start, &add[1..add.len() - 1]);
    }
    Ok(result)
}

pub fn reload(app: &str) {
    let signal = match app {
        "btop" => "USR2",
        "kitty" => "USR1",
        _ => return,
    };
    if cfg!(test) || std::env::var_os("WAYLAND_DISPLAY").is_none() {
        return;
    }
    let Some(home) = std::env::var_os("HOME") else {
        return;
    };
    let Ok(entries) = std::fs::read_dir("/proc") else {
        return;
    };
    let executable = Path::new("/usr/bin").join(app);
    for entry in entries.flatten() {
        let path = entry.path();
        if std::fs::read_link(path.join("exe")).ok().as_deref() != Some(executable.as_path()) {
            continue;
        }
        let Ok(vars) = std::fs::read(path.join("environ")) else {
            continue;
        };
        let env_value = |name: &[u8]| vars.split(|&b| b == 0).find_map(|v| v.strip_prefix(name));
        let runtime = std::env::var_os("XDG_RUNTIME_DIR");
        let display = std::env::var_os("WAYLAND_DISPLAY");
        if env_value(b"HOME=") != Some(home.as_encoded_bytes())
            || env_value(b"XDG_RUNTIME_DIR=") != runtime.as_ref().map(|s| s.as_encoded_bytes())
            || env_value(b"WAYLAND_DISPLAY=") != display.as_ref().map(|s| s.as_encoded_bytes())
        {
            continue;
        }
        let _ = std::process::Command::new("/usr/bin/kill")
            .args(["--require-handler", "-s", signal])
            .arg(entry.file_name())
            .status();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn palette() -> Palette {
        Palette {
            light: false,
            accent: "#aaddcc".into(),
            secondary: "#bbeeff".into(),
            background: "#1c2025".into(),
            foreground: "#eeeeee".into(),
            muted: "#888888".into(),
            warning: "#ff4433".into(),
            ui: "Onest".into(),
            mono: "JetBrains Mono".into(),
            size: 12,
            opacity: 80,
            logo: "sorae".into(),
            cursor: String::new(),
            cursor_size: 24,
            icons: String::new(),
        }
    }

    #[test]
    fn fastfetch_preserves_comments_and_user_modules() {
        let src = r#"{
          // Группа
          "modules":[{"type":"custom","format":"https://site/* */\"name"},],
          "logo":{"padding":{"left":4},"color":{"4":"green"},},
          "display":{"color":"cyan","separator":" = "}, /* примечание */
        }"#;
        let p = palette();
        let updated = fastfetch(src, &p).unwrap();
        assert!(updated.contains("// Группа") && updated.contains("/* примечание */"));
        let parsed: Value = serde_json::from_str(&clean_jsonc(&updated).unwrap()).unwrap();
        assert_eq!(parsed["modules"][0]["format"], "https://site/* */\"name");
        assert_eq!(parsed["logo"]["padding"]["left"], 4);
        assert_eq!(parsed["logo"]["color"]["4"], "green");
        assert_eq!(parsed["display"]["separator"], " = ");
        assert_eq!(parsed["display"]["color"]["keys"], p.accent);
        assert_eq!(fastfetch(&updated, &p).unwrap(), updated);
        for bad in ["{/*", "[]", "{\"a\":1,\"a\":2}", "{\"a\": }"] {
            assert!(fastfetch(bad, &p).is_err());
        }
    }

    #[test]
    fn fastfetch_new_layout_and_logo_options() {
        let mut p = palette();
        for (option, kind) in [("system", "auto"), ("sorae", "data-raw"), ("none", "none")] {
            p.logo = option.into();
            let generated: Value = serde_json::from_str(&fastfetch("", &p).unwrap()).unwrap();
            assert_eq!(generated["logo"]["type"], kind);
            assert_eq!(generated["modules"][3]["key"], "OS");
            let disk = generated["modules"].as_array().unwrap().last().unwrap();
            assert!(disk.get("folders").is_none());
            assert_eq!(disk["key"], "{mountpoint}");
            assert_eq!(disk["showExternal"], true);
            assert_eq!(
                generated["logo"]["source"]
                    .as_str()
                    .unwrap()
                    .contains("H  O  S  H  I  R  A"),
                option == "sorae"
            );
        }
    }

    #[test]
    fn fox_has_fixed_fur_and_dynamic_wordmark() {
        let mut p = palette();
        p.logo = "sorae".into();
        let render =
            |p: &Palette| serde_json::from_str::<Value>(&fastfetch("", p).unwrap()).unwrap();
        let dark = render(&p);
        p.accent = "#395270".into();
        p.secondary = "#996644".into();
        p.foreground = "#121212".into();
        p.background = "#fefefe".into();
        let light = render(&p);
        let fox = |v: &Value| {
            v["logo"]["source"]
                .as_str()
                .unwrap()
                .split_once("\n\n")
                .unwrap()
                .0
                .to_owned()
        };
        assert_eq!(fox(&dark), fox(&light));
        assert!(fox(&light).contains("255;153;77"));
        assert_ne!(dark["logo"]["source"], light["logo"]["source"]);
        assert_eq!(light["display"]["bar"]["color"]["elapsed"], p.secondary);
        assert_eq!(light["display"]["color"]["output"], p.foreground);
        assert_ne!(
            dark["display"]["bar"]["color"]["total"],
            light["display"]["bar"]["color"]["total"]
        );
    }

    #[test]
    fn starship_prompt_and_kitty_symbols() {
        let p = palette();
        let prompt = starship("", &p).unwrap();
        let terminal = kitty(&p);
        assert!(prompt.contains("soft = \"#6d6e6f\""));
        assert!(prompt.contains("$time$line_break"));
        for icon in "".chars() {
            assert!(prompt.contains(icon));
            assert!(terminal.contains(&format!("U+{:X}", icon as u32)));
        }
        assert!(
            !starship("[time]\ndisabled = true", &p)
                .unwrap()
                .contains("$line_break")
        );
    }

    #[test]
    fn starship_root_selector_and_custom_styles() {
        let src = "format = \"\"\"\n[git]\npalette = 'inside'\n\"\"\"\npalette='old'\n[palettes.old]\ncyan='green'\n[directory]\nstyle='cyan'\n";
        let updated = starship(src, &palette()).unwrap();
        assert!(updated.contains("palette = 'inside'"));
        assert!(updated.contains("palette = \"sorae\"\n[palettes.old]"));
        assert!(updated.contains("style='cyan'"));
        assert!(starship("[palettes.sorae]\n", &palette()).is_err());
    }

    #[test]
    fn preserve_bindings_and_btop_settings() {
        let render = |name: &str, existing: &str| {
            plan(name, Path::new("/test"), &palette(), &|_| {
                Ok(Some(existing.into()))
            })
            .unwrap()
        };
        let old = "map ctrl+t new_tab\nwindow_padding_width 9";
        let out = render("kitty", old);
        assert!(out[1].1.starts_with(old));
        assert!(!out[1].1.contains("window_padding_width 14"));
        let defaults = render("kitty", "");
        let default = &defaults[1].1;
        assert!(default.contains("window_padding_width 14"));
        assert!(default.contains("tab_bar_min_tabs 2"));
        assert!(default.contains("tab.active_exe"));
        assert!(default.contains("--location=vsplit"));
        assert!(!out[1].1.contains("tab_title_template"));
        assert!(out[0].1.contains("background_opacity 0.80"));
        assert!(out[0].1.contains("font_family JetBrains Mono"));
        let out = render(
            "btop",
            "color_theme = \"Default\"\ntheme_background = false\n",
        );
        assert_eq!(
            out[1].1,
            "color_theme = \"Sorae\"\ntheme_background = false\n"
        );
        assert!(out[0].1.contains("theme[cpu_start]=\"#bbeeff\""));
    }
}
