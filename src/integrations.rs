//! Only explicitly enrolled applications are written. A journal records original,
//! last committed and pending contents so an interrupted run can be retried.
mod frame;
mod shell;
mod strata;
mod system;
mod terminal;
mod zed;
use crate::config::{self, Config, Error, Result};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    collections::BTreeMap,
    env,
    fs::{self, OpenOptions},
    io::Write,
    os::unix::fs::{DirBuilderExt, OpenOptionsExt, PermissionsExt},
    path::{Component, Path, PathBuf},
};
const APPS: [&str; 10] = [
    "system",
    "frame",
    "kitty",
    "fastfetch",
    "starship",
    "btop",
    "fish",
    "bat",
    "zed",
    "strata",
];

#[derive(Clone, Debug, Serialize, Deserialize, PartialEq)]
#[serde(default, deny_unknown_fields)]
pub struct Options {
    pub system: bool,
    pub frame: bool,
    pub kitty: bool,
    pub fastfetch: bool,
    pub starship: bool,
    pub btop: bool,
    pub fish: bool,
    pub bat: bool,
    pub zed: bool,
    pub strata: bool,

    pub logo: String,
    pub opacity: u8,
    pub cursor: String,
    pub cursor_size: u8,
    pub icons: String,
}
impl Default for Options {
    fn default() -> Self {
        Self {
            system: false,
            frame: false,
            kitty: false,
            fastfetch: false,
            starship: false,
            btop: false,
            fish: false,
            bat: false,
            zed: false,
            strata: false,

            logo: "hoshira".into(),
            opacity: 90,
            cursor: String::new(),
            cursor_size: 0,
            icons: String::new(),
        }
    }
}
impl Options {
    pub fn validate(&self) -> Result<()> {
        if !matches!(self.logo.as_str(), "hoshira" | "system" | "none")
            || !(40..=100).contains(&self.opacity)
            || !matches!(self.cursor_size, 0 | 16..=96)
            || [&self.cursor, &self.icons].iter().any(|s| {
                s.len() > 128
                    || s.starts_with('.')
                    || s.trim() != **s
                    || s.chars()
                        .any(|c| !c.is_alphanumeric() && !"-_. +".contains(c))
            })
        {
            return Err(Error::new(
                "invalid_value",
                "Проверьте параметры интеграций",
            ));
        }
        Ok(())
    }
}
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct Palette {
    pub light: bool,
    pub accent: String,
    pub secondary: String,
    pub background: String,
    pub foreground: String,
    pub muted: String,
    pub warning: String,
    pub ui: String,
    pub mono: String,
    pub size: u8,
    pub opacity: u8,
    pub logo: String,
    pub cursor: String,
    pub cursor_size: u8,
    pub icons: String,
}
fn palette(c: &Config, colors: Option<&str>) -> Result<Palette> {
    let prefs = &c.preferences;
    let o = &prefs.integrations;
    let mut light = prefs.theme == crate::preferences::Theme::Light;
    let [accent, secondary, background, foreground, muted, warning]: [String; 6] = match colors {
        Some(raw) => {
            #[derive(serde::Deserialize)]
            #[serde(untagged)]
            enum Input {
                Legacy([String; 6]),
                Resolved { colors: [String; 6], light: bool },
            }
            match serde_json::from_str(raw).map_err(|e| Error::new("invalid_value", e))? {
                Input::Legacy(list) => list,
                Input::Resolved {
                    colors,
                    light: resolved,
                } => {
                    if prefs.theme_mode != crate::preferences::ThemeMode::Manual {
                        light = resolved;
                    }
                    colors
                }
            }
        }
        None => [
            prefs.accent.clone(),
            "#9580cb".into(),
            if light { "#f5f6fa" } else { &prefs.tint }.into(),
            if light { "#161820" } else { "#f6f8ff" }.into(),
            "#8793a5".into(),
            if light { "#992e1d" } else { "#ffb59f" }.into(),
        ],
    };
    for s in [
        &accent,
        &secondary,
        &background,
        &foreground,
        &muted,
        &warning,
    ] {
        if s.len() != 7
            || !s.starts_with('#')
            || !s.as_bytes()[1..].iter().all(u8::is_ascii_hexdigit)
        {
            return Err(Error::new("invalid_value", "Нужны цвета #rrggbb"));
        }
    }
    Ok(Palette {
        light,
        accent,
        secondary,
        background,
        foreground,
        muted,
        warning,
        ui: c.fonts.ui.clone(),
        mono: c.fonts.mono.clone().unwrap_or_else(|| "monospace".into()),
        size: (prefs.text_size * 3 + 2) / 4,
        opacity: o.opacity,
        logo: o.logo.clone(),
        cursor: o.cursor.clone(),
        cursor_size: o.cursor_size,
        icons: o.icons.clone(),
    })
}

#[derive(Debug, Clone, Default, Deserialize, Serialize)]
struct Entry {
    original: Option<String>,
    applied: Option<String>,
    pending: Option<String>,
}
type Journal = BTreeMap<PathBuf, Entry>;

fn read(path: &Path) -> Result<Option<String>> {
    match path.symlink_metadata() {
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(None),
        Err(e) => Err(e.into()),
        Ok(m) if !m.is_file() || m.len() > 8 * 1024 * 1024 => Err(Error::new(
            "unsupported",
            format!("Нужен обычный файл до 8 МиБ: {}", path.display()),
        )),
        Ok(_) => Ok(Some(fs::read_to_string(path)?)),
    }
}
fn safe(config: &Path, path: &Path) -> Result<()> {
    let mut current = config.to_owned();
    for component in path
        .strip_prefix(config)
        .map_err(|_| Error::new("unsafe_path", "Вне каталога настроек"))?
        .components()
    {
        if !matches!(component, Component::Normal(_)) {
            return Err(Error::new("unsafe_path", "Недопустимый путь"));
        }
        current.push(component);
        if current.is_symlink() {
            return Err(Error::new(
                "unsafe_path",
                format!("Символическая ссылка: {}", current.display()),
            ));
        }
    }
    Ok(())
}
fn write(path: &Path, body: Option<&str>) -> Result<()> {
    let Some(body) = body else {
        if path.try_exists()? {
            fs::remove_file(path)?;
        }
        return Ok(());
    };
    let parent = path.parent().unwrap();
    fs::create_dir_all(parent)?;
    let tmp = parent.join(format!(".hoshira-{}.tmp", std::process::id()));
    let mut file = OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(&tmp)?;
    let result = (|| -> Result<()> {
        file.write_all(body.as_bytes())?;
        if let Ok(m) = path.metadata() {
            file.set_permissions(fs::Permissions::from_mode(m.permissions().mode() & 0o777))?;
        }
        file.sync_all()?;
        fs::rename(&tmp, path)?;
        Ok(())
    })();
    if result.is_err() {
        let _ = fs::remove_file(tmp);
    }
    result
}
fn save(path: &Path, j: &Journal) -> Result<()> {
    let body = serde_json::to_string(j).map_err(|e| Error::new("json", e))?;
    config::replace(path, body.as_bytes())
}
fn sync_app(
    app: &str,
    config: &Path,
    state: &Path,
    p: Option<&Palette>,
    preview: bool,
) -> Result<Vec<PathBuf>> {
    let dir = state.join(app);
    let manifest = dir.join("files.json");
    if p.is_none() && !manifest.try_exists()? {
        return Ok(vec![]);
    }
    let mut journal: Journal = match fs::read(&manifest) {
        Ok(body) => serde_json::from_slice(&body)
            .map_err(|_| Error::new("backup", "Повреждена резервная копия"))?,
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Journal::new(),
        Err(e) => return Err(e.into()),
    };
    // Strata persists unrelated preferences in the same file as its theme.
    if app == "strata" {
        let path = config.join("strata/settings.toml");
        safe(config, &path)?;
        if let Some(entry) = journal.get_mut(&path)
            && let (Some(last), Some(now)) = (&entry.applied, read(&path)?)
            && *last != now
            && entry.original.as_ref() != Some(&now)
            && entry.pending.as_ref() != Some(&now)
            && let Some(base) = strata::rebase(entry.original.as_deref().unwrap_or(""), last, &now)
        {
            entry.original = Some(base);
            entry.applied = Some(now);
        }
    }
    // Preset editors also change config.kdl (cursor) and cfg/layout.kdl (frame).
    let root = config.join("niri");
    let kdl = if app == "frame" {
        if crate::preset::root()? != root {
            return Err(Error::new(
                "unsupported",
                "Для рамки нужен стандартный каталог niri",
            ));
        }
        let path = root.join(frame::FILE);
        if journal.keys().any(|key| key != &path) {
            return Err(Error::new("backup", "Изменился путь к макету Niri"));
        }
        // Keep the exact base used for rendering through validation and commit.
        if journal.is_empty() && p.is_some() {
            safe(config, &path)?;
            let original = read(&path)?;
            journal.insert(
                path.clone(),
                Entry {
                    original: original.clone(),
                    applied: original,
                    pending: None,
                },
            );
        }
        path
    } else {
        root.join("config.kdl")
    };
    if matches!(app, "system" | "frame")
        && let Some(entry) = journal.get_mut(&kdl)
    {
        safe(config, &kdl)?;
        if let (Some(before), Some(last), Some(now)) =
            (&entry.original, &entry.applied, read(&kdl)?)
            && *last != now
            && *before != now
            && entry.pending.as_ref() != Some(&now)
            && let Some(base) = if app == "frame" {
                frame::rebase(before, last, &now)
            } else {
                system::rebase_cursor(before, last, &now)
            }
        {
            entry.original = Some(base);
            entry.applied = Some(now);
        }
    }
    let original = |path: &Path| -> Result<Option<String>> {
        safe(config, path)?;
        match journal.get(path) {
            Some(entry) => Ok(entry.original.clone()),
            None => read(path),
        }
    };
    let files = match p {
        None => vec![],
        Some(p) if app == "frame" => {
            let base =
                original(&kdl)?.ok_or_else(|| Error::new("missing", "Не найден cfg/layout.kdl"))?;
            let next = frame::plan(&root, &base, p)?;
            if preview {
                crate::preset::validate(&root, frame::FILE, &next)?;
            }
            vec![(kdl.clone(), next)]
        }
        Some(p) if app == "system" => system::plan(app, config, p, &original)?,
        Some(p) if app == "strata" => strata::plan(config, p, &original)?,
        Some(p) if app == "zed" => zed::plan(config, p, &original)?,
        Some(p) if matches!(app, "fish" | "bat") => shell::plan(app, config, p, &original)?,
        Some(p) => terminal::plan(app, config, p, &original)?,
    };
    let mut plan: BTreeMap<_, _> = files.into_iter().collect();
    for path in plan.keys() {
        safe(config, path)?;
        if !journal.contains_key(path) {
            let original = read(path)?;
            journal.insert(
                path.clone(),
                Entry {
                    original: original.clone(),
                    applied: original,
                    pending: None,
                },
            );
        }
    }
    let mut changes = Vec::new();
    for (path, entry) in &mut journal {
        safe(config, path)?;
        let current = read(path)?;
        let next = plan.remove(path).or_else(|| entry.original.clone());
        if current != entry.applied
            && current != entry.original
            && !(entry.pending.is_some() && current == entry.pending)
        {
            return Err(Error::new(
                "conflict",
                format!(
                    "Файл изменён вручную: {}. Восстановите согласованную версию перед повтором.",
                    path.display()
                ),
            ));
        }
        if current != next {
            changes.push((path.clone(), current));
        }
        entry.pending = next;
    }
    let paths = journal.keys().cloned().collect();
    if preview {
        return Ok(paths);
    }
    if app != "system"
        && p.is_some()
        && changes.is_empty()
        && journal.values().all(|entry| entry.pending == entry.applied)
    {
        return Ok(paths);
    }
    fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(&dir)?;
    save(&manifest, &journal)?;
    let mut completed = 0;
    let result = (|| -> Result<()> {
        for (path, old) in &changes {
            if &read(path)? != old {
                return Err(Error::new(
                    "conflict",
                    "Настройки изменены во время применения",
                ));
            }
            if app == "frame" {
                let (Some(old), Some(next)) = (old, &journal[path].pending) else {
                    return Err(Error::new("backup", "Нет исходного макета Niri"));
                };
                crate::preset::commit(&root, frame::FILE, old, next)?;
            } else {
                write(path, journal[path].pending.as_deref())?;
            }
            completed += 1;
        }
        if app == "system" {
            system::apply(p, &dir)?;
        }
        Ok(())
    })();
    if let Err(err) = result {
        for (path, old) in changes.iter().take(completed).rev() {
            if read(path).is_ok_and(|text| text == journal[path].pending) {
                write(path, old.as_deref())?;
            }
        }
        return Err(err);
    }
    if p.is_none() {
        fs::remove_file(&manifest)?;
    } else {
        for entry in journal.values_mut() {
            entry.applied = entry.pending.take();
        }
        save(&manifest, &journal)?;
    }
    if !matches!(app, "system" | "frame") && !changes.is_empty() {
        terminal::reload(app);
    }
    Ok(paths)
}
fn installed(app: &str) -> bool {
    let app = if app == "frame" { "niri" } else { app };
    app == "system"
        || (app == "zed" && installed("zeditor"))
        || env::split_paths(&env::var_os("PATH").unwrap_or_default()).any(|dir| {
            dir.is_absolute()
                && dir
                    .join(app)
                    .metadata()
                    .is_ok_and(|m| m.is_file() && m.permissions().mode() & 0o111 != 0)
        })
}
pub fn run(args: &[&str]) -> Result<Value> {
    // Откат из журнала тоже может писать KDL. Оставляем его для сеанса Niri.
    let skip = |app: &str| crate::compositor::umbriel() && matches!(app, "system" | "frame");
    if args == ["list"] {
        let mut info = system::discover();
        info["ok"] = json!(true);
        info["v"] = json!(1);
        info["installed"] = json!(
            APPS.map(|a| (a, !skip(a) && installed(a)))
                .into_iter()
                .collect::<BTreeMap<_, _>>()
        );
        return Ok(info);
    }
    let (preview, colors) = match args {
        ["preview", app, rest @ ..] if APPS.contains(app) && rest.len() <= 1 => {
            (Some(*app), rest.first().copied())
        }
        ["sync", rest @ ..] if rest.len() <= 1 => (None, rest.first().copied()),
        _ => {
            return Err(Error::new(
                "usage",
                "integrations list | preview APP | sync",
            ));
        }
    };
    if preview.is_some_and(skip) {
        return Err(Error::new(
            "unsupported",
            "Интеграция с KDL недоступна в Umbriel",
        ));
    }
    let config = config::config_path()?
        .parent()
        .unwrap()
        .parent()
        .unwrap()
        .to_owned();
    let state = config::absolute("XDG_STATE_HOME")
        .or_else(|| config::absolute("HOME").map(|p| p.join(".local/state")))
        .ok_or_else(|| Error::new("environment", "Нет HOME"))?
        .join("hoshira/integrations");
    let _lock = if preview.is_none() {
        fs::DirBuilder::new()
            .recursive(true)
            .mode(0o700)
            .create(&state)?;
        let lock = OpenOptions::new()
            .create(true)
            .truncate(false)
            .write(true)
            .mode(0o600)
            .open(state.join("lock"))?;
        lock.lock()?;
        Some(lock)
    } else {
        None
    };
    let reply = crate::ipc::call(json!({"v":1,"op":"get"}))?;
    let c: Config =
        serde_json::from_value(reply["config"].clone()).map_err(|e| Error::new("config", e))?;
    // CLI retries use the same resolved wallpaper colours as Quickshell.
    let cache = state.join("palette.json");
    let cached = fs::read_to_string(&cache).ok();
    let p = palette(&c, colors.or(cached.as_deref()))?;
    if preview.is_none()
        && let Some(raw) = colors
        && Some(raw) != cached.as_deref()
    {
        config::replace(&cache, raw.as_bytes())?;
    }
    if let Some(app) = preview {
        return Ok(json!({"ok":true,"v":1,"files":sync_app(app,&config,&state,Some(&p),true)?}));
    }
    let flags = json!(c.preferences.integrations);
    let mut issues = BTreeMap::new();
    for app in APPS {
        if skip(app) {
            continue;
        }
        let on = flags[app] == true;
        if on && !installed(app) {
            issues.insert(app, "Приложение не найдено".to_owned());
            continue;
        }
        if let Err(e) = sync_app(app, &config, &state, on.then_some(&p), false) {
            issues.insert(app, e.message);
        }
    }
    Ok(json!({"ok":issues.is_empty(),"v":1,"issues":issues}))
}
