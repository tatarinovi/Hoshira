use super::Capabilities;
use serde::Deserialize;
use serde_json::{Value, json};
use std::{
    collections::{HashMap, HashSet},
    sync::atomic::{AtomicU64, Ordering},
};

// Счётчик переживает потерю соединения, а таблицы соответствия — нет.
static NEXT_ID: AtomicU64 = AtomicU64::new(1);

#[derive(Default, Deserialize)]
pub(super) struct Keyboard {
    pub names: Vec<String>,
    pub current_index: usize,
}

#[derive(Clone, Deserialize)]
pub(super) struct Workspace {
    pub id: String,
    pub index: Option<u32>,
    pub output: Option<String>,
    pub name: Option<String>,
    #[serde(default)]
    pub named: bool,
    pub active: bool,
    pub focused: bool,
    pub focused_window: Option<String>,
}

impl Workspace {
    pub fn attached(&self) -> bool {
        !self.id.is_empty()
            && self.index.is_some_and(|i| i > 0)
            && self.output.as_deref().is_some_and(|s| !s.is_empty())
    }
}

#[derive(Deserialize)]
pub(super) struct Window {
    id: String,
    workspace: Option<String>,
    output: Option<String>,
    app_id: Option<String>,
    title: Option<String>,
    #[serde(default)]
    active: bool,
    visible: Option<bool>,
    #[serde(default)]
    minimized: bool,
    #[serde(default)]
    tab_hidden: bool,
    #[serde(default)]
    fullscreen: bool,
    x: Option<i32>,
    y: Option<i32>,
    w: Option<i32>,
    h: Option<i32>,
}

#[derive(Deserialize)]
struct Point {
    x: i32,
    y: i32,
}

#[derive(Deserialize)]
struct Size {
    width: i32,
    height: i32,
}

#[derive(Deserialize)]
pub(super) struct Output {
    name: String,
    enabled: Option<bool>,
    position: Option<Point>,
    logical_size: Option<Size>,
    active_workspace: Option<String>,
}

impl Output {
    fn perch(&self, window: &Window) -> Option<Value> {
        if self.enabled == Some(false)
            || window.visible == Some(false)
            || window.minimized
            || window.tab_hidden
            || window
                .output
                .as_ref()
                .is_some_and(|name| *name != self.name)
            || self.active_workspace.is_some() && self.active_workspace != window.workspace
        {
            return None;
        }
        let p = self.position.as_ref()?;
        let size = self.logical_size.as_ref()?;
        // Координаты уже логические. Окно на прокручиваемой ленте
        // может быть видимым по IPC и всё же лежать вне выхода.
        let x = window.x?.checked_sub(p.x)?;
        let y = window.y?.checked_sub(p.y)?;
        let width = x
            .checked_add(window.w?)?
            .min(size.width)
            .checked_sub(x.max(0))?;
        let height = y
            .checked_add(window.h?)?
            .min(size.height)
            .checked_sub(y.max(0))?;
        (width > 0 && height > 0).then(||json!({
            "x":x.max(0), "y":y.max(0), "width":width, "height":height, "fullscreen":window.fullscreen
        }))
    }
}

#[derive(Deserialize)]
pub(super) struct Layer {
    #[serde(default)]
    focused: bool,
}

#[derive(Deserialize)]
#[serde(tag = "event", rename_all = "snake_case")]
pub(super) enum Event {
    Windows {
        data: Vec<Window>,
    },
    Workspaces {
        data: Vec<Workspace>,
    },
    Outputs {
        data: Vec<Output>,
    },
    Overview {
        data: Overview,
    },
    KeyboardLayout {
        data: Option<Keyboard>,
    },
    Layers {
        data: Vec<Layer>,
    },
    #[serde(other)]
    Unknown,
}

#[derive(Deserialize)]
pub(super) struct Overview {
    open: bool,
}

#[derive(Default)]
pub(super) struct Desktop {
    pub capabilities: Capabilities,
    pub keyboard: Keyboard,
    overview: bool,
    layer_focus: bool,
    windows: Option<Vec<Window>>,
    workspaces: Option<Vec<Workspace>>,
    outputs: Vec<Output>,
    window_ids: HashMap<String, u64>,
    space_ids: HashMap<String, u64>,
    recent: Vec<u64>,
}

// В таблице остаются только ID последнего снимка данного семейства.
// После удаления и повторного появления выдаём новый номер.
fn replace_ids<T>(rows: &mut Vec<T>, ids: &mut HashMap<String, u64>, key: fn(&T) -> &str) {
    let mut next = HashMap::with_capacity(rows.len());
    rows.retain(|row| {
        let id = key(row);
        if id.is_empty() || next.contains_key(id) {
            return false;
        }
        let number = ids
            .remove(id)
            .unwrap_or_else(|| NEXT_ID.fetch_add(1, Ordering::Relaxed));
        next.insert(id.to_owned(), number);
        true
    });
    *ids = next;
}

impl Desktop {
    pub fn new(capabilities: Capabilities) -> Self {
        Self {
            capabilities,
            ..Self::default()
        }
    }
    pub fn ready(&self) -> bool {
        self.windows.is_some() && self.workspaces.is_some()
    }

    fn windows(&self) -> &[Window] {
        self.windows.as_deref().unwrap_or_default()
    }

    fn spaces(&self) -> &[Workspace] {
        self.workspaces.as_deref().unwrap_or_default()
    }

    pub fn workspace_target(&self, id: u64) -> Option<&Workspace> {
        self.spaces().iter().find(|ws| self.space_ids[&ws.id] == id)
    }

    fn attached(&self, w: &Window) -> bool {
        w.workspace
            .as_ref()
            .is_some_and(|ws| self.space_ids.contains_key(ws))
    }

    pub fn window_target(&self, id: u64) -> Option<&str> {
        self.windows()
            .iter()
            .find(|w| self.window_ids[&w.id] == id && self.attached(w))
            .map(|w| w.id.as_str())
    }

    fn focused(&self) -> Option<&Window> {
        if self.overview || self.layer_focus {
            return None;
        }
        // window.focused у Umbriel хранит последний выбор каждого стола.
        // Только active относится к текущему вводу вне слоя и обзора.
        let mut active = self.windows().iter().filter(|w| w.active);
        let window = active.next()?;
        if active.next().is_some()
            || window.minimized
            || window.tab_hidden
            || window.visible == Some(false)
        {
            return None;
        }
        self.spaces()
            .iter()
            .any(|ws| {
                ws.active
                    && Some(&ws.id) == window.workspace.as_ref()
                    && (window.output.is_none() || window.output == ws.output)
            })
            .then_some(window)
    }

    pub(super) fn paste_app(&self, id: &str) -> Option<&str> {
        let target = self.focused().filter(|w| w.id == id)?;
        Some(target.app_id.as_deref().unwrap_or_default())
    }

    pub fn apply(&mut self, event: Event) -> bool {
        match event {
            Event::Windows { data: mut rows } => {
                replace_ids(&mut rows, &mut self.window_ids, |w| &w.id);
                self.windows = Some(rows);
            }
            Event::Workspaces { data: mut rows } => {
                rows.retain(Workspace::attached);
                replace_ids(&mut rows, &mut self.space_ids, |w| &w.id);
                self.workspaces = Some(rows);
            }
            Event::Outputs { data: rows } => {
                self.outputs = rows;
                return true;
            }
            Event::KeyboardLayout { data: layout } => {
                self.keyboard = layout.unwrap_or_default();
                return true;
            }
            Event::Overview { data } => self.overview = data.open,
            Event::Layers { data } => {
                let focused = data.iter().any(|l| l.focused);
                if self.layer_focus == focused {
                    return false;
                }
                self.layer_focus = focused;
            }
            Event::Unknown => return false,
        }
        let mut unseen: HashSet<_> = self.window_ids.values().copied().collect();
        self.recent.retain(|id| unseen.remove(id));
        for w in self.windows.as_deref().unwrap_or_default() {
            let id = self.window_ids[&w.id];
            if unseen.contains(&id) {
                self.recent.push(id);
            }
        }
        if let Some(window) = self.focused() {
            let id = self.window_ids[&window.id];
            self.recent.retain(|entry| *entry != id);
            self.recent.insert(0, id);
        }
        true
    }

    pub fn snapshot(&self) -> Value {
        let focus = self.focused();
        let focused_space = focus.and_then(|w| w.workspace.as_ref()).or_else(|| {
            self.spaces()
                .iter()
                .find(|w| w.active && w.focused)
                .map(|w| &w.id)
        });
        let mut perches = serde_json::Map::new();
        let by_id: HashMap<_, _> = self.windows().iter().map(|w| (&w.id, w)).collect();
        let workspaces: Vec<_> = self
            .spaces()
            .iter()
            .map(|ws| {
                let selected = ws
                    .focused_window
                    .as_ref()
                    .and_then(|id| by_id.get(id).copied())
                    .filter(|w| w.workspace.as_ref() == Some(&ws.id));
                if ws.active
                    && !self.overview
                    && let Some(window) = selected
                    && let Some(output) = self
                        .outputs
                        .iter()
                        .find(|o| Some(&o.name) == ws.output.as_ref())
                    && let Some(rect) = output.perch(window)
                {
                    perches.insert(output.name.clone(), rect);
                }
                json!({
                    "id":self.space_ids[&ws.id].to_string(),"index":ws.index,
                    "name":if ws.named {ws.name.as_deref()} else {None}, "output":ws.output,
                    "active":ws.active, "focused":focused_space==Some(&ws.id),
                    "active_window":selected.map(|w|self.window_ids[&w.id].to_string())
                })
            })
            .collect();
        let mut attached = HashSet::new();
        let windows: Vec<_> = self
            .windows()
            .iter()
            .filter(|w| self.attached(w))
            .map(|w| {
                let id = self.window_ids[&w.id];
                attached.insert(id);
                json!({
                    "id":id.to_string(), "native_id":w.id,
                    "workspace":w.workspace.as_ref().map(|ws|self.space_ids[ws].to_string()),
                    "title":w.title,"app_id":w.app_id,"focused":focus.is_some_and(|f|f.id==w.id)
                })
            })
            .collect();
        let recent: Vec<_> = self
            .recent
            .iter()
            .filter(|id| attached.contains(*id))
            .map(u64::to_string)
            .collect();
        json!({
            "active_casts":0, "casts_ready":false, "cast_output":null,
            "keyboard":self.keyboard.names.get(self.keyboard.current_index),
            "keyboard_layouts":self.keyboard.names, "keyboard_index":self.keyboard.current_index,
            "keyboard_can_set":self.capabilities.keyboard_can_set,
            "overview":self.overview,"workspaces":workspaces,"windows":windows,
            "recent_windows":recent,"perches":perches
        })
    }
}
