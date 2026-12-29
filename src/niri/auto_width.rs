//! Coalesce bursts of IPC changes, then issue one width request per changed
//! scrolling column. No focused-window action, shell command or polling.
use super::{Window, request};
use crate::{
    config::{Result, absolute},
    preset::nodes::{Node, parse},
};
use serde::Deserialize;
use serde_json::json;
use std::{
    collections::{BTreeMap, HashSet},
    path::{Path, PathBuf},
    sync::{
        Mutex, OnceLock,
        mpsc::{self, SyncSender},
    },
    thread,
    time::Duration,
};

#[derive(Clone, Debug, Default, Deserialize, PartialEq)]
pub(super) struct Layout {
    pos_in_scrolling_layout: Option<(usize, usize)>,
    tile_pos_in_workspace_view: Option<(f64, f64)>,
}

#[derive(Default)]
struct Input {
    enabled: bool,
    valid: bool,
    reload: bool,
    baseline: Columns,
    windows: Vec<Window>,
}
struct Driver {
    input: Mutex<Input>,
    wake: SyncSender<()>,
}
static DRIVER: OnceLock<Driver> = OnceLock::new();

pub(super) fn start(path: PathBuf, enabled: bool) -> Result<()> {
    let (wake, rx) = mpsc::sync_channel(1);
    let Ok(()) = DRIVER.set(Driver {
        input: Mutex::new(Input {
            enabled,
            ..Input::default()
        }),
        wake,
    }) else {
        return Ok(());
    };
    thread::Builder::new()
        .name("niri-width".into())
        .spawn(move || worker(&path, rx))?;
    Ok(())
}

fn worker(path: &Path, rx: mpsc::Receiver<()>) {
    let driver = DRIVER.get().unwrap();
    let mut rules = None;
    while rx.recv().is_ok() {
        // Coalesce renumbering and close events in either order.
        while rx.recv_timeout(Duration::from_millis(60)).is_ok() {}
        let mut input = driver.input.lock().unwrap();
        if !input.enabled || !input.valid {
            continue;
        }
        let reload = std::mem::take(&mut input.reload);
        let current = columns(&input.windows);
        let baseline = std::mem::replace(&mut input.baseline, current.clone());
        let windows = input.windows.clone();
        drop(input);
        if reload {
            rules = load_rules();
        }
        let Some(rules) = &rules else { continue };
        for (id, percent) in plan(&windows, &baseline, &current, rules) {
            let input = driver.input.lock().unwrap();
            if !input.enabled
                || !input.valid
                || input.reload
                || !input
                    .windows
                    .iter()
                    .any(|w| w.id == id && w.is_floating == Some(false) && !w.is_sticky)
            {
                break;
            }
            drop(input);
            let action =
                json!({"Action":{"SetWindowWidth":{"id":id,"change":{"SetProportion":percent}}}});
            let _ = request(path, action);
        }
    }
}

pub fn set_auto_width(enabled: bool) {
    let Some(driver) = DRIVER.get() else { return };
    let mut input = driver.input.lock().unwrap();
    if input.enabled == enabled {
        return;
    }
    input.baseline = columns(&input.windows);
    input.enabled = enabled;
    input.reload = true;
    let _ = driver.wake.try_send(());
}

pub(super) fn config(valid: bool) {
    let Some(driver) = DRIVER.get() else { return };
    let mut input = driver.input.lock().unwrap();
    if !valid {
        input.baseline = columns(&input.windows);
    }
    input.valid = valid;
    input.reload = true;
    let _ = driver.wake.try_send(());
}

pub(super) fn windows(windows: &[Window], initial: bool) {
    let Some(driver) = DRIVER.get() else { return };
    let mut input = driver.input.lock().unwrap();
    windows.clone_into(&mut input.windows);
    if initial || !input.valid {
        input.baseline = columns(&input.windows);
    } else if input.enabled && columns(windows) != input.baseline {
        let _ = driver.wake.try_send(());
    }
}

pub(super) fn layouts(state: &mut [Window], changes: Vec<(u64, Layout)>) {
    let mut changed = false;
    for (id, layout) in changes {
        let Some(window) = state.iter_mut().find(|w| w.id == id) else {
            continue;
        };
        // Scrolling does not change the width or column index.
        changed |= window.layout.pos_in_scrolling_layout != layout.pos_in_scrolling_layout;
        window.layout = layout;
    }
    if changed {
        windows(state, false);
    }
}

// The order of columns and the position of tiles inside a column are
// irrelevant. Compare membership by stable window IDs, per workspace.
type Columns = BTreeMap<u64, Vec<Vec<u64>>>;

fn columns(windows: &[Window]) -> Columns {
    let mut groups = BTreeMap::<(u64, usize), Vec<u64>>::new();
    for w in windows {
        if w.is_floating == Some(false)
            && !w.is_sticky
            && let (Some(ws), Some((column, _))) =
                (w.workspace_id, w.layout.pos_in_scrolling_layout)
        {
            groups.entry((ws, column)).or_default().push(w.id);
        }
    }
    let mut result = Columns::new();
    for ((ws, _), mut ids) in groups {
        ids.sort_unstable();
        result.entry(ws).or_default().push(ids);
    }
    for list in result.values_mut() {
        list.sort_unstable();
    }
    result
}

fn plan(
    windows: &[Window],
    baseline: &Columns,
    current: &Columns,
    rules: &[Rule],
) -> Vec<(u64, u8)> {
    let mut protected = HashSet::new();
    let mut incomplete = HashSet::new();
    for w in windows {
        if w.is_floating == Some(true) || w.is_sticky {
            continue;
        }
        let Some(ws) = w.workspace_id else {
            continue;
        };
        if w.is_floating.is_none() || w.layout.pos_in_scrolling_layout.is_none() {
            incomplete.insert(ws);
        } else if rules.iter().any(|rule| rule.protects(w))
            || w.layout.tile_pos_in_workspace_view == Some((0., 0.))
            || w.app_id.is_none() && w.title.is_none()
        {
            protected.insert(w.id);
        }
    }
    let mut plan = Vec::new();
    for (ws, groups) in current {
        if incomplete.contains(ws) || baseline.get(ws) == Some(groups) {
            continue;
        }
        let percent = if groups.len() == 1 { 100 } else { 50 };
        for ids in groups {
            if !ids.iter().any(|id| protected.contains(id)) {
                plan.push((ids[0], percent));
            }
        }
    }
    plan
}

// Match only what can be proven from Niri IPC. An unsupported matcher is
// conservatively treated as a possible match, never as permission to resize.
#[derive(Default)]
struct Rule {
    matches: Vec<Filter>,
    excludes: Vec<Filter>,
}
#[derive(Default)]
struct Filter {
    app: Option<String>,
    title: Option<String>,
    unknown: bool,
}
impl Rule {
    fn protects(&self, w: &Window) -> bool {
        (self.matches.is_empty() || self.matches.iter().any(|f| f.matches(w) != Some(false)))
            && !self.excludes.iter().any(|f| f.matches(w) == Some(true))
    }
}
impl Filter {
    fn parse(text: &str, n: &Node) -> Self {
        let mut f = Self::default();
        let (pairs, extra) = n.args.as_chunks::<2>();
        f.unknown = !extra.is_empty() || pairs.is_empty();
        for [k, v] in pairs {
            let Ok(s) = serde_json::from_str::<String>(&text[v.clone()]) else {
                f.unknown = true;
                continue;
            };
            match &text[k.clone()] {
                "app-id=" => f.app = Some(s),
                "title=" => f.title = Some(s),
                _ => f.unknown = true,
            }
        }
        f
    }
    fn matches(&self, w: &Window) -> Option<bool> {
        let mut known = !self.unknown;
        for (pattern, value) in [(&self.app, &w.app_id), (&self.title, &w.title)] {
            if let Some(pattern) = pattern {
                match value.as_ref().and_then(|s| literal_match(pattern, s)) {
                    Some(false) => return Some(false),
                    None => known = false,
                    _ => {}
                }
            }
        }
        known.then_some(true)
    }
}

fn literal_match(pattern: &str, value: &str) -> Option<bool> {
    let left = pattern.starts_with('^');
    let mut right = false;
    let mut literal = String::new();
    let mut chars = pattern
        .strip_prefix('^')
        .unwrap_or(pattern)
        .chars()
        .peekable();
    while let Some(c) = chars.next() {
        match c {
            '$' if chars.peek().is_none() => {
                right = true;
                break;
            }
            '\\' => {
                let c = chars.next()?;
                if c.is_alphanumeric() {
                    return None;
                }
                literal.push(c);
            }
            '.' | '*' | '?' | '+' | '[' | ']' | '(' | ')' | '{' | '}' | '^' | '$' | '|' => {
                return None;
            }
            _ => literal.push(c),
        }
    }
    Some(match (left, right) {
        (true, true) => value == literal,
        (true, false) => value.starts_with(&literal),
        (false, true) => value.ends_with(&literal),
        _ => value.contains(&literal),
    })
}

fn load_rules() -> Option<Vec<Rule>> {
    let root = absolute("NIRI_CONFIG")
        .or_else(|| crate::preset::root().ok().map(|r| r.join("config.kdl")))?;
    let mut rules = vec![];
    collect(&root, &mut rules, &mut 64)?;
    Some(rules)
}
fn collect(path: &Path, rules: &mut Vec<Rule>, budget: &mut u8) -> Option<()> {
    *budget = budget.checked_sub(1)?;
    let meta = path.metadata().ok()?;
    if !meta.is_file() || meta.len() > 2_000_000 {
        return None;
    }
    let source = std::fs::read_to_string(path).ok()?;
    for n in parse(&source).ok()?.children {
        if n.name == "include" {
            let [name] = n.args.as_slice() else {
                return None;
            };
            let file = serde_json::from_str::<String>(&source[name.clone()]).ok()?;
            let next = if let Some(rest) = file.strip_prefix("~/") {
                absolute("HOME")?.join(rest)
            } else {
                path.parent()?.join(file)
            };
            collect(&next, rules, budget)?;
        }
        if n.name != "window-rule" {
            continue;
        }
        let mut rule = Rule::default();
        let mut sizing = false;
        for child in &n.children {
            match child.name {
                "match" => rule.matches.push(Filter::parse(&source, child)),
                "exclude" => rule.excludes.push(Filter::parse(&source, child)),
                "default-column-width"
                | "min-width"
                | "max-width"
                | "open-maximized"
                | "open-maximized-to-edges"
                | "open-fullscreen"
                | "open-floating"
                | "open-sticky" => sizing = true,
                _ => {}
            }
        }
        if sizing || !rule.matches.is_empty() {
            rules.push(rule);
        }
    }
    Some(())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn window(id: u64, ws: u64, col: usize) -> Window {
        serde_json::from_value(json!({"id":id,"workspace_id":ws,"title":"Terminal","app_id":"kitty","is_focused":false,"is_floating":false,
            "layout":{"pos_in_scrolling_layout":[col,1],"tile_pos_in_workspace_view":[10,10]}})).unwrap()
    }

    #[test]
    fn widths_and_workspace_boundaries() {
        let mut windows = vec![window(1, 1, 1), window(10, 2, 1)];
        let baseline = columns(&windows);
        // Enabling and changing title / focus leave existing geometry alone.
        windows[0].title = Some("Build".into());
        windows[0].is_focused = true;
        assert!(plan(&windows, &baseline, &columns(&windows), &[]).is_empty());
        windows.push(window(2, 1, 2));
        let two = columns(&windows);
        assert_eq!(plan(&windows, &baseline, &two, &[]), [(1, 50), (2, 50)]);
        windows.push(window(3, 1, 3));
        assert_eq!(
            plan(&windows, &two, &columns(&windows), &[]),
            [(1, 50), (2, 50), (3, 50)]
        );
        windows.truncate(2);
        assert_eq!(plan(&windows, &two, &columns(&windows), &[]), [(1, 100)]);
    }

    #[test]
    fn groups_do_not_touch_floating_sticky_or_protected_tiles() {
        let mut windows = vec![
            window(1, 1, 1),
            window(2, 1, 1),
            window(3, 1, 2),
            window(4, 1, 3),
        ];
        windows[2].is_floating = Some(true);
        windows[3].is_sticky = true;
        let current = columns(&windows);
        assert_eq!(plan(&windows, &Columns::new(), &current, &[]), [(1, 100)]);
        windows[1].title = Some("Fixed".into());
        let rules = [Rule {
            matches: vec![Filter {
                title: Some("^Fixed$".into()),
                ..Default::default()
            }],
            excludes: vec![],
        }];
        assert!(plan(&windows, &Columns::new(), &current, &rules).is_empty());
        windows[1].layout.pos_in_scrolling_layout = None;
        assert!(plan(&windows, &Columns::new(), &columns(&windows), &[]).is_empty());
    }

    #[test]
    fn include_and_window_rules() {
        let dir = std::env::temp_dir().join(format!("hoshira-width-test-{}", std::process::id()));
        std::fs::create_dir(&dir).unwrap();
        let root = dir.join("config.kdl");
        std::fs::write(
            &root,
            "include \"extra.kdl\"\nwindow-rule { clip-to-geometry true; }",
        )
        .unwrap();
        std::fs::write(
            dir.join("extra.kdl"),
            r#"window-rule {
            match app-id="^kitty$"
            exclude title="^Skip$"
            default-column-width { proportion 0.25; }
        }
        /-window-rule { open-maximized true; }"#,
        )
        .unwrap();
        let mut rules = vec![];
        collect(&root, &mut rules, &mut 64).unwrap();
        assert_eq!(rules.len(), 1);
        let mut w = window(1, 1, 1);
        assert!(rules[0].protects(&w));
        w.title = Some("Skip".into());
        assert!(!rules[0].protects(&w));
        w.title = None;
        assert!(rules[0].protects(&w));
        w.app_id = Some("kitty-extra".into());
        assert!(!rules[0].protects(&w));
        std::fs::write(dir.join("extra.kdl"), "include \"config.kdl\"").unwrap();
        assert!(collect(&root, &mut rules, &mut 4).is_none());
        std::fs::remove_dir_all(dir).unwrap();
    }
}
