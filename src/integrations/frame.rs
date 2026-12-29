//! The first rule supplies defaults, so later application-specific rules win.
use super::{Error, Palette, Result};
use crate::preset::{self, nodes::parse};
use std::path::Path;

pub const FILE: &str = "cfg/layout.kdl";
const BEGIN: &str = "// Hoshira window frame\n";
const END: &str = "// End Hoshira window frame\n";

pub fn render(base: &str, p: &Palette, animate: bool) -> Result<String> {
    if base.contains(BEGIN) || base.contains(END) {
        return Err(Error::new(
            "conflict",
            "В layout.kdl уже есть правило рамки Hoshira",
        ));
    }
    let colors = format!(
        "        active-gradient from=\"{}\" to=\"{}\" angle=125\n        inactive-color \"{}66\"\n        urgent-color \"{}\"",
        p.accent, p.secondary, p.muted, p.warning
    );
    let fade = if animate {
        "animations { focus-ring { duration-ms 170; curve \"ease-out-quad\"; }; }\n"
    } else {
        ""
    };
    Ok(format!(
        "{BEGIN}window-rule {{\n    focus-ring {{\n{colors}\n    }}\n    border {{\n{colors}\n    }}\n}}\n{fade}{END}{base}"
    ))
}

pub fn rebase(original: &str, applied: &str, current: &str) -> Option<String> {
    let prefix = applied.strip_suffix(original)?;
    if !prefix.starts_with(BEGIN) || !prefix.ends_with(END) {
        return None;
    }
    current.strip_prefix(prefix).map(str::to_owned)
}

pub fn plan(root: &Path, base: &str, p: &Palette) -> Result<String> {
    let mut fade = preset::effects::biri();
    if fade {
        // Do not replace a custom transition or the user's explicit "off".
        for (file, data) in preset::snapshot(root, FILE)? {
            let tree = parse(if file == FILE { base } else { &data })?;
            if let Some(group) = tree.single("animations")?
                && (file == FILE
                    || group.single("focus-ring")?.is_some()
                    || group.single("off")?.is_some())
            {
                fade = false;
                break;
            }
        }
    }
    render(base, p, fade)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::config::Config;

    #[test]
    fn frame_keeps_layout_window_exceptions_and_other_edits() {
        let base = "layout { focus-ring { width 2; }; }\nwindow-rule { focus-ring { off; }; }\n";
        let p = super::super::palette(&Config::default(), None).unwrap();
        let applied = render(base, &p, true).unwrap();
        assert!(applied.ends_with(base));
        assert!(applied.contains(&p.accent) && applied.contains(&p.secondary));
        assert_eq!(applied.matches("active-gradient").count(), 2);
        assert!(applied.contains("duration-ms 170"));
        assert!(!render(base, &p, false).unwrap().contains("animations"));
        assert!(render(&applied, &p, true).is_err());
        let edited = applied.replace("width 2", "width 4");
        assert_eq!(
            rebase(base, &applied, &edited),
            Some(base.replace("width 2", "width 4"))
        );
        assert!(rebase(base, &applied, &applied.replace("125", "80")).is_none());
        assert!(parse(&applied).is_ok());
    }
}
