//! Niri owns the desktop. Only compositor events may update this projection.
mod auto_width;
use crate::config::{Error, Result, absolute};
pub use auto_width::set_auto_width;
use serde::Deserialize;
use serde_json::{Value, json};
use std::{
    collections::HashMap,
    io::{BufRead, BufReader, Write},
    os::unix::net::UnixStream,
    path::Path,
    thread,
    time::Duration,
};

#[derive(Deserialize, Debug, PartialEq)]
struct Workspace {
    id: u64,
    idx: u32,
    name: Option<String>,
    output: Option<String>,
    is_active: bool,
    active_window_id: Option<u64>,
    is_focused: bool,
}

#[derive(Clone, Deserialize, Debug, PartialEq)]
struct Window {
    focus_timestamp: Option<FocusStamp>,
    #[serde(default)]
    layout: auto_width::Layout,
    is_floating: Option<bool>,
    #[serde(default)]
    is_sticky: bool,
    id: u64,
    workspace_id: Option<u64>,
    title: Option<String>,
    app_id: Option<String>,
    is_focused: bool,
}

#[derive(Clone, Copy, Deserialize, Debug, PartialEq, Eq, PartialOrd, Ord)]
struct FocusStamp {
    secs: u64,
    nanos: u32,
}

#[derive(Default, Deserialize)]
struct Keyboard {
    names: Vec<String>,
    current_idx: usize,
}

#[derive(Deserialize)]
struct Cast {
    session_id: Option<u64>,
    kind: Option<String>,
    stream_id: u64,
    is_active: bool,
    #[serde(default)]
    target: Value,
}

impl Cast {
    // An unrecognized target must not discard the entire event or narrow protection.
    fn stream(self) -> (u64, Option<String>) {
        let output = self.target["Output"]["name"]
            .as_str()
            .filter(|s| !s.is_empty() && s.len() <= 320 && !s.chars().any(char::is_control))
            .map(str::to_owned);
        (self.stream_id, output)
    }

    fn visible(&self) -> bool {
        // Cursor-only streams are used by Hoshira's pointer trail. An output
        // captured alongside the cursor has its own stream ID.
        if !self.is_active || self.kind.as_deref() == Some("ExtImageCopyCaptureCursor") {
            return false;
        }
        if self.kind.as_deref() == Some("PipeWire")
            && let Some(session) = self.session_id
            && let Some(socket) = absolute("NIRI_SOCKET")
        {
            return !crate::capture::is_still_frame(&socket, session, self.stream_id);
        }
        true
    }
}

#[derive(Default)]
struct Desktop {
    recent: Vec<u64>,
    active_casts: HashMap<u64, Option<String>>,
    casts_ready: bool,
    keyboard: Keyboard,
    overview: bool,
    workspaces: Vec<Workspace>,
    windows: Vec<Window>,
}

#[derive(Deserialize)]
enum Event {
    CastsChanged {
        casts: Vec<Cast>,
    },
    CastStartedOrChanged {
        cast: Cast,
    },
    CastStopped {
        stream_id: u64,
    },
    KeyboardLayoutsChanged {
        keyboard_layouts: Keyboard,
    },
    KeyboardLayoutSwitched {
        idx: usize,
    },
    OverviewOpenedOrClosed {
        is_open: bool,
    },
    WorkspacesChanged {
        workspaces: Vec<Workspace>,
    },
    WorkspaceActiveWindowChanged {
        workspace_id: u64,
        active_window_id: Option<u64>,
    },
    WorkspaceActivated {
        id: u64,
        focused: bool,
    },
    WindowsChanged {
        windows: Vec<Window>,
    },
    WindowOpenedOrChanged {
        window: Window,
    },
    WindowClosed {
        id: u64,
    },
    WindowFocusChanged {
        id: Option<u64>,
    },
    WindowLayoutsChanged {
        changes: Vec<(u64, auto_width::Layout)>,
    },
    ConfigLoaded {
        failed: bool,
    },
}

impl Desktop {
    // Biri delays focus timestamps. Seed from them once and apply subsequent
    // focus changes immediately, without reordering panel buttons.
    fn remember(&mut self, id: u64) {
        self.recent.retain(|entry| *entry != id);
        self.recent.insert(0, id);
    }

    fn apply(&mut self, event: Event) {
        match event {
            Event::CastsChanged { casts } => {
                self.casts_ready = true;
                self.active_casts = casts
                    .into_iter()
                    .filter(|c| c.visible())
                    .map(Cast::stream)
                    .collect();
            }
            Event::CastStartedOrChanged { cast } if cast.visible() => {
                let (id, output) = cast.stream();
                self.active_casts.insert(id, output);
            }
            Event::CastStopped { stream_id }
            | Event::CastStartedOrChanged {
                cast: Cast { stream_id, .. },
            } => {
                self.active_casts.remove(&stream_id);
            }
            Event::KeyboardLayoutsChanged { keyboard_layouts } => self.keyboard = keyboard_layouts,
            Event::KeyboardLayoutSwitched { idx } => self.keyboard.current_idx = idx,
            Event::OverviewOpenedOrClosed { is_open } => self.overview = is_open,
            Event::WorkspacesChanged { workspaces } => self.workspaces = workspaces,
            Event::WorkspaceActiveWindowChanged {
                workspace_id,
                active_window_id,
            } => {
                if let Some(space) = self.workspaces.iter_mut().find(|w| w.id == workspace_id) {
                    space.active_window_id = active_window_id;
                }
            }
            Event::WorkspaceActivated { id, focused } => {
                let Some(target) = self.workspaces.iter().find(|w| w.id == id) else {
                    return;
                };
                let output = target.output.clone();
                for w in &mut self.workspaces {
                    if w.output == output {
                        w.is_active = w.id == id;
                    }
                    if focused {
                        w.is_focused = w.id == id;
                    }
                }
            }
            Event::WindowsChanged { windows } => {
                let mut ordered: Vec<_> = windows.iter().collect();
                ordered.sort_by_key(|w| std::cmp::Reverse((w.is_focused, w.focus_timestamp)));
                self.recent = ordered.iter().map(|w| w.id).collect();
                self.windows = windows;
            }
            Event::WindowOpenedOrChanged { window } => {
                if window.is_focused {
                    self.remember(window.id);
                    for w in &mut self.windows {
                        w.is_focused = false;
                    }
                }
                if let Some(old) = self.windows.iter_mut().find(|w| w.id == window.id) {
                    *old = window
                } else {
                    if !window.is_focused {
                        self.recent.push(window.id);
                    }
                    self.windows.push(window);
                }
            }
            Event::WindowLayoutsChanged { .. } | Event::ConfigLoaded { .. } => (),
            Event::WindowClosed { id } => {
                self.windows.retain(|w| w.id != id);
                self.recent.retain(|entry| *entry != id);
            }
            Event::WindowFocusChanged { id } => {
                if let Some(id) = id
                    && self.windows.iter().any(|w| w.id == id)
                {
                    self.remember(id);
                }
                for w in &mut self.windows {
                    w.is_focused = Some(w.id) == id;
                }
            }
        }
    }

    fn snapshot(&self) -> Value {
        // Decimal strings preserve Niri's u64 IDs in JavaScript.
        let workspaces: Vec<_> = self
            .workspaces
            .iter()
            .map(|w| {
                json!({"id":w.id.to_string(),"index":w.idx,"name":w.name,"output":w.output,
                "active":w.is_active,"focused":w.is_focused,
                "active_window":w.active_window_id.map(|id|id.to_string())})
            })
            .collect();
        let windows: Vec<_> = self
            .windows
            .iter()
            .map(|w| {
                json!({"id":w.id.to_string(),"workspace":w.workspace_id.map(|id|id.to_string()),
                "title":w.title,"app_id":w.app_id,"focused":w.is_focused})
            })
            .collect();
        let recent: Vec<_> = self.recent.iter().map(u64::to_string).collect();
        let cast_output = if self.casts_ready && self.active_casts.len() == 1 {
            self.active_casts.values().next().and_then(Option::as_deref)
        } else {
            None
        };
        json!({"recent_windows":recent,"cast_output":cast_output,"active_casts":self.active_casts.len(),"casts_ready":self.casts_ready,"keyboard":self.keyboard.names.get(self.keyboard.current_idx),"keyboard_layouts":self.keyboard.names,"keyboard_index":self.keyboard.current_idx,"workspaces":workspaces,"windows":windows,"overview":self.overview})
    }
}

pub(crate) fn request(path: &Path, request: Value) -> Result<BufReader<UnixStream>> {
    exchange(path, request).map(|(reader, _)| reader)
}

pub(crate) fn query(name: &str) -> Result<Value> {
    if crate::compositor::umbriel() {
        return Err(Error::new(
            "unsupported",
            "Запрос Niri недоступен в Umbriel",
        ));
    }
    let path = absolute("NIRI_SOCKET").ok_or_else(|| Error::new("niri", "Missing NIRI_SOCKET"))?;
    let (_, mut reply) = exchange(&path, json!(name))?;
    Ok(reply["Ok"][name].take())
}

fn exchange(path: &Path, request: Value) -> Result<(BufReader<UnixStream>, Value)> {
    let mut socket = UnixStream::connect(path)?;
    socket.set_write_timeout(Some(Duration::from_secs(1)))?;
    socket.set_read_timeout(Some(Duration::from_secs(1)))?;
    writeln!(socket, "{request}")?;
    let mut reader = BufReader::new(socket);
    let mut line = String::new();
    reader.read_line(&mut line)?;
    let reply: Value = serde_json::from_str(&line).map_err(|e| Error::new("niri", e))?;
    if reply.get("Ok").is_none() {
        return Err(Error::new("niri", reply["Err"].to_string()));
    }
    reader.get_ref().set_read_timeout(None)?;
    Ok((reader, reply))
}

#[derive(Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Target {
    Workspace,
    Window,
}

pub fn switch_layout(index: u8) -> Result<()> {
    let path = absolute("NIRI_SOCKET").ok_or_else(|| Error::new("niri", "Missing NIRI_SOCKET"))?;
    request(
        &path,
        json!({"Action":{"SwitchLayout":{"layout":{"Index":index}}}}),
    )
    .map_err(|e| Error::new("niri", e.message))?;
    Ok(())
}

pub fn focus(kind: Target, id: &str) -> Result<()> {
    let id = id
        .parse::<u64>()
        .map_err(|_| Error::new("invalid_value", "Expected decimal ID"))?;
    let action = match kind {
        Target::Window => json!({"FocusWindow":{"id":id}}),
        Target::Workspace => json!({"FocusWorkspace":{"reference":{"Id":id}}}),
    };
    let path = absolute("NIRI_SOCKET").ok_or_else(|| Error::new("niri", "Missing NIRI_SOCKET"))?;
    request(&path, json!({"Action":action})).map_err(|e| Error::new("niri", e.message))?;
    Ok(())
}

pub fn subscribe(enabled: bool, mut publish: impl FnMut(Value) + Send + 'static) -> Result<()> {
    let Some(path) = absolute("NIRI_SOCKET") else {
        return Ok(());
    };
    auto_width::start(path.clone(), enabled)?;
    thread::Builder::new()
        .name("niri-events".into())
        .spawn(move || {
            let mut delay = 250;
            loop {
                if let Ok(stream) = request(&path, json!("EventStream")) {
                    let mut state = Desktop::default();
                    for line in stream.lines().map_while(std::result::Result::ok) {
                        // Geometry remains private to the auto-width policy.
                        if let Ok(event) = serde_json::from_str::<Event>(&line) {
                            delay = 250;
                            match event {
                                Event::ConfigLoaded { failed } => auto_width::config(!failed),
                                Event::WindowLayoutsChanged { changes } => {
                                    auto_width::layouts(&mut state.windows, changes);
                                }
                                event => {
                                    let initial = matches!(event, Event::WindowsChanged { .. });
                                    let changed = matches!(
                                        event,
                                        Event::WindowsChanged { .. }
                                            | Event::WindowOpenedOrChanged { .. }
                                            | Event::WindowClosed { .. }
                                    );
                                    state.apply(event);
                                    if changed {
                                        auto_width::windows(&state.windows, initial);
                                    }
                                    publish(state.snapshot());
                                }
                            }
                        }
                    }
                    auto_width::config(false);
                    auto_width::windows(&[], true);
                    publish(Value::Null);
                }
                thread::sleep(Duration::from_millis(delay));
                delay = (delay * 2).min(5000);
            }
        })?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn recent_windows_keep_order_across_overlay_focus() {
        let mut d = Desktop::default();
        let list = [1, 2, 3]
            .map(|id| json!({"id":id,"is_focused":id==1,"focus_timestamp":{"secs":3,"nanos":id}}));
        d.apply(serde_json::from_value(json!({"WindowsChanged":{"windows":list}})).unwrap());
        assert_eq!(d.snapshot()["recent_windows"], json!(["1", "3", "2"]));
        d.apply(Event::WindowFocusChanged { id: Some(2) });
        d.apply(Event::WindowFocusChanged { id: None });
        assert_eq!(d.snapshot()["recent_windows"], json!(["2", "1", "3"]));
        d.apply(Event::WindowClosed { id: 1 });
        assert_eq!(d.snapshot()["recent_windows"], json!(["2", "3"]));
    }

    #[test]
    fn cursor_stream_does_not_hide_the_desktop() {
        let mut d = Desktop::default();
        assert_eq!(d.snapshot()["casts_ready"], false);
        d.apply(
            serde_json::from_value(json!({"CastsChanged":{"casts":[
                {"stream_id":1,"session_id":1,"kind":"ExtImageCopyCaptureCursor","is_active":true},
                {"stream_id":2,"session_id":1,"kind":"ExtImageCopyCapture","is_active":true}
            ]}}))
            .unwrap(),
        );
        assert_eq!(d.snapshot()["casts_ready"], true);
        assert_eq!(d.snapshot()["active_casts"], 1);
        d.apply(Event::CastStopped { stream_id: 2 });
        assert_eq!(d.snapshot()["active_casts"], 0);
    }

    #[test]
    fn cast_scope_tracks_target_and_falls_back_to_all_outputs() {
        let mut d = Desktop::default();
        let change = |id, target| {
            serde_json::from_value(json!({"CastStartedOrChanged":{
                "cast":{"stream_id":id,"kind":"PipeWire","is_active":true,"target":target}
            }}))
            .unwrap()
        };
        d.apply(change(7, json!({"Output":{"name":"DP-1"}})));
        assert!(d.snapshot()["cast_output"].is_null());
        d.apply(
            serde_json::from_value(json!({"CastsChanged":{"casts":[
                {"stream_id":7,"is_active":true,"target":{"Output":{"name":"DP-1"}}},
                {"stream_id":8,"is_active":true,"kind":"ExtImageCopyCaptureCursor"}
            ]}}))
            .unwrap(),
        );
        assert_eq!(d.snapshot()["cast_output"], "DP-1");
        d.apply(change(7, json!({"Output":{"name":"DP-2"}})));
        assert_eq!(d.snapshot()["cast_output"], "DP-2");
        d.apply(change(9, json!({"Output":{"name":"DP-1"}})));
        assert!(d.snapshot()["cast_output"].is_null());
        d.apply(Event::CastStopped { stream_id: 9 });
        assert_eq!(d.snapshot()["cast_output"], "DP-2");
        for target in [
            json!({"Window":{"id":42}}),
            json!({"Output":{"name":""}}),
            json!("future"),
            Value::Null,
        ] {
            d.apply(change(7, target));
            assert_eq!(d.snapshot()["active_casts"], 1);
            assert!(d.snapshot()["cast_output"].is_null());
        }
    }

    #[test]
    fn active_casts() {
        let mut d = Desktop::default();
        for (event, expected) in [
            (
                json!({"CastsChanged":{"casts":[{"stream_id":1,"is_active":true},{"stream_id":2,"is_active":false}]}}),
                1,
            ),
            (
                json!({"CastStartedOrChanged":{"cast":{"stream_id":2,"is_active":true}}}),
                2,
            ),
            (
                json!({"CastStartedOrChanged":{"cast":{"stream_id":2,"is_active":true}}}),
                2,
            ),
            (
                json!({"CastStartedOrChanged":{"cast":{"stream_id":1,"is_active":false}}}),
                1,
            ),
            (json!({"CastStopped":{"stream_id":2}}), 0),
            (
                json!({"CastStartedOrChanged":{"cast":{"stream_id":3,"is_active":true}}}),
                1,
            ),
            (json!({"CastsChanged":{"casts":[]}}), 0),
        ] {
            d.apply(serde_json::from_value(event).unwrap());
            assert_eq!(d.snapshot()["active_casts"], expected);
        }
    }

    #[test]
    fn keyboard_events() {
        let mut d = Desktop::default();
        assert!(d.snapshot()["keyboard"].is_null());
        d.apply(serde_json::from_value(json!({"KeyboardLayoutsChanged":{"keyboard_layouts":{"names":["English (US)","Russian"],"current_idx":0}}})).unwrap());
        assert_eq!(d.snapshot()["keyboard"], "English (US)");
        d.apply(serde_json::from_value(json!({"KeyboardLayoutSwitched":{"idx":1}})).unwrap());
        assert_eq!(d.snapshot()["keyboard"], "Russian");
        assert_eq!(d.snapshot()["keyboard_index"], 1);
        assert_eq!(d.snapshot()["keyboard_layouts"][0], "English (US)");
        d.apply(Event::KeyboardLayoutSwitched { idx: 2 });
        assert!(d.snapshot()["keyboard"].is_null());
    }

    #[test]
    fn focus_is_local_to_output_and_ids_are_lossless() {
        let mut state = Desktop::default();
        let workspaces = [(1, "DP-1", true), (2, "DP-1", false), (3, "DP-2", true)]
            .into_iter()
            .map(|(id, output, active)| Workspace {
                id,
                idx: id as u32,
                name: None,
                output: Some(output.into()),
                is_active: active,
                active_window_id: None,
                is_focused: id == 3,
            })
            .collect();
        state.apply(Event::WorkspacesChanged { workspaces });
        state.apply(Event::WorkspaceActivated {
            id: 2,
            focused: false,
        });
        assert!(!state.workspaces[0].is_active);
        assert!(state.workspaces[1].is_active);
        assert!(state.workspaces[2].is_focused);
        state.apply(Event::WorkspaceActivated {
            id: 2,
            focused: true,
        });
        assert!(state.workspaces[2].is_active);
        assert!(!state.workspaces[2].is_focused);
        assert!(state.workspaces[1].is_focused);
        for (workspace, title) in [(1, "old"), (3, "new")] {
            state.apply(Event::WindowOpenedOrChanged {
                window: Window {
                    focus_timestamp: None,
                    layout: Default::default(),
                    is_floating: Some(false),
                    is_sticky: false,
                    id: u64::MAX,
                    workspace_id: Some(workspace),
                    title: Some(title.into()),
                    app_id: None,
                    is_focused: true,
                },
            });
        }
        let windows = &state.snapshot()["windows"];
        assert_eq!(windows.as_array().unwrap().len(), 1);
        assert_eq!(windows[0]["workspace"], "3");
        assert_eq!(windows[0]["title"], "new");
        assert_eq!(windows[0]["id"], u64::MAX.to_string());
        state.apply(Event::WindowFocusChanged { id: None });
        assert!(!state.windows[0].is_focused);
        state.apply(Event::WindowClosed { id: u64::MAX });
        assert!(state.windows.is_empty());
    }
}
