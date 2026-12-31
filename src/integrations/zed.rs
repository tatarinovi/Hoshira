//! Only the theme selector and typefaces belong to Hoshira. Keep editor zoom,
//! terminal shell, comments and other settings from the journal's original.
use super::{
    Palette,
    terminal::{clean_jsonc, merge_object},
};
use crate::config::{Error, Result};
use crate::i18n as tr;
use serde_json::{Value, json};
use std::path::{Path, PathBuf};

fn appearance(p: &Palette) -> &'static str {
    if p.light { "light" } else { "dark" }
}

fn settings(original: &str, p: &Palette) -> Result<String> {
    let invalid = || Error::new("invalid_value", tr::INTEGRATION_INVALID_ZED_JSONC);
    let original = if original.trim().is_empty() {
        "{}"
    } else {
        original
    };
    let clean = clean_jsonc(original).map_err(|_| invalid())?;
    let current: Value = serde_json::from_str(&clean).map_err(|_| invalid())?;
    if !current["terminal"].is_null() && !current["terminal"].is_object() {
        return Err(invalid());
    }
    let theme = if current["theme"].is_object() {
        json!({"mode":appearance(p), "light":"Hoshira","dark":"Hoshira"})
    } else {
        json!("Hoshira")
    };
    let patch = json!({"theme":theme, "ui_font_family":p.ui, "buffer_font_family":p.mono,
        "terminal":{"font_family":p.mono}});
    merge_object(original, &clean, &patch).map_err(|_| invalid())
}

fn theme(p: &Palette) -> String {
    let mut style = json!({
        "accents":[p.accent,p.secondary],
        "players":[{"cursor":p.accent, "background":p.accent, "selection":format!("{}42",p.accent)}],
        "syntax":{
            "comment":{"color":p.muted, "font_style":"italic"},
            "keyword":{"color":p.accent},
            "function":{"color":p.secondary},
            "type":{"color":p.secondary},
            "string":{"color":p.accent},
            "number":{"color":p.warning},
            "variable":{"color":p.foreground}
        }
    });
    for (color, keys) in [
        (
            &p.background,
            "background editor.background editor.gutter.background terminal.background panel.background toolbar.background title_bar.background status_bar.background tab_bar.background tab.inactive_background",
        ),
        (
            &p.foreground,
            "text icon editor.foreground terminal.foreground",
        ),
        (
            &p.muted,
            "text.muted icon.muted editor.line_number terminal.dim_foreground",
        ),
        (
            &p.accent,
            "text.accent icon.accent border.focused editor.active_line_number link_text.hover",
        ),
        (&p.secondary, "border.selected modified"),
        (&p.warning, "warning"),
        (
            &format!("{}33", p.muted),
            "border border.variant pane_group.border editor.indent_guide",
        ),
        (
            &format!("{}18", p.accent),
            "editor.active_line.background ghost_element.hover element.hover tab.active_background",
        ),
        (
            &format!("{}38", p.accent),
            "element.selected ghost_element.selected search.match_background",
        ),
    ] {
        for key in keys.split_ascii_whitespace() {
            style[key] = json!(color);
        }
    }
    let family = json!({"$schema":"https://zed.dev/schema/themes/v0.2.0.json",
        "name":"Hoshira", "author":"Hoshira", "themes":[{"name":"Hoshira","appearance":appearance(p),"style":style}]});
    format!("{family:#}\n")
}

pub fn plan(
    config: &Path,
    p: &Palette,
    read: &dyn Fn(&Path) -> Result<Option<String>>,
) -> Result<Vec<(PathBuf, String)>> {
    let path = config.join("zed/settings.json");
    let original = read(&path)?.unwrap_or_default();
    Ok(vec![
        (config.join("zed/themes/hoshira.json"), theme(p)),
        (path, settings(&original, p)?),
    ])
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::config::Config;

    #[test]
    fn zed_preserves_jsonc_and_terminal_options() {
        let p = super::super::palette(&Config::default(), None).unwrap();
        let raw = r#"{
            // Keep my editor
            "theme":{"mode":"system", /* light */ "light":"Old", "dark":"Old",},
            "terminal":{"shell":"system", "font_size":16,},
            "buffer_font_size":15,
        }"#;
        let updated = settings(raw, &p).unwrap();
        assert!(updated.contains("// Keep my editor") && updated.contains("/* light */"));
        let v: Value = serde_json::from_str(&clean_jsonc(&updated).unwrap()).unwrap();
        assert_eq!(v["terminal"]["shell"], "system");
        assert_eq!(v["terminal"]["font_size"], 16);
        assert_eq!(v["terminal"]["font_family"], p.mono);
        assert_eq!(v["buffer_font_size"], 15);
        assert_eq!(v["theme"]["dark"], "Hoshira");
        assert_eq!(settings(&updated, &p).unwrap(), updated);
        assert!(settings("{broken", &p).is_err());
    }

    #[test]
    fn zed_theme_tracks_mode_and_accent() {
        let mut p = super::super::palette(&Config::default(), None).unwrap();
        for (light, mode) in [(false, "dark"), (true, "light")] {
            p.light = light;
            let files = plan(Path::new("/test"), &p, &|_| Ok(None)).unwrap();
            let family: Value = serde_json::from_str(&files[0].1).unwrap();
            let settings: Value = serde_json::from_str(&files[1].1).unwrap();
            assert_eq!(family["themes"][0]["name"], settings["theme"]);
            assert_eq!(family["themes"][0]["appearance"], mode);
            assert_eq!(family["themes"][0]["style"]["text.accent"], p.accent);
        }
    }
}
