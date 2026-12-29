use crate::config::{Error, Result, absolute, replace};
use serde::{Deserialize, Serialize};
use std::{cmp::Reverse, collections::BTreeMap, fs, path::PathBuf};

#[derive(Default, Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct History {
    counts: BTreeMap<String, u64>,
    recent: Vec<String>,
}

fn path() -> Result<PathBuf> {
    absolute("XDG_STATE_HOME")
        .or_else(|| absolute("HOME").map(|p| p.join(".local/state")))
        .map(|dir| dir.join("hoshira/launcher.json"))
        .ok_or_else(|| Error::new("environment", "Missing state directory"))
}
impl History {
    pub fn load() -> Result<Self> {
        match fs::read(path()?) {
            Ok(bytes) => {
                serde_json::from_slice(&bytes).map_err(|e| Error::new("invalid_history", e))
            }
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(Self::default()),
            Err(e) => Err(e.into()),
        }
    }
    pub fn update(app: Option<String>, forget: bool) -> Result<Self> {
        let file = path()?;
        let dir = file.parent().unwrap();
        fs::create_dir_all(dir)?;
        let lock = fs::File::open(dir)?;
        lock.try_lock().map_err(|e| Error::new("locked", e))?;
        let mut history = Self::default();
        if let Some(id) = app {
            if id.trim().is_empty()
                || id.len() > 512
                || id.contains('/')
                || id.chars().any(char::is_control)
            {
                return Err(Error::new("invalid_value", "Invalid desktop ID"));
            }
            history = Self::load()?;
            if forget {
                history.counts.remove(&id);
                history.recent.retain(|name| name != &id);
            } else {
                let count = history.counts.entry(id.clone()).or_default();
                *count = count.saturating_add(1);
                history.recent.insert(0, id);
                history.recent.truncate(50);
            }
        }
        replace(&file, &serde_json::to_vec(&history).unwrap())?;
        Ok(history)
    }
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct App {
    pub id: String,
    name: String,
    terms: String,
}

impl App {
    pub fn normalize(&mut self) {
        self.name = self.name.to_lowercase();
        self.terms = self.terms.to_lowercase();
    }
}

// One insertion, deletion, substitution or adjacent transposition within a word.
fn typo(a: &str, b: &str) -> bool {
    let mut x = a.chars();
    let mut y = b.chars();
    loop {
        let (l, r) = (x.next(), y.next());
        if l != r {
            return x.as_str() == y.as_str()
                || x.as_str().strip_prefix(r.unwrap_or('\0')) == Some(y.as_str())
                || y.as_str().strip_prefix(l.unwrap_or('\0')) == Some(x.as_str())
                || (x.next() == r && y.next() == l && x.as_str() == y.as_str());
        }
        if l.is_none() {
            return true;
        }
    }
}
fn quality(app: &App, q: &str) -> Option<u32> {
    if app.name == q {
        return Some(0);
    }
    if app.name.starts_with(q) {
        return Some(1);
    }
    if app.name.contains(q) {
        return Some(2);
    }
    if app.terms.contains(q) {
        return Some(3);
    }
    let mut letters = app.name.chars();
    if q.chars().all(|c| letters.any(|v| v == c)) {
        return Some(4);
    }
    (q.chars().count() >= 4 && app.name.split_whitespace().any(|word| typo(q, word))).then_some(5)
}
pub fn search(apps: &[App], query: &str, history: &History, recent_only: bool) -> Vec<usize> {
    let q = query.trim().to_lowercase();
    let words: Vec<_> = q.split_whitespace().collect();
    let mut rows: Vec<_> = apps
        .iter()
        .enumerate()
        .filter_map(|(index, app)| {
            let score = if q.is_empty() || app.name == q {
                0
            } else {
                1 + words
                    .iter()
                    .map(|word| quality(app, word))
                    .sum::<Option<u32>>()?
            };
            let count = history.counts.get(&app.id).copied().unwrap_or(0);
            let recent = history
                .recent
                .iter()
                .position(|id| id == &app.id)
                .unwrap_or(usize::MAX);
            if recent_only {
                (recent != usize::MAX).then_some((0, Reverse(0), recent, index))
            } else {
                Some((score, Reverse(count), recent, index))
            }
        })
        .collect();
    rows.sort_unstable();
    rows.into_iter().map(|row| row.3).collect()
}
