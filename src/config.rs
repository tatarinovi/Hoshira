use crate::layout::{self, Layouts};
use crate::wallpaper::{self, Wallpapers};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::{
    env,
    fs::{self, File, OpenOptions},
    io::{self, Write},
    os::unix::fs::OpenOptionsExt,
    path::{Path, PathBuf},
};

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Default)]
#[serde(rename_all = "snake_case")]
pub enum PanelMode {
    #[default]
    Dynamic,
    Line,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Default)]
#[serde(rename_all = "snake_case")]
pub enum PanelStyle {
    #[default]
    Capsules,
    Solid,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Fonts {
    pub ui: String,
    #[serde(default)]
    pub heading: Option<String>,
    #[serde(default)]
    pub numbers: Option<String>,
    #[serde(default)]
    pub mono: Option<String>,
}
impl Default for Fonts {
    fn default() -> Self {
        Self {
            ui: "Onest".into(),
            heading: None,
            numbers: Some("Inter".into()),
            mono: None,
        }
    }
}
impl Fonts {
    fn validate(&self) -> Result<()> {
        for name in [
            Some(&self.ui),
            self.heading.as_ref(),
            self.numbers.as_ref(),
            self.mono.as_ref(),
        ]
        .into_iter()
        .flatten()
        {
            if name.trim() != name
                || name.is_empty()
                || name.len() > 128
                || name.chars().any(char::is_control)
            {
                return Err(Error::new(
                    "invalid_value",
                    "Expected a font family of 1..128 bytes without surrounding whitespace",
                ));
            }
        }
        Ok(())
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Config {
    pub fonts: Fonts,
    pub preferences: crate::preferences::Preferences,
    pub version: u32,
    pub show_seconds: bool,
    pub ai_usage_percent: bool,
    pub ai_usage_minutes: u8,
    pub do_not_disturb: bool,
    #[serde(default)]
    pub panel_style: PanelStyle,
    #[serde(default)]
    pub panel_mode: PanelMode,
    #[serde(default = "layout::line_defaults")]
    pub line_layouts: Layouts,
    pub surface_opacity: u8,
    pub layouts: Layouts,
    pub wallpapers: Wallpapers,
    pub overview_blur: u8,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            version: 14,
            preferences: Default::default(),
            fonts: Fonts::default(),
            surface_opacity: 62,
            do_not_disturb: false,
            panel_style: PanelStyle::Capsules,
            panel_mode: PanelMode::Dynamic,
            line_layouts: layout::line_defaults(),
            wallpapers: Wallpapers::new(),
            overview_blur: 40,
            layouts: layout::defaults(),
            show_seconds: false,
            ai_usage_percent: true,
            ai_usage_minutes: 5,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct Error {
    pub code: &'static str,
    pub message: String,
}

impl Error {
    pub fn new(code: &'static str, reason: impl ToString) -> Self {
        Self {
            code,
            message: reason.to_string(),
        }
    }
}

impl From<io::Error> for Error {
    fn from(e: io::Error) -> Self {
        Self::new("io", e)
    }
}

pub type Result<T> = std::result::Result<T, Error>;

pub fn absolute(name: &str) -> Option<PathBuf> {
    env::var_os(name)
        .map(PathBuf::from)
        .filter(|p| p.is_absolute())
}

pub fn config_path() -> Result<PathBuf> {
    let dir = absolute("XDG_CONFIG_HOME")
        .or_else(|| absolute("HOME").map(|p| p.join(".config")))
        .ok_or_else(|| Error::new("environment", "Missing absolute XDG_CONFIG_HOME or HOME"))?;
    Ok(dir.join("hoshira/config.json"))
}

fn usage_minutes(minutes: u64) -> Result<u8> {
    match minutes {
        0 | 1 | 5 | 15 | 30 | 60 => Ok(minutes as u8),
        _ => Err(Error::new(
            "invalid_value",
            "ai_usage_minutes must be 0, 1, 5, 15, 30 or 60",
        )),
    }
}

impl Config {
    pub fn changed(&self, key: &str, value: Value) -> Result<Self> {
        let mut next = self.clone();
        match key {
            "preferences" => next.preferences = self.preferences.patch(value)?,
            "game_rule" => crate::game::edit(&mut next.preferences.game_apps, value)?,
            "reset_appearance" if value == true => {
                let defaults = Self::default();
                next.fonts = defaults.fonts;
                next.surface_opacity = defaults.surface_opacity;
                let prefs = defaults.preferences;
                next.preferences = crate::preferences::Preferences {
                    theme: prefs.theme,
                    glass_material: prefs.glass_material,
                    component_style: prefs.component_style,
                    edge_attached: prefs.edge_attached,
                    theme_mode: prefs.theme_mode,
                    light_start: prefs.light_start,
                    dark_start: prefs.dark_start,
                    accent: prefs.accent,
                    tint: prefs.tint,
                    auto_accent: false,
                    auto_tint: false,
                    spacing: prefs.spacing,
                    radius: prefs.radius,
                    text_size: prefs.text_size,
                    ..self.preferences.clone()
                };
            }
            "wallpapers" => {
                next.wallpapers =
                    serde_json::from_value(value).map_err(|e| Error::new("invalid_value", e))?;
                wallpaper::validate(&next.wallpapers, true)?;
            }
            "overview_blur" => {
                next.overview_blur =
                    serde_json::from_value(value).map_err(|e| Error::new("invalid_value", e))?;
                wallpaper::validate_blur(next.overview_blur)?;
            }
            "panel_mode" => {
                next.panel_mode =
                    serde_json::from_value(value).map_err(|e| Error::new("invalid_value", e))?;
            }
            "line_layouts" => {
                next.line_layouts =
                    serde_json::from_value(value).map_err(|e| Error::new("invalid_value", e))?;
                layout::validate_line(&next.line_layouts)?;
                layout::preserve_line_choice(&mut next.line_layouts);
            }
            "layouts" => {
                let mut value = value;
                layout::upgrade(&mut value);
                next.layouts =
                    serde_json::from_value(value).map_err(|e| Error::new("invalid_value", e))?;
                layout::validate(&next.layouts)?;
            }
            "fonts" => {
                next.fonts =
                    serde_json::from_value(value).map_err(|e| Error::new("invalid_value", e))?;
                next.fonts.validate()?;
            }
            "surface_opacity" => {
                next.surface_opacity =
                    value.as_u64().filter(|v| *v <= 100).ok_or_else(|| {
                        Error::new("invalid_value", "Expected integer opacity 0..100")
                    })? as u8;
            }
            "panel_style" => {
                next.panel_style =
                    serde_json::from_value(value).map_err(|e| Error::new("invalid_value", e))?
            }
            "do_not_disturb" => {
                next.do_not_disturb = value
                    .as_bool()
                    .ok_or_else(|| Error::new("invalid_value", "Expected boolean"))?
            }
            "ai_usage_minutes" => {
                next.ai_usage_minutes = usage_minutes(value.as_u64().unwrap_or(u64::MAX))?;
            }
            "ai_usage_percent" => {
                next.ai_usage_percent = value.as_bool().ok_or_else(|| {
                    Error::new("invalid_value", "ai_usage_percent requires a boolean")
                })?
            }
            "show_seconds" => {
                next.show_seconds = value
                    .as_bool()
                    .ok_or_else(|| Error::new("invalid_value", "show_seconds requires a boolean"))?
            }
            _ => return Err(Error::new("unknown_key", "Unknown configuration key")),
        }
        Ok(next)
    }
}

// Read-only. Never recover or rewrite the profile while checking a candidate.
pub(crate) fn preflight() -> Result<()> {
    let path = config_path()?;
    if read(&path)?.is_none() {
        read(&path.with_extension("bak"))?;
    }
    Ok(())
}

fn read(path: &Path) -> Result<Option<Config>> {
    let bytes = match fs::read(path) {
        Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(None),
        other => other?,
    };
    let invalid = |e| Error::new("invalid_config", e);
    let mut raw: Value = serde_json::from_slice(&bytes).map_err(invalid)?;
    let version = raw.get("version").and_then(Value::as_u64);
    if matches!(version, Some(2..=6)) {
        layout::upgrade(&mut raw["layouts"]);
    }
    match version {
        Some(1) => {
            #[derive(Deserialize)]
            #[serde(deny_unknown_fields)]
            struct Legacy {
                #[serde(rename = "version")]
                _version: u32,
                show_seconds: bool,
            }
            let old: Legacy = serde_json::from_slice(&bytes).map_err(invalid)?;
            Ok(Some(Config {
                show_seconds: old.show_seconds,
                ..Config::default()
            }))
        }
        Some(2) => {
            #[derive(Deserialize)]
            #[serde(deny_unknown_fields)]
            struct Legacy {
                #[serde(rename = "version")]
                _version: u32,
                show_seconds: bool,
                layouts: Layouts,
            }
            let mut old: Legacy = serde_json::from_value(raw).map_err(invalid)?;
            layout::validate(&old.layouts).map_err(|e| Error::new("invalid_config", e.message))?;
            layout::add_ai_usage(&mut old.layouts);
            Ok(Some(Config {
                show_seconds: old.show_seconds,
                layouts: old.layouts,
                ..Config::default()
            }))
        }
        Some(3..=14) => {
            if matches!(version, Some(3 | 4)) {
                raw["do_not_disturb"] = false.into();
            }
            if matches!(version, Some(3..=5)) {
                raw["surface_opacity"] = Config::default().surface_opacity.into();
            }
            if matches!(version, Some(3..=6)) {
                raw["fonts"] = serde_json::to_value(Fonts::default()).map_err(invalid)?;
            }
            if matches!(version, Some(3..=11)) {
                let mut defaults = serde_json::to_value(crate::preferences::Preferences::default())
                    .map_err(invalid)?;
                if matches!(version, Some(8..=11)) {
                    let old = raw["preferences"]
                        .as_object()
                        .ok_or_else(|| Error::new("invalid_config", "Missing preferences"))?;
                    for (key, value) in old {
                        defaults[key] = value.clone();
                    }
                }
                raw["preferences"] = defaults;
            }
            raw["version"] = 14.into();
            if matches!(version, Some(3..=12)) {
                raw["ai_usage_percent"] = true.into();
                raw["ai_usage_minutes"] = 5.into();
            }
            // Earlier v14 builds predate glass materials. Migrate in memory only.
            if let Some(prefs) = raw["preferences"].as_object_mut() {
                prefs
                    .entry("glass_material")
                    .or_insert_with(|| serde_json::json!("classic"));
            }
            // Retired Naomi controls are tolerated only in saved profiles.
            if let Some(prefs) = raw["preferences"].as_object_mut() {
                for key in [
                    "naomi_model",
                    "naomi_tracking",
                    "naomi_glance_seconds",
                    "naomi_accent",
                ] {
                    prefs.remove(key);
                }
            }
            // Older profiles used a single switch for banners and sound.
            if raw["preferences"].get("game_pause_sound").is_none()
                && let Some(old) = raw["preferences"]["game_pause_notifications"].as_bool()
            {
                raw["preferences"]["game_pause_sound"] = old.into();
            }
            let mut config: Config = serde_json::from_value(raw).map_err(invalid)?;
            config
                .preferences
                .validate()
                .map_err(|e| Error::new("invalid_config", e.message))?;
            config
                .fonts
                .validate()
                .map_err(|e| Error::new("invalid_config", e.message))?;
            usage_minutes(config.ai_usage_minutes.into())
                .map_err(|e| Error::new("invalid_config", e.message))?;
            if config.surface_opacity > 100 {
                return Err(Error::new("invalid_config", "Expected opacity 0..100"));
            }
            layout::upgrade_line(&mut config.line_layouts);
            layout::validate_line(&config.line_layouts)
                .map_err(|e| Error::new("invalid_config", e.message))?;
            layout::validate(&config.layouts)
                .map_err(|e| Error::new("invalid_config", e.message))?;
            if matches!(version, Some(3..=12)) {
                layout::add_ai_usage(&mut config.layouts);
            }
            wallpaper::validate(&config.wallpapers, false)
                .and_then(|()| wallpaper::validate_blur(config.overview_blur))
                .map_err(|e| Error::new("invalid_config", e.message))?;
            Ok(Some(config))
        }
        Some(other) => Err(Error::new("unsupported_version", other)),
        None => Err(Error::new("invalid_config", "Missing integer version")),
    }
}

// Caller holds the directory lock throughout load and commit.
pub(crate) fn replace(path: &Path, bytes: &[u8]) -> Result<()> {
    let temp = path.with_extension("tmp");
    if let Err(e) = fs::remove_file(&temp)
        && e.kind() != io::ErrorKind::NotFound
    {
        return Err(e.into());
    }
    let mut file = OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(&temp)?;
    file.write_all(bytes)?;
    file.sync_all()?;
    fs::rename(temp, path)?;
    if let Err(e) = File::open(path.parent().unwrap()).and_then(|dir| dir.sync_all()) {
        // rename already committed. Keep memory consistent with visible file.
        eprintln!("directory sync failed: {e}");
    }
    Ok(())
}

fn save(path: &Path, config: &Config) -> Result<()> {
    replace(
        path,
        &serde_json::to_vec_pretty(config).expect("Config is serializable"),
    )
}

pub struct Store {
    _lock: File,
    pub path: PathBuf,
    pub current: Config,
    pub startup: &'static str,
}

impl Store {
    pub fn load(path: PathBuf) -> Result<Self> {
        fs::create_dir_all(path.parent().unwrap())?;
        let lock = File::open(path.parent().unwrap())?;
        lock.try_lock().map_err(|e| Error::new("locked", e))?;
        let (current, startup) = match read(&path) {
            Ok(Some(config)) => (config, "loaded"),
            primary => {
                let broken = match primary {
                    Err(e) if e.code == "invalid_config" => true,
                    Err(e) => return Err(e),
                    _ => false,
                };
                let backup = read(&path.with_extension("bak"))?;
                let (config, status) = match backup {
                    Some(config) => (config, "recovered"),
                    None if broken => return Err(Error::new("invalid_config", "No valid backup")),
                    None => (Config::default(), "created"),
                };
                if broken {
                    replace(&path.with_extension("corrupt"), &fs::read(&path)?)?;
                }
                save(&path, &config)?;
                (config, status)
            }
        };
        Ok(Self {
            _lock: lock,
            path,
            current,
            startup,
        })
    }

    pub fn set(&mut self, key: &str, value: Value) -> Result<bool> {
        let next = self.current.changed(key, value)?;
        if self.current == next {
            return Ok(false);
        }
        save(&self.path.with_extension("bak"), &self.current)?;
        save(&self.path, &next)?;
        self.current = next;
        Ok(true)
    }
}
