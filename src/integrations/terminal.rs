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
            files.push((config.join("kitty/hoshira.conf"), kitty(p)));
            let base = if original.trim().is_empty() {
                include_str!("../../integrations/kitty.conf")
            } else {
                &original
            };
            format!("{base}\n# Hoshira\ninclude hoshira.conf\n")
        }
        "btop" => {
            files.push((config.join("btop/themes/Hoshira.theme"), btop(p)));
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
                    text.push_str("color_theme = \"Hoshira\"\n");
                    found = true;
                } else {
                    text.push_str(line);
                }
            }
            if !found {
                text.push_str("\ncolor_theme = \"Hoshira\"\n");
            }
            text
        }
        "starship" => starship(&original, p)?,
        _ => {
            let dir = config.join("fastfetch/hoshira");
            let updated = fastfetch(&original, p, &dir)?;
            if p.logo == "hoshira" {
                for (i, chart) in include_str!("constellations.txt")
                    .trim_end()
                    .split("\n\n")
                    .enumerate()
                {
                    files.push((dir.join(format!("{i}.txt")), constellation(chart)));
                }
            }
            updated
        }
    };
    files.push((target, updated));
    Ok(files)
}

fn invalid(message: &str) -> Error {
    Error::new("invalid_value", message)
}

fn kitty(p: &Palette) -> String {
    let mut text = format!(
        "# Hoshira\nfont_family {}\nfont_size {}\nbackground_opacity {:.2}\ndynamic_background_opacity yes\nforeground {}\nbackground {}\ncursor {}\ncursor_text_color {}\nselection_background {}\nselection_foreground {}\nactive_border_color {}\ninactive_border_color {}\nactive_tab_background {}\nactive_tab_foreground {}\ninactive_tab_background {}\ninactive_tab_foreground {}\n",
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
    let mut text = String::from("# Hoshira\n");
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
                    result.push_str("palette = \"hoshira\"\n");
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
                .starts_with("[palettes.hoshira]")
        })
    {
        return Err(invalid(
            "Проверьте конфигурацию Starship и освободите имя palettes.hoshira",
        ));
    }
    if !selected {
        result.insert_str(0, "palette = \"hoshira\"\n");
    }
    writeln!(result, "\n[palettes.hoshira]").unwrap();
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

// Fastfetch expands a shell word followed by a glob. Quote the literal
// directory for word expansion and escape glob metacharacters within it.
fn star_source(dir: &Path) -> Result<String> {
    let path = dir
        .to_str()
        .ok_or_else(|| invalid("Fastfetch нужен путь в UTF-8"))?;
    let quoted = path
        .replace('\\', "\\\\")
        .replace('\'', "'\\''")
        .replace('[', "\\[")
        .replace('?', "\\?")
        .replace('*', "\\*");
    Ok(format!("'{quoted}'/[0-9].txt"))
}

fn constellation(chart: &str) -> String {
    let (name, drawing) = chart.split_once('\n').unwrap();
    let width = drawing.lines().map(|s| s.chars().count()).max().unwrap();
    let mut logo = String::new();
    for line in drawing.lines() {
        write!(logo, "$3{:pad$}", "", pad = (23 - width) / 2).unwrap();
        for c in line.chars() {
            match c {
                '✦' | '●' => write!(logo, "$1{c}$3").unwrap(),
                '✧' => logo.push_str("$2✧$3"),
                _ => logo.push(c),
            }
        }
        logo.push('\n');
    }
    write!(logo, "\n$1{:^23}\n$2{name:^23}", "H O S H I R A").unwrap();
    logo
}

fn fastfetch(original: &str, p: &Palette, dir: &Path) -> Result<String> {
    let (kind, source) = match p.logo.as_str() {
        "hoshira" => ("file", star_source(dir)?),
        "none" => ("none", String::new()),
        _ => ("auto", String::new()),
    };
    let mut patch = json!({
        "logo":{"type":kind,"source":source,"color":{"1":p.accent,"2":p.secondary}},
        "display":{"color":{"keys":p.accent,"title":p.secondary,"output":p.foreground,"separator":p.muted}}
    });
    if kind == "file" {
        patch["logo"]["color"]["3"] = json!(p.muted);
    }
    if !original.trim().is_empty() {
        let clean = clean_jsonc(original)?;
        let previous: Value = serde_json::from_str(&clean).map_err(|_| bad_json())?;
        if kind == "file" && previous["logo"].get("position").is_none() {
            patch["logo"]["position"] = json!("auto");
        }
        return merge_object(original, &clean, &patch);
    }

    // Auto moves the chart above the modules if fewer than 32 columns remain.
    // The panel fits that minimum, including both borders. Each row has an
    // eight-column key, 22 columns of data and a two-column closing edge.
    let edge = |s: &str| json!({"type":"custom","format":s,"outputColor":p.accent});
    let row = |kind: &str, key: &str, value: &str| {
        json!({"type":kind, "key":format!("│ {key:<6}"),
               "format": format!("{value} {{#{}}}│", p.accent)})
    };
    let mut cpu = row("cpu", "CPU", "{name<-22}");
    // Only use Fastfetch's built-in formatter when this build has it. Keep
    // the model number visible after removing verbose CPU brand prefixes.
    if std::process::Command::new("/usr/bin/fastfetch")
        .args(["--config", "none", "--list-features"])
        .output()
        .is_ok_and(|out| {
            out.status.success()
                && String::from_utf8_lossy(&out.stdout)
                    .lines()
                    .any(|l| l.starts_with("Lua "))
        })
    {
        cpu["format"] = json!(concat!(
            "lua:local n = (...).name:gsub('^%d+%a+ Gen ', ''):gsub('%(R%)', ''):gsub('%(TM%)', '')",
            ":gsub(' %d+%-Core Processor$', ''):gsub('[^ -~]', '') ",
            "return string.format('%-22.22s │', n)"
        ));
        cpu["outputColor"] = json!(p.accent);
    }
    let mut ui = row("custom", "UI", &format!("{:<22}", "Hoshira Shell"));
    ui["condition"] = json!({"succeeded":false});
    let mut disk = row(
        "disk",
        "{mountpoint<-5} ",
        "{size-used>7} / {size-total<7} {size-percentage>4}",
    );
    disk["showExternal"] = json!(true);
    disk["showSubvolumes"] = json!(false);
    let track = tint(&p.background, &p.muted);
    patch["display"]["separator"] = json!("");
    patch["display"]["size"] = json!({"ndigits":0});
    patch["display"]["percent"] = json!({"type":3});
    patch["display"]["bar"] = json!({"width":17,"char":{"elapsed":"━","total":"━"},"color":{"elapsed":p.secondary,"total":track},"border":{"left":"","right":""}});
    patch["logo"]["padding"] = json!({"top":if kind == "file" {3} else {0},"right":3});
    patch["logo"]["position"] = json!("auto");
    patch["modules"] = json!([
        {"type":"title","format":" {user-name-colored>-13}  /  {host-name-colored<-13}"},
        edge("╭──────────────────────────────╮"),
        row("os", "OS", "{name<-13} {arch>-8}"),
        row("kernel", "Kern", "{release<-22}"),
        row("packages", "Pkgs", "{all<22}"),
        row("uptime", "Up", "{formatted<-22}"),
        edge("├──────────────────────────────┤"),
        row("wm", "WM", "{pretty-name<-11} {protocol-name>10}"),
        row("de", "DE", "{pretty-name<-22}"),
        ui,
        row("shell", "Shell", "{pretty-name<-10} {version>-11}"),
        row("terminal", "Term", "{pretty-name<-11} {version>-10}"),
        row("display", "Panel", "{width<5}× {height<5} {?refresh-rate}{refresh-rate>6} Hz{?}{/refresh-rate}         {/}"),
        edge("├──────────────────────────────┤"),
        cpu,
        row("cpu", "Cores", "{cores-physical<3} / {cores-logical<3} threads     "),
        row("gpu", "GPU", "{name<-22}"),
        row("cpuusage", "Load", "{avg-bar} {avg>4}"),
        row("memory", "RAM", "{used>7} / {total<7} {percentage>4}"),
        row("swap", "Swap", "{used>7} / {total<7} {percentage>4}"),
        disk,
        edge("╰──────────────────────────────╯"),
        {"type":"colors","symbol":"circle","paddingLeft":8}
    ]);
    Ok(format!("{patch:#}\n"))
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
            logo: "hoshira".into(),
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
        let dir = Path::new("/config/fastfetch/hoshira");
        let updated = fastfetch(src, &p, dir).unwrap();
        assert!(updated.contains("// Группа") && updated.contains("/* примечание */"));
        let parsed: Value = serde_json::from_str(&clean_jsonc(&updated).unwrap()).unwrap();
        assert_eq!(parsed["modules"][0]["format"], "https://site/* */\"name");
        assert_eq!(parsed["logo"]["padding"]["left"], 4);
        assert_eq!(parsed["logo"]["color"]["4"], "green");
        assert_eq!(parsed["display"]["separator"], " = ");
        assert_eq!(parsed["display"]["color"]["keys"], p.accent);
        assert_eq!(fastfetch(&updated, &p, dir).unwrap(), updated);
        for bad in ["{/*", "[]", "{\"a\":1,\"a\":2}", "{\"a\": }"] {
            assert!(fastfetch(bad, &p, dir).is_err());
        }
    }

    #[test]
    fn fastfetch_layout_and_logo_options() {
        let mut p = palette();
        let root = Path::new("/test dir");
        for (option, kind) in [("system", "auto"), ("hoshira", "file"), ("none", "none")] {
            p.logo = option.into();
            let mut files = plan("fastfetch", root, &p, &|_| Ok(None)).unwrap();
            let (path, config) = files.pop().unwrap();
            assert_eq!(path, root.join("fastfetch/config.jsonc"));
            let generated: Value = serde_json::from_str(&config).unwrap();
            assert_eq!(generated["logo"]["type"], kind);
            assert_eq!(generated["logo"]["position"], "auto");
            let modules = generated["modules"].as_array().unwrap();
            for name in [
                "title", "os", "wm", "de", "display", "cpu", "gpu", "memory", "swap", "disk",
            ] {
                assert!(modules.iter().any(|m| m["type"] == name), "{name}");
            }
            let disk = modules.iter().find(|m| m["type"] == "disk").unwrap();
            assert!(disk.get("folders").is_none());
            assert!(disk["key"].as_str().unwrap().contains("mountpoint"));
            assert_eq!(disk["showExternal"], true);
            assert_eq!(disk["showSubvolumes"], false);
            if option != "hoshira" {
                assert!(files.is_empty());
                assert_eq!(generated["logo"]["source"], "");
                continue;
            }
            assert_eq!(
                generated["logo"]["source"],
                "'/test dir/fastfetch/hoshira'/[0-9].txt"
            );
            assert_eq!(files.len(), 10);
            let mut drawings = std::collections::HashSet::new();
            let mut names = std::collections::HashSet::new();
            for (i, (path, logo)) in files.iter().enumerate() {
                assert_eq!(*path, root.join(format!("fastfetch/hoshira/{i}.txt")));
                let (drawing, caption) = logo.split_once("\n\n").unwrap();
                assert!(drawing.matches(['✦', '✧', '●']).count() >= 4);
                assert!(drawings.insert(drawing));
                assert!(caption.contains("H O S H I R A"));
                assert!(names.insert(caption.lines().last().unwrap()));
                for line in logo.lines() {
                    let text = line.replace("$1", "").replace("$2", "").replace("$3", "");
                    assert!(text.chars().count() <= 23);
                }
            }
        }
    }

    #[test]
    fn fastfetch_palette_and_explicit_position() {
        let mut p = palette();
        let dir = Path::new("/test [*]? 'dir'");
        let render =
            |p: &Palette| serde_json::from_str::<Value>(&fastfetch("", p, dir).unwrap()).unwrap();
        let dark = render(&p);
        p.accent = "#395270".into();
        p.secondary = "#996644".into();
        p.foreground = "#121212".into();
        p.background = "#fefefe".into();
        let light = render(&p);
        assert_eq!(
            light["logo"]["source"],
            r#"'/test \[\*]\? '\''dir'\'''/[0-9].txt"#
        );
        assert_eq!(dark["logo"]["source"], light["logo"]["source"]);
        assert_eq!(light["logo"]["color"]["1"], p.accent);
        assert_eq!(light["logo"]["color"]["2"], p.secondary);
        assert_eq!(light["logo"]["color"]["3"], p.muted);
        assert_eq!(light["display"]["bar"]["color"]["elapsed"], p.secondary);
        assert_eq!(light["display"]["color"]["output"], p.foreground);
        assert_ne!(
            dark["display"]["bar"]["color"]["total"],
            light["display"]["bar"]["color"]["total"]
        );
        let custom = fastfetch(r#"{"logo":{"position":"right"}}"#, &p, dir).unwrap();
        assert_eq!(
            serde_json::from_str::<Value>(&custom).unwrap()["logo"]["position"],
            "right"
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
        assert!(updated.contains("palette = \"hoshira\"\n[palettes.old]"));
        assert!(updated.contains("style='cyan'"));
        assert!(starship("[palettes.hoshira]\n", &palette()).is_err());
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
            "color_theme = \"Hoshira\"\ntheme_background = false\n"
        );
        assert!(out[0].1.contains("theme[cpu_start]=\"#bbeeff\""));
    }
}
