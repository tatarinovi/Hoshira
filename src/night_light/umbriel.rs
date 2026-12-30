//! Серый и резервная коррекция белого для выходов без гаммы. Переопределения
//! Umbriel живут до config-unset или завершения композитора, в том числе
//! после перезагрузки его config.toml. Сам файл не меняем.
use crate::{
    config::{Error, Result, absolute},
    umbriel::{query, request},
};
use serde_json::{Value, json};
use std::{fs, path::PathBuf};

const NAME: &str = "hoshira_night_light";
const PRESET: &str = "effects.preset.hoshira_night_light";
const SCREEN: &str = "effects.screen";
const MONO: &str = r#"vec4 screen(vec2 uv) {
    vec4 c = umbriel_sample(uv);
    return vec4(vec3(dot(c.rgb, vec3(0.2126, 0.7152, 0.0722))), c.a);
}
"#;
const HEADER: &str = "// Hoshira Night Light ";

fn shader(warmth: Option<u16>) -> String {
    let Some(kelvin) = warmth else {
        return MONO.into();
    };
    let [_, green, blue] = super::white_point(kelvin);
    format!(
        "{HEADER}{kelvin}\nvec4 screen(vec2 uv) {{\n    return umbriel_sample(uv) * vec4(1.0, {green:.5}, {blue:.5}, 1.0);\n}}\n"
    )
}

fn generated(source: &str) -> bool {
    let warmth = source
        .lines()
        .next()
        .and_then(|line| line.strip_prefix(HEADER))
        .and_then(|value| value.parse::<u16>().ok())
        .filter(|kelvin| (2500..=6500).contains(kelvin));
    source == shader(warmth)
}

fn conflict() -> Error {
    Error::new("conflict", "В Umbriel уже выбран другой экранный эффект")
}

fn get(key: &str) -> Result<Value> {
    request(json!({"cmd":"config-get","args":[key]}))
}

fn check(effects: &Value, active: bool) -> Result<()> {
    let presets = effects["presets"].as_array().ok_or_else(conflict)?;
    let preset = presets.iter().find(|p| p["name"] == NAME);
    if active {
        if !preset.is_some_and(|p| p["kind"] == "screen" && p["state"] == "compiled") {
            return Err(Error::new("umbriel", "Umbriel не применил ночной свет"));
        }
    } else if preset.is_some()
        || effects["pools"]
            .as_array()
            .is_some_and(|p| p.iter().any(|v| v["name"] == NAME))
    {
        return Err(conflict());
    }
    let mut found = false;
    for owner in effects["owners"].as_array().ok_or_else(conflict)? {
        if owner["type"] != "output" {
            continue;
        }
        found = true;
        let screen = &owner["slots"]["screen"];
        if screen["name"] != (if active { NAME } else { "" })
            || screen["source"] != "default"
            || screen["suppressed"] != false
        {
            return Err(conflict());
        }
    }
    if !found {
        return Err(Error::new("umbriel", "Нет подключённых мониторов"));
    }
    Ok(())
}

pub(super) struct ScreenLight {
    path: PathBuf,
    installed: Option<String>,
}

impl ScreenLight {
    pub(super) fn new() -> Result<Self> {
        let path = absolute("XDG_RUNTIME_DIR")
            .ok_or_else(|| Error::new("environment", "Не задан XDG_RUNTIME_DIR"))?
            .join("hoshira-night-light.glsl");
        Ok(Self {
            path,
            installed: None,
        })
    }

    pub(super) fn apply(&mut self, warmth: Option<u16>) -> Result<()> {
        let source = shader(warmth);
        if let Some(previous) = &self.installed {
            check(&query("effects")?, true)?;
            if previous == &source {
                return Ok(());
            }
            self.check_preset()?;
            if self.read_shader()? != *previous {
                return Err(conflict());
            }
        } else {
            self.restore()?;
            check(&query("effects")?, false)?;
            let screen = get(SCREEN)?;
            if screen["override"] != false || screen["value"] != "" {
                return Err(conflict());
            }
        }
        let path = self
            .path
            .to_str()
            .ok_or_else(|| Error::new("environment", "Для шейдера нужен путь в UTF-8"))?;
        let preset = format!(r#"{{kind="screen",shader={}}}"#, json!(path));
        crate::preset::write_atomic(&self.path, &source)?;
        // Даже если ответ потеряется, при выходе проверим владельца и снимем наши изменения.
        let first = self.installed.replace(source).is_none();
        request(json!({"cmd":"config-set","args":[PRESET,preset]}))?;
        if first {
            request(json!({"cmd":"config-set","args":[SCREEN,json!(NAME).to_string()]}))?;
        }
        check(&query("effects")?, true)
    }

    pub(super) fn clear(&mut self) -> Result<()> {
        if self.installed.is_some() {
            self.restore()?;
            self.installed = None;
        }
        Ok(())
    }

    fn check_preset(&self) -> Result<()> {
        let preset = get(PRESET)?;
        if preset["override"] != true
            || preset["value"] != json!({"kind":"screen","shader":self.path})
        {
            return Err(conflict());
        }
        Ok(())
    }

    fn read_shader(&self) -> Result<String> {
        let meta = fs::symlink_metadata(&self.path)?;
        if !meta.is_file() || meta.len() > 1024 {
            return Err(conflict());
        }
        Ok(fs::read_to_string(&self.path)?)
    }

    fn restore(&self) -> Result<()> {
        let exists = self.path.try_exists()?;
        if !exists && self.installed.is_none() {
            return Ok(());
        }
        if exists && !generated(&self.read_shader()?) {
            return Err(conflict());
        }
        // Другой клиент мог изменить выбор, пока действовал ночной свет.
        if get("effects")?["value"]["preset"].get(NAME).is_some() {
            self.check_preset()?;
            let screen = get(SCREEN)?;
            if screen["override"] == true && screen["value"] == NAME {
                request(json!({"cmd":"config-unset","args":[SCREEN]}))?;
            }
            request(json!({"cmd":"config-unset","args":[PRESET]}))?;
        }
        if exists {
            fs::remove_file(&self.path)?;
        }
        Ok(())
    }
}

impl Drop for ScreenLight {
    fn drop(&mut self) {
        let _ = self.clear();
    }
}

// После аварийного завершения ядра временный шейдер остаётся в XDG_RUNTIME_DIR.
pub(super) fn cleanup() -> Result<()> {
    ScreenLight::new()?.restore()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_own_temperature_and_mono_shaders_are_removable() {
        for warmth in [None, Some(2500), Some(4200), Some(6500)] {
            let source = shader(warmth);
            assert!(generated(&source));
            assert!(!generated(&(source + "// manual")));
        }
        assert_ne!(shader(Some(3500)), shader(Some(5000)));
        assert!(!generated(&shader(Some(9000))));
    }

    #[test]
    fn protects_existing_effects_and_checks_all_outputs() {
        let output = json!({"type":"output","slots":{"screen":{"name":"","source":"default","suppressed":false}}});
        let mut effects =
            json!({"owners":[output,output,{"type":"window"}],"presets":[],"pools":[]});
        assert!(check(&effects, false).is_ok());
        effects["owners"][1]["slots"]["screen"]["name"] = json!("vignette");
        assert!(check(&effects, false).is_err());
        effects["presets"] = json!([{"kind":"screen","name":NAME,"state":"compiled"}]);
        effects["owners"][0]["slots"]["screen"]["name"] = json!(NAME);
        assert!(check(&effects, true).is_err());
        effects["owners"][1]["slots"]["screen"]["name"] = json!(NAME);
        assert!(check(&effects, true).is_ok());
        effects["owners"][1]["slots"]["screen"]["suppressed"] = json!(true);
        assert!(check(&effects, true).is_err());
        effects["owners"][1]["slots"]["screen"]["suppressed"] = json!(false);
        effects["presets"][0]["state"] = json!("unreferenced");
        assert!(check(&effects, true).is_err());
    }
}
