//! Strata 1.5 native theme. The application also writes settings.toml itself.
use super::Palette;
use crate::config::{Error, Result};
use std::{
    fmt::Write,
    path::{Path, PathBuf},
};

const KEYS: [&str; 2] = ["mode", "theme"];
const ACTIVE: [Option<&str>; 2] = [Some("\"theme\""), Some("\"hoshira\"")];

fn theme(p: &Palette) -> String {
    let blend = |color: &str, percent: u16| {
        let mut value = String::from("#");
        for i in [1, 3, 5] {
            let channel = |s: &str| u16::from_str_radix(&s[i..i + 2], 16).unwrap();
            let mixed = channel(&p.background) * (100 - percent) + channel(color) * percent;
            write!(value, "{:02x}", mixed / 100).unwrap();
        }
        value
    };
    format!(
        "name = \"Hoshira\"\nbackground = \"{}\"\nsurface = \"{}\"\ntext = \"{}\"\naccent = \"{}\"\ndanger = \"{}\"\nmuted = \"{}\"\nhighlight = \"{}\"\nborder = \"{}\"\ndim_text = \"{}\"\n",
        p.background,
        blend(&p.foreground, 6),
        p.foreground,
        p.accent,
        p.warning,
        blend(&p.foreground, 12),
        blend(&p.accent, 24),
        blend(&p.muted, 32),
        p.muted
    )
}

// Strata serializes root-level mode and theme as simple strings. Leave arrays,
// comments and tables alone. Decline ambiguous input instead of guessing.
fn edit<'a>(input: &'a str, values: [Option<&str>; 2]) -> Option<(String, [Option<&'a str>; 2])> {
    let mut previous = [None; 2];
    let mut output = String::new();
    let mut lines = input.split_inclusive('\n');
    while let Some(line) = lines.next() {
        let trimmed = line.trim_start();
        if trimmed.starts_with('[') {
            output.push_str(line);
            output.extend(lines);
            break;
        }
        if trimmed.starts_with('#') {
            output.push_str(line);
            continue;
        }
        if line.contains("\"\"\"") || line.contains("'''") {
            return None;
        }
        let Some((key, rhs)) = line.split_once('=') else {
            output.push_str(line);
            continue;
        };
        let key = key.trim().trim_matches(['\'', '"']);
        let Some(idx) = KEYS.iter().position(|k| *k == key) else {
            output.push_str(line);
            continue;
        };
        let value = rhs.trim_start();
        let quote = value.chars().next()?;
        if !matches!(quote, '\'' | '"') || previous[idx].is_some() {
            return None;
        }
        let end = value[1..].find(quote)? + 2;
        let suffix = value[end..].trim_start();
        if !suffix.is_empty() && !suffix.starts_with('#') {
            return None;
        }
        previous[idx] = Some(&value[..end]);
        if let Some(new_value) = values[idx] {
            output.push_str(&line[..line.len() - value.len()]);
            output.push_str(new_value);
            output.push_str(&value[end..]);
        }
    }
    let mut prefix = String::new();
    for (i, key) in KEYS.iter().enumerate() {
        if previous[i].is_none()
            && let Some(value) = values[i]
        {
            writeln!(prefix, "{key} = {value}").unwrap();
        }
    }
    prefix.push_str(&output);
    Some((prefix, previous))
}

pub fn rebase(original: &str, applied: &str, current: &str) -> Option<String> {
    let (expected, old) = edit(original, ACTIVE)?;
    let (rebased, selected) = edit(current, old)?;
    (expected == applied && selected == ACTIVE).then_some(rebased)
}

pub fn plan(
    config: &Path,
    p: &Palette,
    read: &dyn Fn(&Path) -> Result<Option<String>>,
) -> Result<Vec<(PathBuf, String)>> {
    let path = config.join("strata/settings.toml");
    let colors = config.join("strata/themes/hoshira.toml");
    if read(&colors)?.is_some() {
        return Err(Error::new(
            "conflict",
            "В Strata уже есть пользовательская тема hoshira.toml",
        ));
    }
    let original = read(&path)?.unwrap_or_default();
    let (updated, _) = edit(&original, ACTIVE).ok_or_else(|| {
        Error::new(
            "invalid_value",
            "Проверьте параметры mode и theme в strata/settings.toml",
        )
    })?;
    Ok(vec![(colors, theme(p)), (path, updated)])
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn native_tokens_and_no_overwrite() {
        let p = super::super::palette(&crate::config::Config::default(), None).unwrap();
        let config = Path::new("/test");
        let files = plan(config, &p, &|_| Ok(None)).unwrap();
        assert_eq!(files[0].0, config.join("strata/themes/hoshira.toml"));
        assert_eq!(files[0].1.lines().count(), 10);
        assert!(files[0].1.contains(&format!("accent = \"{}\"", p.accent)));
        assert!(plan(config, &p, &|_| Ok(Some(String::new()))).is_err());
    }

    #[test]
    fn preserve_settings_across_strata_changes() {
        let base = "browser_mode = \"list\"\nmode = \"system\"\nsidebar_order = [\n \"home\",\n]\ntheme='nord' # saved\n[extra]\ntheme = \"x\"\n";
        let applied = edit(base, ACTIVE).unwrap().0;
        assert!(applied.contains("theme=\"hoshira\" # saved"));
        assert!(applied.ends_with("[extra]\ntheme = \"x\"\n"));
        let changed = applied.replace("list", "grid");
        assert_eq!(
            rebase(base, &applied, &changed),
            Some(base.replace("list", "grid"))
        );
        assert!(rebase(base, &applied, &applied.replace("hoshira", "other")).is_none());
        assert!(edit("theme = 'one'\ntheme = 'two'", ACTIVE).is_none());
        let initial = edit("", ACTIVE).unwrap().0;
        assert_eq!(
            rebase("", &initial, &format!("{initial}show_hidden = true\n")),
            Some("show_hidden = true\n".into())
        );
    }
}
