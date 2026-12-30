use crate::config::{Error, Result, Store, absolute, config_path};
use crate::{
    compositor, game,
    launcher::{self, App, History},
    night_light, niri,
    umbriel::magnifier,
};
use serde::Deserialize;
use serde_json::{Value, json};
use std::{
    collections::HashMap,
    fs::{self, File, Permissions},
    io::{self, BufRead, BufReader, Read, Write},
    net::Shutdown,
    os::unix::{
        fs::{FileTypeExt, PermissionsExt},
        net::{UnixListener, UnixStream},
    },
    path::PathBuf,
    sync::{Arc, Mutex},
    thread,
    time::{Duration, Instant},
};

mod handover;
mod shutdown;
pub use handover::Transfer;
// Increment when the UI requires new Core or CLI capabilities.
pub const UI_API: u32 = 38;
pub const REVISION: Option<&str> = option_env!("HOSHIRA_BUILD_REVISION");

const LIMIT: u64 = 65536;
const MAX_CLIENTS: usize = 32;

#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "snake_case", deny_unknown_fields)]
enum Command {
    Catalog {
        reset: bool,
        apps: Vec<App>,
    },
    Search {
        query: String,
        seq: u32,
        #[serde(default)]
        recent: bool,
    },
    Launched {
        app: String,
    },
    History {},
    ClearHistory {},
    ForgetLaunch {
        app: String,
    },
    Notifications {},
    Notify {
        key: String,
        #[serde(default)]
        icon: String,
        app: String,
        summary: String,
        body: String,
    },
    DismissNotification {
        key: String,
    },
    DismissNotifications {
        keys: Vec<String>,
    },
    ReadNotifications {},
    ClearNotifications {},
    Get {},
    Magnifier {
        action: magnifier::Action,
    },
    NightLight {
        action: night_light::Action,
    },
    Set {
        key: String,
        value: Value,
    },
    Watch {
        #[serde(default)]
        desktop: bool,
        #[serde(default)]
        launcher: bool,
        #[serde(default)]
        notifications: bool,
        #[serde(default)]
        progress: bool,
    },
    ProgressSet {
        id: String,
        title: Option<String>,
        detail: Option<String>,
        percent: Option<u8>,
    },
    ProgressFinish {
        id: String,
        detail: Option<String>,
    },
    ProgressRemove {
        id: String,
    },
    ProgressList {},
    ActivityGet {},
    ActivityClear {},
    ActivityState {
        active: bool,
        offset: i32,
    },
    Desktop {},
    Performance {},
    PowerMonitors {
        on: bool,
    },
    SwitchLayout {
        index: u8,
    },
    Focus {
        kind: niri::Target,
        id: String,
    },
    Doctor {},
}

pub fn failure(error: Error) -> Value {
    json!({"v":1, "ok":false, "error":error})
}

fn socket_path() -> Result<PathBuf> {
    let dir = absolute("XDG_RUNTIME_DIR")
        .ok_or_else(|| Error::new("environment", "Absolute XDG_RUNTIME_DIR required"))?;
    if fs::metadata(&dir)?.permissions().mode() & 0o077 != 0 {
        return Err(Error::new("environment", "XDG_RUNTIME_DIR must be private"));
    }
    Ok(dir.join("hoshira.sock"))
}

fn send(mut stream: &UnixStream, value: &Value) -> io::Result<()> {
    stream.write_all(format!("{value}\n").as_bytes())
}

fn receive(reader: &mut impl BufRead, limit: u64) -> Result<Option<Value>> {
    let mut frame = Vec::new();
    if reader.take(limit).read_until(b'\n', &mut frame)? == 0 {
        return Ok(None);
    }
    if frame.last() != Some(&b'\n') {
        return Err(Error::new(
            "invalid_frame",
            format!("Expected LF within {limit} bytes"),
        ));
    }
    serde_json::from_slice(&frame)
        .map(Some)
        .map_err(|e| Error::new("invalid_json", e))
}

pub fn call(request: Value) -> Result<Value> {
    if request.to_string().len() >= LIMIT as usize {
        return Err(Error::new("invalid_frame", "Request exceeds frame limit"));
    }
    let path = socket_path()?;
    let stream = UnixStream::connect(&path)
        .map_err(|e| Error::new("unavailable", format!("{}: {e}", path.display())))?;
    stream.set_read_timeout(Some(Duration::from_secs(3)))?;
    stream.set_write_timeout(Some(Duration::from_secs(3)))?;
    send(&stream, &request)?;
    let reply = receive(&mut BufReader::new(stream), 8 * 1024 * 1024)?
        .ok_or_else(|| Error::new("disconnected", "No response"))?;
    if reply["v"] != 1 || !reply["ok"].is_boolean() {
        return Err(Error::new("protocol", "Invalid response"));
    }
    Ok(reply)
}

struct Watcher {
    progress: bool,
    notifications: bool,
    stream: UnixStream,
    launcher: bool,
    desktop: bool,
}
struct Core {
    capabilities: Value,
    executable: PathBuf,
    performance: Arc<Mutex<crate::performance::History>>,
    notices: Vec<Value>,
    unread_count: usize,
    history: Option<Arc<History>>,
    activity: crate::activity::Activity,
    progress: crate::progress::Tasks,
    desktop: Value,
    game: game::Session,
    magnifier: Value,
    night: night_light::Session,
    night_wake: std::sync::mpsc::SyncSender<()>,
    store: Store,
    timer: std::sync::mpsc::SyncSender<()>,
    watchers: HashMap<usize, Watcher>,
}

impl Core {
    fn notice_event(&mut self) {
        self.broadcast(
            json!({"v":1,"ok":true,"event":"notifications","notifications":self.notices,
            "unread":self.unread_count>0,"unread_count":self.unread_count}),
            false,
        );
    }

    fn dismiss(&mut self, keys: &[String]) -> Result<bool> {
        if keys.len() > 50 || keys.iter().any(|key| key.is_empty() || key.len() > 128) {
            return Err(Error::new("invalid_value", "Invalid notification keys"));
        }
        let keep = |item: &Value| !keys.iter().any(|key| item["key"] == key.as_str());
        let before = self.notices.len();
        self.unread_count = self.notices[..self.unread_count]
            .iter()
            .filter(|n| keep(n))
            .count();
        self.notices.retain(keep);
        Ok(before != self.notices.len())
    }

    fn expire(&mut self, now: u64) -> Option<Duration> {
        let ttl = u64::from(self.store.current.preferences.retention_minutes) * 60000;
        if ttl == 0 {
            return None;
        }
        let mut removed = false;
        while let Some(last) = self.notices.last() {
            if last["received_ms"].as_u64()?.saturating_add(ttl) > now {
                break;
            }
            self.notices.pop();
            removed = true;
        }
        if removed {
            self.unread_count = self.unread_count.min(self.notices.len());
            self.notice_event();
        }
        let oldest = self.notices.last()?["received_ms"].as_u64()?;
        Some(Duration::from_millis(
            oldest.saturating_add(ttl).saturating_sub(now).min(ttl),
        ))
    }

    fn progress_event(&mut self) {
        self.broadcast(
            json!({"v":1,"ok":true,"event":"progress","progress":self.progress.snapshot()}),
            false,
        );
    }

    fn expire_progress(&mut self, now: Instant) {
        if self.progress.expire(now) {
            self.progress_event();
        }
    }

    fn refresh_game(&mut self) {
        let before = self.game.deadline();
        self.game.refresh(
            &self.desktop,
            &self.store.current.preferences,
            std::time::Instant::now(),
        );
        if self.game.deadline() != before {
            let _ = self.timer.try_send(());
        }
    }

    fn broadcast(&mut self, mut event: Value, desktop: bool) {
        if matches!(event["event"].as_str(), Some("changed" | "night_light")) {
            event["night_light"] = json!(self.night.status);
        }
        if desktop || event["event"] == "changed" {
            self.game
                .describe(self.store.current.preferences.game_mode, &mut event);
        }
        let frame = format!("{event}\n");
        self.watchers.retain(|_, peer| {
            if (event["event"] == "progress" && !peer.progress)
                || (event["event"] == "usage" && !peer.launcher)
                || (event["event"] == "notifications" && !peer.notifications)
                || ((desktop || event["event"] == "night_light" || event["event"] == "magnifier")
                    && !peer.desktop)
                || peer.stream.write_all(frame.as_bytes()).is_ok()
            {
                return true;
            }
            let _ = peer.stream.shutdown(Shutdown::Both);
            false
        });
    }

    fn handle(&mut self, id: usize, stream: &UnixStream, command: Command) -> Result<Value> {
        let mut reply = json!({"v":1,"ok":true});
        match command {
            Command::Catalog { .. } | Command::Search { .. } => unreachable!(),
            Command::ProgressSet { .. }
            | Command::ProgressFinish { .. }
            | Command::ProgressRemove { .. }
            | Command::ProgressList {} => {
                let now = Instant::now();
                self.expire_progress(now);
                let previous = self.progress.deadline();
                let changed = match command {
                    Command::ProgressList {} => {
                        reply["progress"] = json!(self.progress.snapshot());
                        return Ok(reply);
                    }
                    Command::ProgressSet {
                        id,
                        title,
                        detail,
                        percent,
                    } => self.progress.set(id, title, percent, detail, now)?,
                    Command::ProgressFinish { id, detail } => {
                        self.progress.set(id, None, Some(100), detail, now)?
                    }
                    Command::ProgressRemove { id } => self.progress.remove(&id)?,
                    _ => unreachable!(),
                };
                // A later deadline can reuse the pending wakeup. A heartbeat need not
                // wake the worker or refresh the display when nothing visible changed.
                if let Some(next) = self.progress.deadline()
                    && previous.is_none_or(|end| next < end)
                {
                    let _ = self.timer.try_send(());
                }
                if changed {
                    self.progress_event();
                }
                reply["changed"] = json!(changed);
                return Ok(reply);
            }
            Command::ActivityGet {} => return self.activity.get(&self.desktop),
            Command::ActivityClear {} => self.activity.clear(&self.desktop)?,
            Command::ActivityState { active, offset } => {
                if self.store.current.preferences.activity_tracking
                    && self.watchers.contains_key(&id)
                {
                    self.activity.sync(id, active, offset, &self.desktop)?;
                }
            }
            Command::History {} => return Ok(json!({"v":1,"ok":true,"history":History::load()?})),
            Command::Launched { .. } | Command::ClearHistory {} | Command::ForgetLaunch { .. } => {
                if matches!(command, Command::Launched { .. })
                    && !self.store.current.preferences.record_launches
                {
                    return Ok(reply);
                }
                let updated = match command {
                    Command::Launched { app } => History::update(Some(app), false),
                    Command::ForgetLaunch { app } => History::update(Some(app), true),
                    _ => History::update(None, false),
                }?;
                self.history = Some(Arc::new(updated));
                self.broadcast(json!({"v":1,"ok":true,"event":"usage"}), false);
                return Ok(reply);
            }
            Command::Notifications {}
            | Command::Notify { .. }
            | Command::DismissNotification { .. }
            | Command::DismissNotifications { .. }
            | Command::ReadNotifications {}
            | Command::ClearNotifications {} => {
                let update = !matches!(command, Command::Notifications {});
                match command {
                    Command::Notify {
                        key,
                        icon,
                        app,
                        summary,
                        body,
                    } => {
                        if key.is_empty() || key.len() > 128 {
                            return Err(Error::new("invalid_value", "Invalid notification key"));
                        }
                        if self
                            .store
                            .current
                            .preferences
                            .notice_rules
                            .get(&app)
                            .is_some_and(|r| !r.history)
                        {
                            return Ok(reply);
                        }
                        // Retain a theme name, never a path or a temporary image provider URL.
                        let icon = if icon.len() <= 256
                            && icon
                                .chars()
                                .all(|c| c.is_alphanumeric() || "._-+".contains(c))
                        {
                            icon
                        } else {
                            String::new()
                        };
                        // Unread entries always form the newest prefix of the list.
                        let replacing_unread = self.notices[..self.unread_count]
                            .iter()
                            .any(|n| n["key"] == key);
                        self.notices.retain(|n| n["key"] != key);
                        self.notices.insert(
                            0,
                            json!({"key":key,"app":app,"icon":icon,"summary":summary,"body":body,"received_ms":std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap_or_default().as_millis()}),
                        );
                        self.notices.truncate(50);
                        if !replacing_unread {
                            self.unread_count = (self.unread_count + 1).min(self.notices.len());
                        }
                    }
                    Command::DismissNotification { key } => {
                        if !self.dismiss(&[key])? {
                            return Ok(reply);
                        }
                    }
                    Command::DismissNotifications { keys } => {
                        if !self.dismiss(&keys)? {
                            return Ok(reply);
                        }
                    }
                    Command::ReadNotifications {} => self.unread_count = 0,
                    Command::ClearNotifications {} => {
                        self.notices.clear();
                        self.unread_count = 0;
                    }
                    _ => (),
                }
                if update {
                    self.notice_event();
                    if self.store.current.preferences.retention_minutes != 0 {
                        let _ = self.timer.try_send(());
                    }
                } else {
                    reply["notifications"] = json!(self.notices);
                    reply["unread"] = json!(self.unread_count > 0);
                    reply["unread_count"] = json!(self.unread_count);
                }
                return Ok(reply);
            }
            Command::Get {} => (),
            Command::NightLight { action } => {
                let prefs = &self.store.current.preferences;
                if action == night_light::Action::Toggle
                    && prefs.night_mode != night_light::Mode::Schedule
                {
                    let mode = if prefs.night_mode == night_light::Mode::On {
                        "off"
                    } else {
                        "on"
                    };
                    return self.handle(
                        id,
                        stream,
                        Command::Set {
                            key: "preferences".into(),
                            value: json!({"night_mode":mode}),
                        },
                    );
                }
                let before = self.night.status.clone();
                self.night.refresh(prefs, Some(action));
                if before != self.night.status {
                    let _ = self.night_wake.try_send(());
                    self.broadcast(json!({"v":1,"ok":true,"event":"night_light"}), false);
                }
                reply["night_light"] = json!(self.night.status);
                return Ok(reply);
            }
            Command::Performance {} => {
                reply["performance"] = self.performance.lock().unwrap().snapshot();
                return Ok(reply);
            }
            Command::Desktop {} => {
                reply["compositor"] = json!(compositor::name());
                reply["desktop"] = self.desktop.clone();
            }
            Command::Magnifier { .. }
            | Command::PowerMonitors { .. }
            | Command::SwitchLayout { .. }
            | Command::Focus { .. } => {
                unreachable!("handled outside the state lock")
            }
            Command::Watch {
                progress,
                desktop,
                launcher,
                notifications,
            } => {
                if progress {
                    self.expire_progress(Instant::now());
                    reply["progress"] = json!(self.progress.snapshot());
                }
                self.watchers.insert(
                    id,
                    Watcher {
                        progress,
                        stream: stream.try_clone()?,
                        desktop,
                        launcher,
                        notifications,
                    },
                );
                if notifications {
                    reply["notifications"] = json!(self.notices);
                    reply["unread"] = json!(self.unread_count > 0);
                    reply["unread_count"] = json!(self.unread_count);
                    reply["executable"] = json!(self.executable);
                }
                if desktop {
                    reply["desktop"] = self.desktop.clone();
                }
                reply["ui_api"] = json!(UI_API);
                reply["revision"] = json!(REVISION);
                reply["capabilities"] = self.capabilities.clone();
                reply["compositor"] = json!(compositor::name());
                reply["notice_icons"] = json!(true);
                reply["performance_supported"] = json!(true);
                reply["event"] = json!("snapshot");
            }
            Command::Set { key, mut value } => {
                let previous = self.store.current.preferences.clone();
                // Enabling auto also discovers already running games in the same commit.
                if key == "preferences"
                    && previous.game_mode != game::Mode::Auto
                    && value["game_mode"] == "auto"
                    && value.get("game_apps").is_none()
                    && let Some(rules) =
                        game::discovered(&Value::Null, &self.desktop, &previous.game_apps)
                {
                    value["game_apps"] = json!(rules);
                }
                let changed = self.store.set(&key, value)?;
                let prefs = &self.store.current.preferences;
                if changed && self.night.configure(prefs, &previous) {
                    let _ = self.night_wake.try_send(());
                }
                if previous.activity_tracking && !prefs.activity_tracking {
                    self.activity.stop(None);
                }
                if !compositor::umbriel() && prefs.auto_width != previous.auto_width {
                    niri::set_auto_width(prefs.auto_width);
                }
                if prefs.retention_minutes != previous.retention_minutes
                    || prefs.rotation_minutes != previous.rotation_minutes
                    || prefs.rotation_folder != previous.rotation_folder
                    || (changed && key == "wallpapers")
                {
                    let _ = self.timer.try_send(());
                }
                reply["changed"] = json!(changed);
                if changed {
                    if prefs.game_mode != previous.game_mode
                        || prefs.game_apps != previous.game_apps
                    {
                        self.refresh_game();
                    }
                    let event =
                        json!({"v":1,"ok":true,"event":"changed","config":self.store.current});
                    self.broadcast(event, false);
                }
            }
            Command::Doctor {} => {
                reply["core"] = json!({"version":env!("CARGO_PKG_VERSION"),"ui_api":UI_API,"pid":std::process::id(),
                    "revision":REVISION,"capabilities":self.capabilities,
                    "wayland":std::env::var("WAYLAND_DISPLAY").ok(),
                    "config_path":self.store.path,"socket":socket_path()?,"startup":self.store.startup,
                    "watchers":self.watchers.len(),"compositor":compositor::name(),
                    "desktop_connected":!self.desktop.is_null(),
                    "niri":!compositor::umbriel() && !self.desktop.is_null()});
            }
        }
        self.game
            .describe(self.store.current.preferences.game_mode, &mut reply);
        reply["night_light"] = json!(self.night.status);
        reply["magnifier"] = self.magnifier.clone();
        reply["config"] = json!(self.store.current);
        Ok(reply)
    }
}

fn serve(core: Arc<Mutex<Core>>, id: usize, stream: UnixStream, lens: &Mutex<magnifier::Session>) {
    let mut reader = BufReader::new(&stream);
    let mut catalog: Vec<App> = Vec::new();
    loop {
        let mut request = match receive(&mut reader, LIMIT) {
            Ok(Some(request)) => request,
            Ok(None) => break,
            Err(error) => {
                let _guard = core.lock().unwrap();
                let _ = send(&stream, &failure(error));
                break;
            }
        };
        let command = if request.get("v") == Some(&json!(1)) {
            request.as_object_mut().unwrap().remove("v");
            serde_json::from_value(request).map_err(|e| Error::new("invalid_request", e))
        } else {
            Err(Error::new("protocol", "Expected v=1"))
        };
        // Wait for the compositor outside the state lock. Serialize the reply with broadcasts.
        let mut state;
        let reply = match command {
            Ok(Command::Catalog { reset, mut apps }) => {
                if reset {
                    catalog.clear()
                }
                for app in &mut apps {
                    app.normalize()
                }
                state = core.lock().unwrap();
                if catalog.len() + apps.len() > 8192 {
                    Err(Error::new("invalid_value", "Catalog too large"))
                } else {
                    catalog.extend(apps);
                    Ok(json!({"v":1,"ok":true}))
                }
            }
            Ok(Command::Search { query, seq, recent }) => {
                let history = core.lock().unwrap().history.clone();
                let rows = launcher::search(
                    &catalog,
                    &query,
                    history.as_deref().unwrap_or(&History::default()),
                    recent,
                );
                let result = json!({
                    "v":1,"ok":true,"seq":seq,"rows":rows,"history_available":history.is_some()
                });
                state = core.lock().unwrap();
                Ok(result)
            }
            Ok(Command::Magnifier { action }) if compositor::umbriel() => {
                // Сериализуем только команды лупы. Пока Umbriel компилирует
                // шейдер, другие клиенты продолжают получать состояние Core.
                let mut session = lens.lock().unwrap();
                let (options, exe) = {
                    let state = core.lock().unwrap();
                    (
                        state.store.current.preferences.magnifier,
                        state.executable.clone(),
                    )
                };
                let result = if shutdown::stopping() {
                    Err(Error::new("unavailable", "Ядро завершается"))
                } else {
                    session.run(action, options, &exe)
                };
                state = core.lock().unwrap();
                let status = session.status(result.as_ref().err());
                if status != state.magnifier {
                    state.magnifier = status.clone();
                    state.broadcast(
                        json!({"v":1,"ok":true,"event":"magnifier","magnifier":status}),
                        false,
                    );
                }
                result.map(|()| json!({"v":1,"ok":true,"magnifier":status}))
            }
            Ok(Command::Magnifier { .. }) => {
                state = core.lock().unwrap();
                Err(Error::new("unsupported", "Для этой команды нужен Umbriel"))
            }
            Ok(Command::PowerMonitors { on }) => {
                let result = compositor::power(on);
                state = core.lock().unwrap();
                Ok(match result {
                    Ok(()) => json!({"v":1,"ok":true,"monitors_on":on}),
                    Err(error) => json!({"v":1,"ok":false,"monitors_on":null,"error":error}),
                })
            }
            Ok(Command::SwitchLayout { index }) => {
                let valid = core.lock().unwrap().desktop["keyboard_layouts"]
                    .get(index as usize)
                    .is_some();
                let result = if valid {
                    compositor::switch_layout(index)
                } else {
                    Err(Error::new("invalid_value", "Unknown keyboard layout"))
                };
                state = core.lock().unwrap();
                result.map(|()| json!({"v":1,"ok":true}))
            }
            Ok(Command::Focus { kind, id }) => {
                let result = compositor::focus(kind, &id);
                state = core.lock().unwrap();
                result.map(|()| json!({"v":1,"ok":true}))
            }
            other => {
                state = core.lock().unwrap();
                other.and_then(|command| state.handle(id, &stream, command))
            }
        }
        .unwrap_or_else(failure);
        if send(&stream, &reply).is_err() {
            break;
        }
        drop(state);
    }
    let mut state = core.lock().unwrap();
    state.watchers.remove(&id);
    state.activity.stop(Some(id));
}

pub fn run() -> Result<()> {
    // Linux appends " (deleted)" to /proc/self/exe after an atomic CLI upgrade.
    // A reconnecting UI needs the installation path captured before that rename.
    let executable = std::env::current_exe()?;
    let path = socket_path()?;
    let lock = File::options()
        .write(true)
        .create(true)
        .truncate(false)
        .open(path.with_extension("lock"))?;
    lock.try_lock().map_err(|e| Error::new("locked", e))?;
    if fs::symlink_metadata(&path).is_ok_and(|m| m.file_type().is_socket()) {
        fs::remove_file(&path)?;
    }
    let store = Store::load(config_path()?)?;
    let auto_width = store.current.preferences.auto_width;
    let saved = handover::take(&path);
    let listener = UnixListener::bind(&path)?;
    fs::set_permissions(&path, Permissions::from_mode(0o600))?;
    let (timer, wake) = std::sync::mpsc::sync_channel(1);
    let (night_wake, night_rx) = std::sync::mpsc::sync_channel(1);
    let mut night = night_light::Session::default();
    night.refresh(&store.current.preferences, None);
    let mut session = magnifier::Session::new(path.parent().unwrap());
    let cleanup = if compositor::umbriel() {
        session.clear().err()
    } else {
        None
    };
    let magnifier = session.status(cleanup.as_ref());
    let lens = Arc::new(Mutex::new(session));
    let core = Arc::new(Mutex::new(Core {
        capabilities: Value::Null,
        magnifier,
        night,
        night_wake,
        executable,
        performance: crate::performance::History::start(saved.performance)?,
        store,
        timer,
        notices: saved.notifications,
        unread_count: saved.unread_count,
        history: History::load().ok().map(Arc::new),
        activity: Default::default(),
        progress: Default::default(),
        desktop: Value::Null,
        game: game::Session::default(),
        watchers: HashMap::new(),
    }));
    core.lock().unwrap().expire(
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap_or_default()
            .as_millis() as u64,
    );
    let shared = core.clone();
    let mut connected = false;
    compositor::subscribe(auto_width, move |desktop| {
        let changed = connected == desktop.is_null();
        connected = !desktop.is_null();
        let features = (changed && connected).then(compositor::capabilities);
        let mut state = shared.lock().unwrap();
        if changed {
            state.capabilities = features.unwrap_or(Value::Null);
        }
        if state.desktop != desktop {
            let prefs = &state.store.current.preferences;
            let rules = if prefs.game_mode == game::Mode::Auto {
                game::discovered(&state.desktop, &desktop, &prefs.game_apps)
            } else {
                None
            };
            state.activity.focus(&desktop);
            state.desktop = desktop;
            state.refresh_game();
            if let Some(rules) = rules {
                match state.store.set("preferences", json!({"game_apps":rules})) {
                    Ok(true) => {
                        let changed =
                            json!({"v":1,"ok":true,"event":"changed","config":state.store.current});
                        state.broadcast(changed, false);
                    }
                    Err(error) => eprintln!("Hoshira: game list not saved ({})", error.code),
                    Ok(false) => {}
                }
            }
            let mut event = json!({"v":1,"ok":true,"event":"desktop","desktop":state.desktop});
            if changed {
                event["capabilities"] = state.capabilities.clone();
            }
            state.broadcast(event, true);
        }
    })?;
    let worker = core.clone();
    thread::Builder::new()
        .name("deadlines".into())
        .spawn(move || deadlines(worker, wake))?;
    shutdown::install(&listener)?;
    let worker = core.clone();
    let night_thread = thread::Builder::new()
        .name("night-light".into())
        .spawn(move || night_worker(worker, night_rx))?;
    let owners = Arc::strong_count(&core);
    for (id, incoming) in listener.incoming().enumerate() {
        if shutdown::stopping() {
            break;
        }
        let stream = incoming?;
        stream.set_write_timeout(Some(Duration::from_millis(200)))?;
        let shared = core.clone();
        // Exclude the listener and optional compositor worker.
        if Arc::strong_count(&shared) > MAX_CLIENTS + owners {
            let _ = send(
                &stream,
                &failure(Error::new("busy", "Connection limit reached")),
            );
            continue;
        }
        let lens = lens.clone();
        thread::Builder::new().spawn(move || serve(shared, id, stream, &lens))?;
    }
    let _ = core.lock().unwrap().night_wake.try_send(());
    if compositor::umbriel()
        && let Err(e) = lens.lock().unwrap().clear()
    {
        eprintln!("Hoshira: не удалось закрыть лупу — {}", e.message);
    }
    let _ = night_thread.join();
    Ok(())
}

// Ни композитор, ни медленный монитор не должны задерживать другие запросы IPC.
fn night_worker(core: Arc<Mutex<Core>>, wake: std::sync::mpsc::Receiver<()>) {
    let mut driver = night_light::Driver::default();
    while !shutdown::stopping() {
        let (before, target) = {
            let mut state = core.lock().unwrap();
            let Core { night, store, .. } = &mut *state;
            let before = night.status.clone();
            night.refresh(&store.current.preferences, None);
            (before, night.target)
        };
        let result = driver.apply(target);
        let wait = {
            let mut state = core.lock().unwrap();
            if state.night.target != target {
                continue;
            }
            state.night.complete(result);
            if state.night.status != before {
                state.broadcast(json!({"v":1,"ok":true,"event":"night_light"}), false);
            }
            state
                .night
                .interval(state.store.current.preferences.night_mode)
        };
        if let Some(duration) = wait {
            if matches!(
                wake.recv_timeout(duration),
                Err(std::sync::mpsc::RecvTimeoutError::Disconnected)
            ) {
                return;
            }
        } else if wake.recv().is_err() {
            return;
        }
    }
    if let Err(e) = driver.apply(night_light::Target::Native) {
        eprintln!("Hoshira: не удалось снять ночной свет — {}", e.message);
    }
}

// Share a sleeping worker across rotation, expiry of notifications and tasks, and game grace periods.
fn deadlines(core: Arc<Mutex<Core>>, wake: std::sync::mpsc::Receiver<()>) {
    use std::time::{Instant, SystemTime, UNIX_EPOCH};
    let mut previous = None;
    let mut rotation = None;
    loop {
        let (prefs, current, expiry, progress_deadline, game_wait) = {
            let mut state = core.lock().unwrap();
            let expiry = state.expire(
                SystemTime::now()
                    .duration_since(UNIX_EPOCH)
                    .unwrap_or_default()
                    .as_millis() as u64,
            );
            let now = Instant::now();
            state.expire_progress(now);
            if state.game.expire(now) {
                state.broadcast(json!({"v":1,"ok":true,"event":"game"}), true);
            }
            let config = &state.store.current;
            (
                config.preferences.clone(),
                config.wallpapers.get("*").cloned(),
                expiry,
                state.progress.deadline(),
                state
                    .game
                    .deadline()
                    .map(|end| end.saturating_duration_since(now)),
            )
        };
        let key = (
            prefs.rotation_folder.clone(),
            prefs.rotation_minutes,
            current.clone(),
        );
        if previous.as_ref() != Some(&key) {
            previous = Some(key);
            rotation = (prefs.rotation_minutes > 0).then(|| {
                Instant::now() + Duration::from_secs(u64::from(prefs.rotation_minutes) * 60)
            });
        }
        let wait = rotation
            .map(|d| d.saturating_duration_since(Instant::now()))
            .into_iter()
            .chain(expiry)
            .chain(progress_deadline.map(|d| d.saturating_duration_since(Instant::now())))
            .chain(game_wait)
            .min();
        let Some(wait) = wait else {
            if wake.recv().is_err() {
                return;
            }
            continue;
        };
        match wake.recv_timeout(wait) {
            Ok(()) => continue,
            Err(std::sync::mpsc::RecvTimeoutError::Disconnected) => return,
            Err(std::sync::mpsc::RecvTimeoutError::Timeout) => {}
        }
        if !rotation.is_some_and(|d| d <= Instant::now()) {
            continue;
        }
        previous = None;
        let Some(next) = crate::wallpaper::next(&prefs.rotation_folder, current.as_ref()) else {
            continue;
        };
        let mut state = core.lock().unwrap();
        let config = &state.store.current;
        if prefs.rotation_folder != config.preferences.rotation_folder
            || prefs.rotation_minutes != config.preferences.rotation_minutes
            || config.wallpapers.get("*") != current.as_ref()
        {
            continue;
        }
        let mut paths = config.wallpapers.clone();
        paths.insert("*".into(), next);
        if matches!(state.store.set("wallpapers", json!(paths)), Ok(true)) {
            let event = json!({"v":1,"ok":true,"event":"changed","config":state.store.current});
            state.broadcast(event, false);
        }
    }
}
