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

const CUSTOM: &str = "hoshira-liquid-glass";
const SHADER: &str = "/usr/share/umbriel/effects/backdrop/liquid-glass/shader.glsl";

#[derive(Clone, Debug, PartialEq, serde::Serialize, serde::Deserialize)]
#[serde(deny_unknown_fields)]
struct Controls {
    blur_radius: i64,
    blur_passes: i64,
    refraction: i64,
    bezel: i64,
    dispersion: i64,
    highlight: i64,
    outline: i64,
    tint: String,
}

impl Controls {
    fn valid(&self) -> bool {
        (0..=16).contains(&self.blur_radius)
            && (1..=5).contains(&self.blur_passes)
            && (-128..=128).contains(&self.refraction)
            && (1..=256).contains(&self.bezel)
            && [self.dispersion, self.highlight, self.outline]
                .iter()
                .all(|v| (0..=100).contains(v))
            && self.tint.len() == 9
            && self.tint.starts_with('#')
            && self.tint[1..].bytes().all(|b| b.is_ascii_hexdigit())
    }

    fn read(preset: &Value) -> Option<Self> {
        let input = &preset["backdrop_input"];
        let glass = &preset["glass"];
        let percent = |key: &str| glass[key].as_f64().map(|v| (v * 100.).round() as i64);
        let controls = Self {
            blur_radius: input["blur_radius"].as_i64()?,
            blur_passes: input["blur_passes"].as_i64()?,
            refraction: glass["refraction"].as_f64()?.round() as i64,
            bezel: glass["bezel"].as_f64()?.round() as i64,
            dispersion: percent("dispersion")?,
            highlight: percent("highlight")?,
            outline: percent("outline")?,
            tint: glass["tint"].as_str()?.to_ascii_lowercase(),
        };
        controls.valid().then_some(controls)
    }
}

fn active() -> Option<Controls> {
    let dump = umbriel::query("config-dump").ok()?;
    let config = &dump["effective"];
    let rule = config["layer_rule"]
        .as_array()?
        .iter()
        .rev()
        .find(|r| r["match"]["namespace"] == MATCH)?;
    let name = rule["backdrop_effect"].as_str()?;
    if !matches!(name, "liquid-glass" | CUSTOM) {
        return None;
    }
    let effects = umbriel::query("effects").ok()?;
    if !effects["presets"]
        .as_array()?
        .iter()
        .any(|p| p["name"] == name && p["kind"] == "backdrop" && p["state"] == "compiled")
    {
        return None;
    }
    Controls::read(&config["effects"]["preset"][name])
}

fn reply(controls: Controls, changed: bool) -> Value {
    json!({"ok":true,"v":1,"changed":changed,"controls":controls})
}

// The system preset can also be used by applications. Retarget only the rule
// owned by Hoshira and reference the packaged shader by absolute path.
fn customize(snapshot: &Snapshot, c: &Controls) -> Result<String> {
    let fail = || invalid(tr::UMBRIEL_GLASS_RULE);
    let mut doc = snapshot.text.parse::<DocumentMut>().map_err(|_| fail())?;
    let existing = {
        let rules = doc
            .get_mut("layer_rule")
            .and_then(|i| i.as_array_of_tables_mut())
            .ok_or_else(fail)?;
        let mut matching = rules.iter_mut().filter(|r| {
            r.get("match")
                .and_then(|m| m.get("namespace"))
                .and_then(|v| v.as_str())
                == Some(MATCH)
        });
        let rule = matching.next().ok_or_else(fail)?;
        let name = rule
            .get("backdrop_effect")
            .and_then(|v| v.as_str())
            .ok_or_else(fail)?;
        if matching.next().is_some() || !matches!(name, "liquid-glass" | CUSTOM) {
            return Err(fail());
        }
        let existing = name == CUSTOM;
        rule["backdrop_effect"] = value(CUSTOM);
        existing
    };
    let preset = &mut doc["effects"]["preset"][CUSTOM];
    if !preset.is_none()
        && (!existing || preset.get("shader").and_then(|s| s.as_str()) != Some(SHADER))
    {
        return Err(fail());
    }
    if !preset.is_none() && !preset.is_table_like() {
        return Err(fail());
    }
    preset["kind"] = value("backdrop");
    preset["shader"] = value(SHADER);
    let input = &mut preset["backdrop_input"];
    input["blur_radius"] = value(c.blur_radius);
    input["blur_passes"] = value(c.blur_passes);
    input["include_title_bar"] = value(true);
    let glass = &mut preset["glass"];
    glass["refraction"] = value(c.refraction);
    glass["bezel"] = value(c.bezel);
    glass["highlight"] = value(c.highlight as f64 / 100.);
    glass["dispersion"] = value(c.dispersion as f64 / 100.);
    glass["outline"] = value(c.outline as f64 / 100.);
    glass["tint"] = value(c.tint.as_str());
    Ok(doc.to_string())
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
    active()
        .map(|c| reply(c, false))
        .ok_or_else(|| invalid(tr::UMBRIEL_GLASS_RULE))
}

pub(super) fn setup(root: &Path, raw: Option<&str>) -> Result<Value> {
    check_support()?;
    let requested = raw
        .map(|text| {
            let mut controls: Controls =
                serde_json::from_str(text).map_err(|_| invalid(tr::UMBRIEL_CHECK_VALUES))?;
            if !controls.valid() {
                return Err(invalid(tr::UMBRIEL_CHECK_VALUES));
            }
            controls.tint.make_ascii_lowercase();
            Ok(controls)
        })
        .transpose()?;
    if let Some(current) = active() {
        if requested.as_ref().is_none_or(|c| *c == current) {
            return Ok(reply(current, false));
        }
    } else if requested.is_some() {
        return Err(invalid(tr::UMBRIEL_GLASS_RULE));
    }
    let lock = File::open(root)?;
    lock.try_lock().map_err(|_| invalid(tr::UMBRIEL_BUSY))?;
    let path = root.join("config.toml");
    if path.is_symlink() || validate(None)? != path {
        return Err(invalid(tr::UMBRIEL_GLASS_RULE));
    }
    let snapshot = Snapshot::read(&path)?;
    let next = match &requested {
        Some(c) => customize(&snapshot, c)?,
        None => edit(&snapshot)?,
    };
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
        if let Some(current) = active()
            && requested.as_ref().is_none_or(|c| *c == current)
            && check_support().is_ok()
        {
            return Ok(reply(current, true));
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
