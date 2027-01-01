use crate::config::{Error, Result};
use crate::i18n as tr;
use crate::magnifier_options::MagnifierOptions;
use serde::{Deserialize, Serialize};
use serde_json::Value;

#[derive(Clone, Copy, Debug, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum RecordingFormat {
    Mkv,
    Mp4,
    Webm,
}

#[derive(Clone, Copy, Debug, Serialize, Deserialize, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct RecordingOptions {
    pub format: RecordingFormat,
    pub fps: u8,
}

impl Default for RecordingOptions {
    fn default() -> Self {
        Self {
            format: RecordingFormat::Mkv,
            fps: 30,
        }
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct SwitcherOptions {
    pub thumbnail_scale: u8,
    pub current_workspace_only: bool,
}

impl Default for SwitcherOptions {
    fn default() -> Self {
        Self {
            thumbnail_scale: 100,
            current_workspace_only: false,
        }
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct OsdOptions {
    pub output: String,
    pub position: u8,
    pub duration_ms: u16,
    pub keyboard: bool,
    pub sound: bool,
    pub mic: bool,
    pub brightness: bool,
}

impl Default for OsdOptions {
    fn default() -> Self {
        Self {
            output: String::new(),
            position: 4,
            duration_ms: 950,
            keyboard: true,
            sound: true,
            mic: true,
            brightness: true,
        }
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct NoticeRule {
    pub banner: bool,
    pub sound: bool,
    pub history: bool,
    #[serde(default = "default_enabled", skip_serializing_if = "is_enabled")]
    pub progress: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Widget {
    pub kind: String,
    pub x: u16,
    pub y: u16,
    pub width: u16,
    pub height: u16,
    pub opacity: u8,
    pub text: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub locked: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub hidden: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub material_background: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub behind_object: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub face: Option<WidgetFace>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub show_date: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub show_weekday: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub show_seconds: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub local_contrast: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub visualizer_style: Option<VisualizerStyle>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub full_width: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub gain: Option<u16>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub smoothing: Option<u8>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub angle: Option<i16>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub gradient: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub idle_wave: Option<bool>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub plate_shape: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub plate_tone: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub plate_shadow: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub graph_style: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub graph_animation: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub cover: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub spectrum_color: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub widget_color: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub content_align: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum WidgetFace {
    Cpu,
    Gpu,
    Ram,
    Swap,
    Temp,
    Forecast,
    Analog,
    Digits,
    Day,
    Outline,
    Stack,
    Arc,
    Month,
    Vinyl,
    Poster,
    Strip,
    Stage,
    Turntable,
    Lyrics,
    City,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum VisualizerStyle {
    Pixel,
    Wave,
    Bars,
    Split,
    Dots,
    Segments,
    Ribbon,
    Curtain,
    Line,
    Frame,
    Radial,
    Orb,
    Spiral,
    Aura,
    Flame,
    Fall,
    Ring,
    Stars,
    City,
    Rain,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct CalendarAccount {
    url: String,
    user: String,
}

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum ThemeMode {
    #[default]
    Manual,
    Schedule,
    Wallpaper,
}
fn default_shot_weight() -> u8 {
    3
}

fn attachment_limit_mb() -> u16 {
    20
}
fn light_start() -> u16 {
    480
}
fn dark_start() -> u16 {
    1170
}
fn night_start() -> u16 {
    20 * 60
}
fn night_end() -> u16 {
    7 * 60
}
fn night_kelvin() -> u16 {
    4500
}
fn night_transition() -> u8 {
    30
}
fn naomi_scale() -> u8 {
    100
}
fn naomi_outfit() -> String {
    "cargo".into()
}
fn naomi_upper() -> String {
    "top".into()
}

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Theme {
    #[default]
    Dark,
    Light,
}

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum GlassMaterial {
    #[default]
    Classic,
    Frost,
    Lens,
    Prism,
    Glow,
    #[serde(rename = "liquid-glass")]
    LiquidGlass,
}

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum ComponentStyle {
    #[default]
    Classic,
    Expressive,
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct NaomiWardrobe {
    pub enabled: bool,
    pub outfit: String,
    pub accent: String,
    pub ears: bool,
    pub clips: bool,
    pub headphones: bool,
    pub ornaments: bool,
}

impl Default for NaomiWardrobe {
    fn default() -> Self {
        Self {
            enabled: false,
            outfit: "eclipse".into(),
            accent: "#d592e2".into(),
            ears: false,
            clips: false,
            headphones: false,
            ornaments: true,
        }
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct SharingPrivacy {
    pub enabled: bool,
    pub notifications: bool,
    pub calendar: bool,
    pub clipboard: bool,
    pub notes: bool,
    pub naomi: bool,
}

impl Default for SharingPrivacy {
    fn default() -> Self {
        Self {
            enabled: true,
            notifications: true,
            calendar: true,
            clipboard: true,
            notes: true,
            naomi: true,
        }
    }
}

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(deny_unknown_fields)]
pub struct Preferences {
    #[serde(default)]
    pub privacy: SharingPrivacy,
    #[serde(default)]
    pub game_mode: crate::game::Mode,
    #[serde(default)]
    pub game_scope: crate::game::Scope,
    #[serde(default = "default_enabled")]
    pub game_pause_sound: bool,
    #[serde(default)]
    pub game_apps: crate::game::Rules,
    #[serde(default = "default_enabled")]
    pub game_pause_notifications: bool,
    #[serde(default = "default_enabled")]
    pub game_pause_motion: bool,
    #[serde(default = "default_enabled")]
    pub game_pause_visualizers: bool,
    #[serde(default)]
    pub integrations: crate::integrations::Options,
    #[serde(default)]
    pub auto_width: bool,
    #[serde(default)]
    pub activity_tracking: bool,
    #[serde(default)]
    pub mic_ducking: bool,
    #[serde(default = "default_enabled")]
    pub ai_usage_enabled: bool,
    #[serde(default = "default_enabled")]
    pub ai_chatgpt: bool,
    #[serde(default = "default_enabled")]
    pub ai_openrouter: bool,
    #[serde(default)]
    pub pinned_sessions: Vec<String>,
    #[serde(default)]
    pub pinned_models: Vec<String>,
    #[serde(default)]
    pub opencode_model: String,
    #[serde(default = "default_enabled")]
    pub opencode_activity: bool,
    #[serde(default)]
    pub island: crate::island::Island,
    #[serde(default)]
    pub recent_models: Vec<String>,
    #[serde(default)]
    pub hidden_indicators: Vec<Indicator>,
    #[serde(default)]
    pub indicator_order: Vec<Indicator>,
    pub widgets: std::collections::BTreeMap<String, Vec<Widget>>,
    #[serde(default)]
    pub calendar: Option<CalendarAccount>,
    #[serde(default)]
    pub clipboard_history: bool,
    #[serde(default)]
    pub lyrics_lrclib: bool,
    pub weather_city: String,
    pub primary_output: String,
    #[serde(default)]
    pub ai: crate::ai_options::Integration,
    #[serde(default)]
    pub naomi_chat: crate::ai_options::Conversation,
    #[serde(default)]
    pub naomi_3d: NaomiWardrobe,
    #[serde(default)]
    pub naomi_hidden_until: i64,
    // Existing profiles keep the original screen-to-scale mapping.
    #[serde(default)]
    pub naomi_fit_area: bool,
    #[serde(default)]
    pub naomi_enabled: bool,
    #[serde(default)]
    pub naomi_output: String,
    #[serde(default)]
    pub naomi_dock_left: bool,
    #[serde(default = "naomi_scale")]
    pub naomi_scale: u8,
    #[serde(default)]
    pub naomi_base: bool,
    #[serde(default = "naomi_outfit")]
    pub naomi_outfit: String,
    #[serde(default = "naomi_upper")]
    pub naomi_upper: String,
    #[serde(default = "default_enabled")]
    pub naomi_ears: bool,
    #[serde(default)]
    pub naomi_headphones: bool,
    #[serde(default = "default_enabled")]
    pub naomi_hide_fullscreen: bool,
    #[serde(default)]
    pub wireguard_uuid: String,
    #[serde(default = "default_enabled")]
    pub cursor_motion_blur: bool,
    #[serde(default)]
    pub magnifier: MagnifierOptions,
    #[serde(default)]
    pub switcher: SwitcherOptions,
    #[serde(default)]
    pub osd: OsdOptions,
    pub clock_12h: bool,
    pub date_format: String,
    pub current_workspace_only: bool,
    pub record_launches: bool,
    pub hidden_tray: Vec<String>,
    #[serde(default)]
    pub line_favorites: Vec<String>,
    pub notice_rules: std::collections::BTreeMap<String, NoticeRule>,
    pub notice_sound: bool,
    pub retention_minutes: u16,
    #[serde(default)]
    pub persist_notifications: bool,
    #[serde(default)]
    pub quiet_until_ms: u64,
    pub quiet_schedule: bool,
    #[serde(default)]
    pub idle_lock_minutes: u16,
    #[serde(default)]
    pub idle_screen_minutes: u16,
    #[serde(default)]
    pub idle_sleep_minutes: u16,
    #[serde(default)]
    pub update_interval_hours: u8,
    #[serde(default)]
    pub update_aur: bool,
    pub quiet_start: u16,
    pub quiet_end: u16,
    #[serde(default)]
    pub night_mode: crate::night_light::Mode,
    #[serde(default)]
    pub night_filter: crate::night_light::Filter,
    #[serde(default = "night_kelvin")]
    pub night_kelvin: u16,
    #[serde(default = "night_start")]
    pub night_start: u16,
    #[serde(default = "night_end")]
    pub night_end: u16,
    #[serde(default = "night_transition")]
    pub night_transition: u8,
    #[serde(default)]
    pub theme: Theme,
    #[serde(default)]
    pub glass_material: GlassMaterial,
    #[serde(default)]
    pub component_style: ComponentStyle,
    #[serde(default)]
    pub edge_attached: bool,
    #[serde(default = "attachment_limit_mb")]
    pub attachment_limit_mb: u16,
    #[serde(default)]
    pub recording: RecordingOptions,
    #[serde(default = "default_shot_weight")]
    pub shot_weight: u8,
    #[serde(default)]
    pub shot_color: String,
    #[serde(default)]
    pub theme_mode: ThemeMode,
    #[serde(default = "light_start")]
    pub light_start: u16,
    #[serde(default = "dark_start")]
    pub dark_start: u16,
    pub accent: String,
    pub tint: String,
    pub auto_accent: bool,
    pub auto_tint: bool,
    pub text_size: u8,
    pub radius: u8,
    pub spacing: u8,
    pub motion: u16,
    #[serde(default, skip_serializing_if = "std::collections::BTreeMap::is_empty")]
    pub motion_durations: std::collections::BTreeMap<String, u16>,
    pub hover_ms: u16,
    pub fox_tracking: bool,
    pub recent_first: bool,
    pub tray_all: bool,
    pub task_width: u16,
    pub banner_seconds: u8,
    #[serde(default)]
    pub gallery_folder: String,
    #[serde(default)]
    pub desktop_effect: String,
    #[serde(default)]
    pub wall_layers: std::collections::BTreeMap<String, String>,
    pub rotation_folder: String,
    pub rotation_minutes: u16,
}
#[derive(Clone, Debug, Serialize, Deserialize, PartialEq, Eq, Ord, PartialOrd)]
#[serde(rename_all = "snake_case")]
pub enum Indicator {
    Keyboard,
    Network,
    Monitor,
    // Accepted for compatibility with saved hidden_indicators only.
    Hex,
    Wifi,
    Wired,
    Offline,
    Bluetooth,
    Mic,
    Sound,
    Battery,
    Bell,
}

fn is_enabled(value: &bool) -> bool {
    *value
}

fn default_enabled() -> bool {
    true
}

impl Default for Preferences {
    fn default() -> Self {
        Self {
            integrations: Default::default(),
            game_mode: crate::game::Mode::Off,
            game_scope: crate::game::Scope::All,
            game_pause_sound: true,
            game_apps: Default::default(),
            game_pause_notifications: true,
            game_pause_motion: true,
            game_pause_visualizers: true,
            auto_width: false,
            activity_tracking: false,
            mic_ducking: false,
            ai_usage_enabled: default_enabled(),
            ai_chatgpt: default_enabled(),
            ai_openrouter: default_enabled(),
            pinned_sessions: Vec::new(),
            pinned_models: Vec::new(),
            opencode_model: String::new(),
            opencode_activity: true,
            island: Default::default(),
            recent_models: Vec::new(),
            widgets: Default::default(),
            calendar: None,
            clipboard_history: false,
            lyrics_lrclib: false,
            weather_city: String::new(),
            primary_output: String::new(),
            ai: Default::default(),
            naomi_chat: Default::default(),
            naomi_3d: Default::default(),
            naomi_hidden_until: 0,
            naomi_fit_area: true,
            naomi_enabled: false,
            naomi_output: String::new(),
            naomi_dock_left: false,
            naomi_scale: naomi_scale(),
            naomi_base: false,
            naomi_outfit: naomi_outfit(),
            naomi_upper: naomi_upper(),
            naomi_ears: true,
            naomi_headphones: false,
            naomi_hide_fullscreen: true,
            wireguard_uuid: String::new(),
            cursor_motion_blur: default_enabled(),
            magnifier: MagnifierOptions::default(),
            switcher: SwitcherOptions::default(),
            osd: OsdOptions::default(),
            clock_12h: false,
            date_format: "short".into(),
            current_workspace_only: false,
            record_launches: true,
            hidden_indicators: Vec::new(),
            indicator_order: Vec::new(),
            hidden_tray: Vec::new(),
            line_favorites: Vec::new(),
            privacy: SharingPrivacy::default(),
            notice_rules: Default::default(),
            notice_sound: false,
            retention_minutes: 0,
            persist_notifications: false,
            quiet_until_ms: 0,
            quiet_schedule: false,
            idle_lock_minutes: 0,
            idle_screen_minutes: 0,
            idle_sleep_minutes: 0,
            update_interval_hours: 0,
            update_aur: false,
            quiet_start: 1320,
            quiet_end: 480,
            night_mode: Default::default(),
            night_filter: Default::default(),
            night_kelvin: night_kelvin(),
            night_start: night_start(),
            night_end: night_end(),
            night_transition: night_transition(),
            theme: Theme::default(),
            glass_material: GlassMaterial::default(),
            component_style: ComponentStyle::default(),
            edge_attached: false,
            attachment_limit_mb: attachment_limit_mb(),
            recording: RecordingOptions::default(),
            shot_weight: default_shot_weight(),
            shot_color: String::new(),
            theme_mode: ThemeMode::default(),
            light_start: light_start(),
            dark_start: dark_start(),
            accent: "#a8e6d2".into(),
            tint: "#242d3b".into(),
            auto_accent: false,
            auto_tint: false,
            text_size: 14,
            radius: 12,
            spacing: 8,
            motion: 100,
            motion_durations: Default::default(),
            hover_ms: 400,
            fox_tracking: true,
            recent_first: false,
            tray_all: false,
            task_width: 174,
            banner_seconds: 5,
            gallery_folder: String::new(),
            desktop_effect: String::new(),
            wall_layers: Default::default(),
            rotation_folder: String::new(),
            rotation_minutes: 0,
        }
    }
}
impl Preferences {
    pub fn validate(&self) -> Result<()> {
        if !(2500..=6500).contains(&self.night_kelvin)
            || self.night_transition > 60
            || self.night_start >= 1440
            || self.night_end >= 1440
            || self.night_start == self.night_end
        {
            return Err(Error::new("invalid_value", tr::INVALID_NIGHT_LIGHT));
        }
        self.integrations.validate()?;
        if self.osd.position > 8
            || !(300..=3000).contains(&self.osd.duration_ms)
            || self.osd.output.len() > 320
            || self.osd.output.chars().any(char::is_control)
        {
            return Err(Error::new("invalid_value", tr::INVALID_INDICATORS));
        }
        crate::game::validate(&self.game_apps)?;
        if !self.island.valid() {
            return Err(Error::new("invalid_value", tr::INVALID_ISLAND));
        }
        if !matches!(self.switcher.thumbnail_scale, 75 | 100 | 125) {
            return Err(Error::new("invalid_value", tr::INVALID_SWITCHER));
        }
        if !self.magnifier.valid() {
            return Err(Error::new("invalid_value", tr::INVALID_MAGNIFIER));
        }
        if self
            .hidden_indicators
            .iter()
            .collect::<std::collections::BTreeSet<_>>()
            .len()
            != self.hidden_indicators.len()
        {
            return Err(Error::new("invalid_value", tr::INVALID_DUPLICATE_INDICATOR));
        }
        let ordered = self
            .indicator_order
            .iter()
            .collect::<std::collections::BTreeSet<_>>();
        if ordered.len() != self.indicator_order.len()
            || self
                .indicator_order
                .iter()
                .any(|i| matches!(i, Indicator::Keyboard | Indicator::Hex | Indicator::Network))
        {
            return Err(Error::new("invalid_value", tr::INVALID_ICON_ORDER));
        }
        let color = |s: &str| {
            s.len() == 7 && s.starts_with('#') && s[1..].bytes().all(|c| c.is_ascii_hexdigit())
        };
        let valid_name =
            |s: &str| !s.trim().is_empty() && s.len() <= 320 && !s.chars().any(char::is_control);
        self.ai.validate()?;
        self.naomi_chat.validate()?;
        if !matches!(
            self.naomi_3d.outfit.as_str(),
            "eclipse" | "nova" | "lunaria" | "afterglow" | "auto"
        ) {
            return Err(Error::new("invalid_value", tr::INVALID_NAOMI_3D_OUTFIT));
        }
        if !matches!(
            self.naomi_3d.accent.as_str(),
            "#d592e2" | "#ffa6b9" | "#97ded1" | "#92bfff" | "#ffd68d" | "wallpaper"
        ) {
            return Err(Error::new("invalid_value", tr::INVALID_NAOMI_3D_ACCENT));
        }
        if !(-1..=253402300799).contains(&self.naomi_hidden_until) {
            return Err(Error::new("invalid_value", tr::INVALID_NAOMI_TIMEOUT));
        }
        if self.line_favorites.len() > 64
            || self
                .line_favorites
                .iter()
                .any(|id| !valid_name(id) || id.contains('/'))
            || self
                .line_favorites
                .iter()
                .collect::<std::collections::BTreeSet<_>>()
                .len()
                != self.line_favorites.len()
        {
            return Err(Error::new(
                "invalid_value",
                "Invalid pinned application IDs",
            ));
        }
        if !self.naomi_output.is_empty() && !valid_name(&self.naomi_output) {
            return Err(Error::new("invalid_value", tr::INVALID_NAOMI_OUTPUT));
        }
        if !(60..=150).contains(&self.naomi_scale) {
            return Err(Error::new("invalid_value", tr::INVALID_NAOMI_SCALE));
        }
        if !matches!(self.naomi_outfit.as_str(), "cargo" | "iris") {
            return Err(Error::new("invalid_value", tr::INVALID_NAOMI_OUTFIT));
        }
        if !matches!(self.naomi_upper.as_str(), "top" | "tank") {
            return Err(Error::new("invalid_value", tr::INVALID_NAOMI_TOP));
        }
        if !self.opencode_model.is_empty()
            && (!valid_name(&self.opencode_model)
                || self.opencode_model.trim() != self.opencode_model)
        {
            return Err(Error::new("invalid_value", tr::INVALID_OPENCODE_MODEL));
        }
        for (ids, limit) in [
            (&self.pinned_models, 64),
            (&self.recent_models, 8),
            (&self.pinned_sessions, 64),
        ] {
            if ids.len() > limit
                || ids.iter().any(|id| !valid_name(id))
                || ids.iter().collect::<std::collections::BTreeSet<_>>().len() != ids.len()
            {
                return Err(Error::new("invalid_value", tr::INVALID_OPENCODE_LISTS));
            }
        }
        if let Some(account) = &self.calendar {
            let url = &account.url;
            let host = url
                .strip_prefix("https://")
                .unwrap_or("")
                .split('/')
                .next()
                .unwrap_or("");
            if host.is_empty()
                || host.contains('@')
                || url.len() > 2048
                || url.contains(['?', '#', '\\'])
                || url.chars().any(|c| c.is_control() || c.is_whitespace())
                || !valid_name(&account.user)
                || account.user.trim() != account.user
                || account.user.contains(':')
            {
                return Err(Error::new("invalid_value", tr::INVALID_CALDAV));
            }
        }
        let uuid = &self.wireguard_uuid;
        if !uuid.is_empty()
            && (uuid.len() != 36
                || !uuid.bytes().enumerate().all(|(i, b)| match i {
                    8 | 13 | 18 | 23 => b == b'-',
                    _ => b.is_ascii_hexdigit(),
                }))
        {
            return Err(Error::new("invalid_value", tr::INVALID_WIREGUARD_PROFILE));
        }
        if self.weather_city.len() > 160
            || self.weather_city.trim() != self.weather_city
            || self.weather_city.chars().any(char::is_control)
        {
            return Err(Error::new("invalid_value", tr::INVALID_CITY));
        }
        if self.idle_lock_minutes > 1440
            || self.idle_screen_minutes > 1440
            || self.idle_sleep_minutes > 1440
        {
            return Err(Error::new("invalid_value", tr::INVALID_IDLE_TIMEOUT));
        }
        if !matches!(self.update_interval_hours, 0 | 6 | 12 | 24) {
            return Err(Error::new("invalid_value", tr::INVALID_UPDATE_INTERVAL));
        }
        if !matches!(self.shot_weight, 3 | 5 | 8)
            || (!self.shot_color.is_empty() && !color(&self.shot_color))
        {
            return Err(Error::new("invalid_value", tr::INVALID_SCREENSHOT_OPTIONS));
        }
        if !matches!(self.recording.fps, 24 | 30 | 60) {
            return Err(Error::new("invalid_value", tr::INVALID_RECORDING_FPS));
        }
        if !(1..=2000).contains(&self.attachment_limit_mb) {
            return Err(Error::new("invalid_value", tr::INVALID_ATTACHMENT_LIMIT));
        }
        if self.widgets.len() > 16
            || self.widgets.iter().any(|(output, items)| {
                !valid_name(output)
                    || items.len() > 16
                    || items.iter().any(|w| {
                        !matches!(
                            w.kind.as_str(),
                            "clock"
                                | "calendar"
                                | "note"
                                | "weather"
                                | "music"
                                | "scene"
                                | "visualizer"
                                | "graph"
                                | "network"
                                | "bluetooth"
                                | "phone"
                        ) || (w.kind != "clock"
                            && (w.show_date.is_some()
                                || w.show_weekday.is_some()
                                || w.local_contrast.is_some()
                                || w.show_seconds.is_some()))
                            || !w.valid_style(color)
                            || !w.valid_geometry()
                            || w.x > 1000
                            || w.y > 1000
                            || w.opacity > 100
                            || w.text.len() > 2048
                            || (w.kind != "note" && !w.text.is_empty())
                    })
            })
            || serde_json::to_vec(&self.widgets).map_or(true, |v| v.len() > 32768)
        {
            return Err(Error::new("invalid_value", tr::INVALID_WIDGET_LAYOUT));
        }
        if (!self.primary_output.is_empty() && !valid_name(&self.primary_output))
            || !matches!(
                self.date_format.as_str(),
                "short" | "numeric" | "weekday" | "iso"
            )
            || self.light_start >= 1440
            || self.dark_start >= 1440
            || self.dark_start == self.light_start
            || self.quiet_start >= 1440
            || self.quiet_end >= 1440
            || self.quiet_start == self.quiet_end
            || self.retention_minutes > 10080
            || self.quiet_until_ms > 253_402_300_799_000
            || self.hidden_tray.len() > 64
            || self.notice_rules.len() > 64
            || self.hidden_tray.iter().any(|name| !valid_name(name))
            || self.notice_rules.keys().any(|app| !valid_name(app))
            || self
                .hidden_tray
                .iter()
                .collect::<std::collections::BTreeSet<_>>()
                .len()
                != self.hidden_tray.len()
        {
            return Err(Error::new(
                "invalid_value",
                tr::INVALID_CALENDAR_PREFERENCES,
            ));
        }
        if !color(&self.accent)
            || !color(&self.tint)
            || !(12..=17).contains(&self.text_size)
            || self.radius > 20
            || !(6..=12).contains(&self.spacing)
            || self.motion > 200
            || self.motion_durations.iter().any(|(key, ms)| {
                *ms > 1000
                    || !matches!(
                        key.as_str(),
                        "fade"
                            | "revealMotion"
                            | "hintMotion"
                            | "settingsReveal"
                            | "settingsFade"
                            | "clipboardFade"
                            | "launcherFade"
                            | "menuReveal"
                            | "menuFade"
                            | "keyboardReveal"
                            | "keyboardFade"
                            | "bannerFade"
                            | "bannerShift"
                            | "bannerSwipe"
                            | "islandMotion"
                            | "islandResize"
                            | "islandFade"
                            | "captionMotion"
                            | "captionFade"
                            | "musicMotion"
                            | "musicReveal"
                            | "lyricsMotion"
                            | "lyricsZoom"
                            | "calendarMotion"
                            | "wallpaperMotion"
                            | "overviewMotion"
                            | "wallpaperStrip"
                            | "editorMotion"
                    )
            })
            || !(100..=1500).contains(&self.hover_ms)
            || !(90..=260).contains(&self.task_width)
            || !(2..=20).contains(&self.banner_seconds)
            || !matches!(
                self.desktop_effect.as_str(),
                "" | "snow" | "rain" | "sakura" | "fireflies"
            )
            || self.wall_layers.len() > 32
            || self.wall_layers.iter().any(|(file, token)| {
                (file != "*" && !std::path::Path::new(file).is_absolute())
                    || file.len() > 4096
                    || file.chars().any(char::is_control)
                    || token.len() != 64
                    || !token
                        .bytes()
                        .all(|b| b.is_ascii_hexdigit() && !b.is_ascii_uppercase())
            })
            || !matches!(self.rotation_minutes, 0 | 5..=1440)
            || self.rotation_minutes != 0 && self.rotation_folder.is_empty()
            || [&self.gallery_folder, &self.rotation_folder]
                .iter()
                .any(|folder| {
                    folder.len() > 4096
                        || folder.chars().any(char::is_control)
                        || !folder.is_empty() && !std::path::Path::new(folder).is_absolute()
                })
        {
            return Err(Error::new("invalid_value", tr::INVALID_APPEARANCE));
        }
        Ok(())
    }
    pub fn patch(&self, patch: Value) -> Result<Self> {
        let invalid = |e| Error::new("invalid_value", e);
        let mut current = serde_json::to_value(self).map_err(invalid)?;
        let entries = patch
            .as_object()
            .ok_or_else(|| Error::new("invalid_value", "Expected preferences object"))?;
        for (k, v) in entries {
            if k == "naomi_3d" && !v.is_object() {
                return Err(Error::new("invalid_value", tr::INVALID_NAOMI_3D));
            }
            if k == "recording" && !v.is_object() {
                return Err(Error::new("invalid_value", tr::INVALID_RECORDING_OPTIONS));
            }
            if matches!(
                k.as_str(),
                "integrations"
                    | "magnifier"
                    | "privacy"
                    | "island"
                    | "osd"
                    | "switcher"
                    | "ai"
                    | "naomi_chat"
                    | "naomi_3d"
                    | "recording"
            ) && let Some(options) = v.as_object()
            {
                for (key, value) in options {
                    current[k][key] = value.clone();
                }
            } else {
                current[k] = v.clone();
            }
        }
        if let Some(ai) = entries.get("ai")
            && ai.get("thinking").is_none()
            && (current["ai"]["model"] != self.ai.model
                || current["ai"]["base_url"] != self.ai.base_url)
        {
            current["ai"]["thinking"] = Value::String("auto".into());
        }
        // A manual colour selection takes effect in the same transaction.
        for (color, mode) in [("accent", "auto_accent"), ("tint", "auto_tint")] {
            if entries.contains_key(color) && !entries.contains_key(mode) {
                current[mode] = Value::Bool(false);
            }
        }
        let next: Self = serde_json::from_value(current).map_err(invalid)?;
        next.validate()?;
        if next.gallery_folder != self.gallery_folder
            && !next.gallery_folder.is_empty()
            && !std::path::Path::new(&next.gallery_folder).is_dir()
        {
            return Err(Error::new("invalid_value", tr::PREFERENCES_GALLERY_DENIED));
        }
        if (next.rotation_minutes != self.rotation_minutes
            || next.rotation_folder != self.rotation_folder)
            && !next.rotation_folder.is_empty()
            && !std::path::Path::new(&next.rotation_folder).is_dir()
        {
            return Err(Error::new(
                "invalid_value",
                tr::PREFERENCES_WALLPAPER_DENIED,
            ));
        }
        Ok(next)
    }
}

impl Widget {
    fn valid_style(&self, color: impl Fn(&str) -> bool) -> bool {
        let graph = matches!(self.kind.as_str(), "graph" | "network");
        let player = matches!(self.kind.as_str(), "music" | "scene");
        let spectrum = matches!(self.kind.as_str(), "visualizer" | "scene");
        let text = matches!(
            self.kind.as_str(),
            "clock" | "calendar" | "weather" | "music" | "note"
        );
        self.content_align
            .as_deref()
            .is_none_or(|v| text && matches!(v, "left" | "center" | "right"))
            && self
                .widget_color
                .as_deref()
                .is_none_or(|c| c == "wall" || (player && c == "cover") || color(c))
            && self
                .plate_shape
                .as_deref()
                .is_none_or(|v| matches!(v, "square" | "round" | "line"))
            && self
                .plate_tone
                .as_deref()
                .is_none_or(|v| matches!(v, "glass" | "solid" | "tint" | "clear"))
            && self
                .plate_shadow
                .as_deref()
                .is_none_or(|v| matches!(v, "hard" | "soft" | "none"))
            && self
                .graph_style
                .as_deref()
                .is_none_or(|v| graph && matches!(v, "bars" | "line" | "blocks" | "wave" | "dots"))
            && self
                .graph_animation
                .as_deref()
                .is_none_or(|v| graph && matches!(v, "scroll" | "rise" | "flicker" | "none"))
            && self
                .cover
                .as_deref()
                .is_none_or(|v| player && matches!(v, "sharp" | "disc" | "cubes" | "vinyl"))
            && self
                .spectrum_color
                .as_deref()
                .is_none_or(|v| spectrum && matches!(v, "theme" | "cover" | "hue" | "mono"))
    }

    fn valid_geometry(&self) -> bool {
        if let Some(face) = &self.face {
            let kind = match face {
                WidgetFace::Cpu
                | WidgetFace::Gpu
                | WidgetFace::Ram
                | WidgetFace::Swap
                | WidgetFace::Temp => "graph",
                WidgetFace::Forecast => "weather",
                WidgetFace::Month => "calendar",
                WidgetFace::Vinyl | WidgetFace::Poster | WidgetFace::Strip => "music",
                WidgetFace::Stage
                | WidgetFace::Turntable
                | WidgetFace::Lyrics
                | WidgetFace::City => "scene",
                WidgetFace::Analog
                | WidgetFace::Digits
                | WidgetFace::Day
                | WidgetFace::Outline
                | WidgetFace::Stack
                | WidgetFace::Arc => "clock",
            };
            if self.kind != kind {
                return false;
            }
        }
        if matches!(self.kind.as_str(), "scene" | "visualizer") {
            let scene = self.kind == "scene";
            let min_width = if scene { 320 } else { 180 };
            return (!scene || self.full_width.is_none())
                && (min_width..=16384).contains(&self.width)
                && (112..=16384).contains(&self.height)
                && self.gain.unwrap_or(100) <= 300
                && self.smoothing.unwrap_or(50) <= 100
                && (-180..=180).contains(&self.angle.unwrap_or_default());
        }
        (180..=720).contains(&self.width)
            && (112..=600).contains(&self.height)
            && self.visualizer_style.is_none()
            && self.full_width.is_none()
            && self.gain.is_none()
            && self.smoothing.is_none()
            && self.angle.is_none()
            && self.gradient.is_none()
            && self.idle_wave.is_none()
    }
}

#[test]
fn calendar_account() {
    let prefs = Preferences::default();
    let patch = |url: &str| serde_json::json!({"calendar":{"url":url,"user":"me"}});
    for url in [
        "http://host",
        "https://u:p@host/",
        "https:///home",
        "https://host/?token=x",
    ] {
        assert!(prefs.patch(patch(url)).is_err());
    }
    let mut credentials = patch("https://host/");
    credentials["calendar"]["password"] = serde_json::json!("reject");
    assert!(prefs.patch(credentials).is_err());
    let saved = prefs.patch(patch("https://host/home/")).unwrap();
    assert_eq!(
        saved.patch(serde_json::json!({"calendar":null})).unwrap(),
        prefs
    );
}

#[test]
fn vinyl_face_only_for_music() {
    let mut widget: Widget = serde_json::from_value(serde_json::json!({
        "kind":"music", "face":"vinyl", "width":310, "height":158,
        "x":0, "y":0, "opacity":70, "text":""
    }))
    .unwrap();
    assert!(widget.valid_geometry());
    assert_eq!(serde_json::to_value(&widget).unwrap()["face"], "vinyl");
    widget.kind = "clock".into();
    assert!(!widget.valid_geometry());
}

#[test]
fn digital_clock_faces() {
    for face in ["digits", "day", "outline"] {
        let mut widget: Widget = serde_json::from_value(serde_json::json!({
            "kind":"clock","face":face,"x":0,"y":0,"width":260,
            "height":158,"opacity":70,"text":""
        }))
        .unwrap();
        assert!(widget.valid_geometry());
        assert_eq!(serde_json::to_value(&widget).unwrap()["face"], face);
        widget.kind = "calendar".into();
        assert!(!widget.valid_geometry());
    }
}
