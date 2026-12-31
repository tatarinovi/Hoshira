//! Fish reads its fragment on startup. bat delegates colors to the terminal.
use super::Palette;
use crate::config::{Error, Result};
use crate::i18n as tr;
use std::path::{Path, PathBuf};

pub fn plan(
    app: &str,
    config: &Path,
    p: &Palette,
    read: &dyn Fn(&Path) -> Result<Option<String>>,
) -> Result<Vec<(PathBuf, String)>> {
    let (name, settings) = match app {
        "fish" => ("fish/conf.d/hoshira-colors.fish", fish(p)),
        // bat gives the last --theme precedence, even over quoted options.
        // No need to parse its shell-like config or rebuild the theme cache.
        "bat" => ("bat/config", "--theme=ansi\n".to_owned()),
        _ => {
            return Err(Error::new(
                "invalid_value",
                tr::INTEGRATION_UNKNOWN_TERMINAL,
            ));
        }
    };
    let target = config.join(name);
    let mut body = read(&target)?.unwrap_or_default();
    if !body.is_empty() && !body.ends_with('\n') {
        body.push('\n');
    }
    body.push_str("# Hoshira\n");
    body.push_str(&settings);
    Ok(vec![(target, body)])
}

fn fish(p: &Palette) -> String {
    // Only validated RGB values from integrations::palette enter this script.
    format!(
        "if status is-interactive
    set -g fish_color_normal {text}
    set -g fish_color_command {accent} --bold
    set -g fish_color_builtin {accent} --bold
    set -g fish_color_function {accent} --bold
    set -g fish_color_keyword {accent} --bold
    set -g fish_color_param {text}
    set -g fish_color_option {secondary}
    set -g fish_color_quote {secondary}
    set -g fish_color_operator {accent}
    set -g fish_color_escape {secondary} --bold
    set -g fish_color_redirection {secondary}
    set -g fish_color_end {accent}
    set -g fish_color_error {warning} --bold
    set -g fish_color_comment {muted}
    set -g fish_color_autosuggestion {muted}
    set -g fish_color_selection {bg} --background={accent}
    set -g fish_color_search_match {bg} --background={secondary}
    set -g fish_pager_color_progress {accent}
    set -g fish_pager_color_prefix {accent} --bold
    set -g fish_pager_color_completion {text}
    set -g fish_pager_color_description {muted}
    set -g fish_pager_color_selected_background --background={accent}
    set -g fish_pager_color_selected_prefix {bg} --bold
    set -g fish_pager_color_selected_completion {bg}
    set -g fish_pager_color_selected_description {bg}
end\n{finish}",
        finish = include_str!("../../integrations/fish/kitty-finish.fish"),
        text = &p.foreground[1..],
        bg = &p.background[1..],
        accent = &p.accent[1..],
        secondary = &p.secondary[1..],
        warning = &p.warning[1..],
        muted = &p.muted[1..],
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::config::Config;

    #[test]
    fn fish_uses_only_interactive_process_colors() {
        let mut p = super::super::palette(&Config::default(), None).unwrap();
        p.accent = "#12abcd".into();
        let config = Path::new("/test");
        let files = plan("fish", config, &p, &|_| Ok(None)).unwrap();
        assert_eq!(files.len(), 1);
        let (path, script) = &files[0];
        assert_eq!(path, &config.join("fish/conf.d/hoshira-colors.fish"));
        assert!(script.starts_with("# Hoshira\nif status is-interactive\n"));
        assert!(script.contains("set -g fish_color_command 12abcd --bold"));
        assert!(script.contains("--background=12abcd"));
        assert!(!script.contains("set -U"));
        assert!(script.contains("--on-event fish_postexec"));
    }

    #[test]
    fn bat_preserves_custom_flags_and_uses_terminal_colors() {
        let p = super::super::palette(&Config::default(), None).unwrap();
        let original = "# custom\n--theme=\"OneHalfDark\"\n--style=plain";
        let files = plan("bat", Path::new("/test"), &p, &|_| {
            Ok(Some(original.into()))
        })
        .unwrap();
        assert_eq!(
            files,
            vec![(
                PathBuf::from("/test/bat/config"),
                format!("{original}\n# Hoshira\n--theme=ansi\n")
            )]
        );
    }
}
