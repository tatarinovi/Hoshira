//! Лупа занимает только слот курсора. Временные назначения Umbriel переживают
//! перезапуск Core, поэтому вместе с шейдером сохраняем сведения для отката.
use super::{query, request};
use crate::i18n as tr;
use crate::{
    config::{Error, Result},
    magnifier_options::{DOUBLE_TAP_MS, MagnifierOptions},
    preset::write_atomic,
};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    fs,
    path::{Path, PathBuf},
    time::{Duration, Instant},
};

const NAME: &str = "hoshira_magnifier";
const PRESET: &str = "effects.preset.hoshira_magnifier";
const CURSOR: &str = "effects.cursor";
const HEADER: &str = "// Hoshira magnifier ";
const KEYS: [(&str, &str); 5] = [
    ("Escape", "off"),
    ("Ctrl+WheelUp", "zoom-in"),
    ("Ctrl+WheelDown", "zoom-out"),
    ("Shift+WheelUp", "grow"),
    ("Shift+WheelDown", "shrink"),
];

#[derive(Clone, Copy, Deserialize, PartialEq)]
#[serde(rename_all = "kebab-case")]
pub enum Action {
    Tap,
    Toggle,
    On,
    Off,
    Grow,
    Shrink,
    ZoomIn,
    ZoomOut,
}

fn get(key: &str) -> Result<Value> {
    request(json!({"cmd":"config-get","args":[key]}))
}

fn set(key: &str, toml: String) -> Result<()> {
    request(json!({"cmd":"config-set","args":[key,toml]})).map(drop)
}

fn unset(key: &str) -> Result<()> {
    request(json!({"cmd":"config-unset","args":[key]})).map(drop)
}

fn conflict() -> Error {
    Error::new("conflict", tr::UMBRIEL_CURSOR_EFFECT_BUSY)
}

fn check(effects: &Value, active: bool) -> Result<()> {
    let cursor = &effects["cursor"];
    if cursor["source"] != "default" || cursor["suppressed"] != false {
        return Err(conflict());
    }
    let preset = effects["presets"]
        .as_array()
        .ok_or_else(conflict)?
        .iter()
        .find(|p| p["name"] == NAME);
    if active {
        if cursor["name"] != NAME
            || !preset.is_some_and(|p| p["kind"] == "cursor" && p["state"] == "compiled")
        {
            return Err(Error::new("umbriel", tr::UMBRIEL_MAGNIFIER_FAILED));
        }
    } else if preset.is_some()
        || effects["pools"]
            .as_array()
            .is_some_and(|rows| rows.iter().any(|p| p["name"] == NAME))
    {
        return Err(conflict());
    }
    Ok(())
}

fn table(name: &str) -> Result<Value> {
    match get(name) {
        Ok(v) => Ok(v),
        Err(e) if e.code == "umbriel" && e.message == format!("unknown config key: {name}") => {
            Ok(Value::Null)
        }
        Err(e) => Err(e),
    }
}

// Первая запись в отсутствующей таблице может отключить встроенные сочетания.
// Не перехватываем занятые клавиши, в том числе назначенные через портал.
fn free_keys() -> Result<Vec<String>> {
    let binds = table("keybinds")?;
    let Some(keys) = binds["value"].as_object() else {
        return Ok(vec![]);
    };
    let modifier = get("general.mod_key")?;
    // По умолчанию Mod — Super или Alt, но его можно переназначить.
    let prefix = format!(
        "{}+",
        modifier["value"]
            .as_str()
            .unwrap_or("Super")
            .to_ascii_lowercase()
    );
    let canonical = |key: &str| {
        key.to_ascii_lowercase()
            .replace("mod+", &prefix)
            .replace("control+", "ctrl+")
    };
    let mut taken: Vec<_> = keys.keys().map(|k| canonical(k)).collect();
    let globals = table("global_shortcuts")?;
    for app in globals["value"]
        .as_object()
        .into_iter()
        .flat_map(|a| a.values())
    {
        taken.extend(
            app.as_object()
                .into_iter()
                .flat_map(|a| a.values())
                .filter_map(Value::as_str)
                .map(canonical),
        );
    }
    let registered = query("global-shortcuts")?;
    for app in registered.as_array().into_iter().flatten() {
        for item in app["shortcuts"].as_array().into_iter().flatten() {
            if let Some(trigger) = item["trigger"].as_str() {
                taken.push(canonical(trigger));
            }
        }
    }
    Ok(KEYS
        .iter()
        .filter(|(key, _)| !taken.contains(&key.to_ascii_lowercase()))
        .map(|(key, _)| key.to_string())
        .collect())
}

#[derive(Serialize, Deserialize, Clone, PartialEq)]
#[serde(deny_unknown_fields)]
struct Lens {
    options: MagnifierOptions,
    executable: String,
    keys: Vec<String>,
}

impl Lens {
    fn render(&self) -> String {
        let header = serde_json::to_string(self).unwrap();
        let source = self
            .options
            .shader(include_str!("../../integrations/umbriel/magnifier.glsl"));
        format!("{HEADER}{header}\n{source}")
    }

    fn read(path: &Path) -> Result<Option<Self>> {
        let meta = match path.symlink_metadata() {
            Ok(meta) => meta,
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => return Ok(None),
            Err(e) => return Err(e.into()),
        };
        if !meta.is_file() || meta.len() > 32768 {
            return Err(conflict());
        }
        let source = fs::read_to_string(path)?;
        let lens = source
            .lines()
            .next()
            .and_then(|line| line.strip_prefix(HEADER))
            .and_then(|header| serde_json::from_str::<Self>(header).ok())
            .filter(|lens| lens.options.valid() && lens.render() == source)
            .ok_or_else(conflict)?;
        Ok(Some(lens))
    }

    fn bindings(&self) -> impl Iterator<Item = (&'static str, String, String)> + '_ {
        let exe = self.executable.replace('\'', "'\\''");
        KEYS.into_iter()
            .filter(|(key, _)| self.keys.iter().any(|k| k == key))
            .map(move |(key, action)| {
                (
                    key,
                    format!("keybinds.\"{key}\""),
                    format!("spawn '{exe}' magnifier {action}"),
                )
            })
    }

    fn check_preset(&self, path: &Path) -> Result<()> {
        let expected = json!({"kind":"cursor","shader":path,"radius":self.options.size/2+8});
        if get(PRESET)? != json!({"override":true,"value":expected}) {
            return Err(conflict());
        }
        Ok(())
    }

    fn apply(&self, path: &Path, opening: bool) -> Result<()> {
        let radius = self.options.size / 2 + 8;
        let preset = format!(
            r#"{{kind="cursor",shader={},radius={radius}}}"#,
            json!(path)
        );
        write_atomic(path, &self.render())?;
        set(PRESET, preset)?;
        if opening {
            set(CURSOR, json!(NAME).to_string())?;
            for (_, key, cmd) in self.bindings() {
                set(&key, json!(cmd).to_string())?;
            }
        }
        check(&query("effects")?, true)
    }

    fn restore(&self, path: &Path) -> Result<()> {
        if !self.keys.is_empty() {
            let binds = table("keybinds")?;
            for (name, key, cmd) in self.bindings() {
                if binds["value"][name] == cmd && get(&key)? == json!({"override":true,"value":cmd})
                {
                    unset(&key)?;
                }
            }
        }
        if get("effects")?["value"]["preset"].get(NAME).is_some() {
            self.check_preset(path)?;
            if get(CURSOR)? == json!({"override":true,"value":NAME}) {
                unset(CURSOR)?;
            }
            unset(PRESET)?;
        }
        if Lens::read(path)?.is_some() {
            fs::remove_file(path)?;
        }
        Ok(())
    }
}

pub struct Session {
    path: PathBuf,
    last_tap: Option<Instant>,
    active: Option<Lens>,
}

impl Session {
    pub fn new(runtime: &Path) -> Self {
        Self {
            path: runtime.join("hoshira-magnifier/lens.glsl"),
            last_tap: None,
            active: None,
        }
    }

    pub fn status(&self, error: Option<&Error>) -> Value {
        json!({"active":self.active.is_some(), "options":self.active.as_ref().map(|l| l.options),
            "error":error.map_or("",|e|e.message.as_str())})
    }

    pub fn clear(&mut self) -> Result<()> {
        if let Some(lens) = self.active.as_ref() {
            let result = lens.restore(&self.path);
            // Чужой пресет или изменённый вручную файл больше не принадлежат лупе.
            if result.as_ref().err().is_none_or(|e| e.code == "conflict") {
                self.active = None;
            }
            result?;
        } else if let Some(stale) = Lens::read(&self.path)? {
            stale.restore(&self.path)?;
        }
        Ok(())
    }

    fn open(&mut self, options: MagnifierOptions, executable: &Path) -> Result<()> {
        self.clear()?;
        let effects = query("effects").map_err(|e| {
            if e.code == "io" {
                Error::new("umbriel", tr::UMBRIEL_CONNECTION_FAILED)
            } else {
                e
            }
        })?;
        check(&effects, false)?;
        if get(CURSOR)?["override"] != false
            || get("effects")?["value"]["preset"].get(NAME).is_some()
        {
            return Err(conflict());
        }
        let lens = Lens {
            options,
            executable: executable
                .to_str()
                .ok_or_else(|| Error::new("environment", tr::UMBRIEL_MAGNIFIER_PATH_UTF8))?
                .into(),
            keys: free_keys()?,
        };
        fs::create_dir_all(self.path.parent().unwrap())?;
        lens.apply(&self.path, true)?;
        self.active = Some(lens);
        Ok(())
    }

    fn adjust(&mut self, action: Action) -> Result<()> {
        let Some(lens) = &mut self.active else {
            return Ok(());
        };
        let mut next = lens.clone();
        match action {
            Action::Grow | Action::Shrink => next.options.resize(action == Action::Grow),
            Action::ZoomIn | Action::ZoomOut => next.options.zoom(action == Action::ZoomIn),
            _ => unreachable!(),
        }
        if next.options != lens.options {
            check(&query("effects")?, true)?;
            lens.check_preset(&self.path)?;
            if Lens::read(&self.path)?.as_ref() != Some(lens) {
                return Err(conflict());
            }
            let result = next.apply(&self.path, false);
            // Если подтверждение потерялось после смены радиуса, при откате
            // сверяем именно последнее установленное значение.
            if result.is_err() && lens.check_preset(&self.path).is_ok() {
                return result;
            }
            *lens = next;
            result?;
        }
        Ok(())
    }

    pub fn run(&mut self, action: Action, defaults: MagnifierOptions, exe: &Path) -> Result<()> {
        let last = self.last_tap.take();
        if action == Action::Tap
            && !last.is_some_and(|t| t.elapsed() <= Duration::from_millis(DOUBLE_TAP_MS))
        {
            self.last_tap = Some(Instant::now());
            return Ok(());
        }
        let result = match action {
            Action::Off => return self.clear(),
            Action::On if self.active.is_some() => return Ok(()),
            Action::Toggle | Action::Tap if self.active.is_some() => return self.clear(),
            Action::Toggle | Action::Tap | Action::On => self.open(defaults, exe),
            _ => self.adjust(action),
        };
        if result.is_err() {
            // Запрос мог выполниться, даже если ответ не дошёл.
            let _ = self.clear();
        }
        result
    }
}
