//! Only opt-in surfaces use this namespace. Switching away does not edit TOML.
use super::{Snapshot, check_candidate, conflict, invalid, validate, write_atomic};
use crate::{config::Result, i18n as tr, umbriel};
use serde_json::{Value, json};
use std::{
    fs::{self, File},
    path::Path,
    time::Duration,
};
use toml_edit::{Array, DocumentMut, value};

const PRESET: &str = "/usr/share/umbriel/effects/backdrop/liquid-glass/effect.toml";
const MATCH: &str = "^hoshira-liquid-(panel|notifications)$";

fn check_support() -> Result<()> {
    if !Path::new(PRESET).is_file() || !Path::new(PRESET).with_file_name("shader.glsl").is_file() {
        return Err(invalid(tr::UMBRIEL_GLASS_MISSING));
    }
    for key in ["appearance.blur.enabled", "appearance.blur.client_requests"] {
        if umbriel::request(json!({"cmd":"config-get","args":[key]}))?["value"] != true {
            return Err(invalid(tr::UMBRIEL_GLASS_MISSING));
        }
    }
    Ok(())
}

fn loaded() -> bool {
    umbriel::query("effects").is_ok_and(|v| {
        v["presets"].as_array().is_some_and(|items| {
            items.iter().any(|p| {
                p["name"] == "liquid-glass" && p["kind"] == "backdrop" && p["state"] == "compiled"
            })
        })
    }) && umbriel::query("config-dump").is_ok_and(|dump| {
        dump["effective"]["layer_rule"]
            .as_array()
            .is_some_and(|rules| {
                rules.iter().any(|r| {
                    r["match"]["namespace"] == MATCH && r["backdrop_effect"] == "liquid-glass"
                })
            })
    })
}

fn edit(snapshot: &Snapshot) -> Result<String> {
    let report = snapshot.reply(false, false);
    let sources = [&report["local"], &report["inherited"]];
    let mut doc = snapshot
        .text
        .parse::<DocumentMut>()
        .map_err(|_| invalid(tr::UMBRIEL_INVALID_TOML))?;
    let included = sources
        .iter()
        .any(|s| s["effects"]["preset"]["liquid-glass"]["kind"] == "backdrop");
    if !included {
        let files = &mut doc["include"]["files"];
        if files.is_none() {
            *files = value(Array::new());
        }
        files
            .as_array_mut()
            .ok_or_else(|| invalid(tr::UMBRIEL_GLASS_RULE))?
            .push(PRESET);
    }
    let mut next = if included {
        snapshot.text.clone()
    } else {
        doc.to_string()
    };
    for rule in sources
        .iter()
        .flat_map(|s| s["layer_rule"].as_array().into_iter().flatten())
    {
        if rule["match"]["namespace"] == MATCH {
            return if rule["backdrop_effect"] == "liquid-glass" {
                Ok(next)
            } else {
                Err(invalid(tr::UMBRIEL_GLASS_RULE))
            };
        }
    }
    next.push_str(&format!("\n# Hoshira Liquid Glass\n[[layer_rule]]\nmatch.namespace = \"{MATCH}\"\nbackdrop_effect = \"liquid-glass\"\nblur_ignore_alpha = 0.0\n"));
    Ok(next)
}

pub(super) fn status() -> Result<Value> {
    check_support()?;
    if !loaded() {
        return Err(invalid(tr::UMBRIEL_GLASS_RULE));
    }
    Ok(json!({"v":1,"ok":true,"changed":false}))
}

pub(super) fn setup(root: &Path) -> Result<Value> {
    check_support()?;
    if loaded() {
        return Ok(json!({"v":1,"ok":true,"changed":false}));
    }
    let lock = File::open(root)?;
    lock.try_lock().map_err(|_| invalid(tr::UMBRIEL_BUSY))?;
    let path = root.join("config.toml");
    if path.is_symlink() || validate(None)? != path {
        return Err(invalid(tr::UMBRIEL_GLASS_RULE));
    }
    let snapshot = Snapshot::read(&path)?;
    let next = edit(&snapshot)?;
    if next == snapshot.text {
        return status();
    }
    check_candidate(root, &next)?;
    if Snapshot::read(&path)?.revision != snapshot.revision {
        return Err(conflict());
    }
    write_atomic(&root.join("config.toml.hoshira-backup"), &snapshot.text)?;
    write_atomic(&path, &next)?;
    // Wait only for the compositor's file watcher, never poll in the background.
    for _ in 0..30 {
        std::thread::sleep(Duration::from_millis(65));
        if loaded() && check_support().is_ok() {
            return Ok(json!({"v":1,"ok":true,"changed":true}));
        }
    }
    if fs::read_to_string(&path)? != next {
        return Err(conflict());
    }
    write_atomic(&path, &snapshot.text)?;
    Err(invalid(tr::UMBRIEL_GLASS_RULE))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn preserves_rules_and_comments() {
        let text = "# user\n[[layer_rule]]\nmatch.namespace = 'other'\nblur = true\n";
        let s = Snapshot::parse(Path::new("/tmp/test.toml"), text, true).unwrap();
        let out = edit(&s).unwrap();
        assert!(out.contains(text));
        assert!(out.contains(PRESET));
        assert!(out.contains(MATCH));
    }
}
