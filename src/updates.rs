//! Read-only, one-shot checks. No timer, package installation, git fetch or core IPC.
mod sources;
use crate::config::{Error, Result, absolute};
use crate::i18n as tr;
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    collections::BTreeMap,
    fs::{self, File},
    io::Write,
    os::unix::fs::{DirBuilderExt, OpenOptionsExt},
    path::{Path, PathBuf},
    time::{SystemTime, UNIX_EPOCH},
};

const SOURCES: [&str; 3] = ["hoshira", "pacman", "aur"];
const TTL: u64 = 6 * 3600;
const RETRY: u64 = 900;

#[derive(Serialize, Deserialize)]
struct Item {
    name: String,
    current: String,
    latest: String,
}

#[derive(Serialize, Deserialize)]
struct Issue {
    code: String,
    message: String,
}

#[derive(Serialize, Deserialize, Default)]
#[serde(rename_all = "snake_case")]
enum State {
    #[default]
    Unknown,
    Current,
    Available,
    LocalAhead,
    Diverged,
    Different,
    Error,
}

#[derive(Serialize, Deserialize, Default)]
struct Source {
    state: State,
    current: String,
    latest: String,
    checked_at: Option<u64>,
    attempted_at: Option<u64>,
    stale: bool,
    error: Option<Issue>,
    items: Vec<Item>,
}
impl Source {
    fn packages(items: Vec<Item>) -> Self {
        Self {
            state: if items.is_empty() {
                State::Current
            } else {
                State::Available
            },
            items,
            ..Self::default()
        }
    }
    fn delay(&self, ttl: u64) -> u64 {
        match self.error.as_ref().map(|e| e.code.as_str()) {
            Some("rate_limited") => 3600,
            Some(_) => RETRY,
            None => ttl,
        }
    }
    fn due(&self, now: u64, ttl: u64) -> bool {
        self.attempted_at
            .is_none_or(|t| t > now || now - t >= self.delay(ttl))
    }
    fn update(&mut self, result: Result<Source>, now: u64) {
        match result {
            Ok(fresh) => {
                *self = fresh;
                self.checked_at = Some(now);
            }
            Err(e) => {
                self.state = State::Error;
                self.error = Some(Issue {
                    code: e.code.into(),
                    message: e.message,
                });
            }
        }
        self.attempted_at = Some(now);
    }
}
type Cache = BTreeMap<String, Source>;

fn now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs()
}

fn load(path: &Path) -> Result<Cache> {
    let mut cache: Cache = match File::open(path) {
        Ok(file) => serde_json::from_reader(file).unwrap_or_default(),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Cache::new(),
        Err(e) => return Err(e.into()),
    };
    for name in SOURCES {
        cache.entry(name.into()).or_default();
    }
    Ok(cache)
}

fn save(path: &Path, cache: &Cache) -> Result<()> {
    let temp = path.with_extension(format!("{}.tmp", std::process::id()));
    let mut file = File::options()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(&temp)?;
    let result = (|| {
        file.write_all(&serde_json::to_vec(cache)?)?;
        file.sync_all()?;
        fs::rename(&temp, path)
    })();
    if result.is_err() {
        let _ = fs::remove_file(temp);
    }
    Ok(result?)
}

/// Prefer the release source. Accept the legacy UI link for read-only checks. Never use the caller's working directory.
pub(crate) fn project() -> Result<PathBuf> {
    let missing = || Error::new("not_installed", tr::UPDATES_REPOSITORY_MISSING);
    let link = absolute("HOME")
        .ok_or_else(missing)?
        .join(".local/lib/hoshira/ui");
    let current = link.with_file_name("current");
    let link = if current.is_symlink() {
        current.join("source")
    } else {
        link
    };
    if !link.is_symlink() {
        return Err(missing());
    }
    let resolved = link.canonicalize().map_err(|_| missing())?;
    let ui = if current.is_symlink() {
        resolved.join("ui")
    } else {
        resolved
    };
    let repo = ui.parent().ok_or_else(missing)?;
    if !ui.is_dir()
        || ui.file_name().is_none_or(|s| s != "ui")
        || !repo.join(".git").exists()
        || !repo.join("Cargo.lock").is_file()
        || !repo.join("src/main.rs").is_file()
    {
        return Err(missing());
    }
    Ok(repo.to_owned())
}

pub fn run(args: &[&str]) -> Result<Value> {
    // Foreign package names leave the machine only on an explicit aur/all request.
    let ttl = match args {
        ["due" | "status", value, ..] => match *value {
            "0" => 0,
            "6" => TTL,
            "12" => 2 * TTL,
            "24" => 4 * TTL,
            _ => {
                return Err(Error::new("usage", tr::UPDATES_INVALID_INTERVAL));
            }
        },
        _ => TTL,
    };
    let requested: &[&str] = match args {
        ["status"] | ["status", _] => &[],
        ["due", _] | ["due", _, "all"] if ttl == 0 => &[],
        ["check"] | ["due"] | ["due", _] => &SOURCES[..2],
        ["due", _, "all"] => &SOURCES,
        ["check", "all"] => &SOURCES,
        ["check", name] if SOURCES.contains(name) => &args[1..],
        _ => {
            return Err(Error::new(
                "usage",
                "hoshira updates status [HOURS] | due [HOURS [all]] | check [hoshira|pacman|aur|all]",
            ));
        }
    };
    let dir = absolute("XDG_CACHE_HOME")
        .or_else(|| absolute("HOME").map(|h| h.join(".cache")))
        .ok_or_else(|| Error::new("cache", tr::UPDATES_MISSING_CACHE))?
        .join("hoshira/updates");
    let path = dir.join("v1.json");
    let _guard = if !requested.is_empty() {
        fs::DirBuilder::new()
            .recursive(true)
            .mode(0o700)
            .create(&dir)?;
        let lock = File::open(&dir)?;
        lock.try_lock()
            .map_err(|_| Error::new("busy", tr::UPDATES_BUSY))?;
        Some(lock)
    } else {
        None
    };
    let mut cache = load(&path)?;
    let mut new_updates = Vec::new();
    for &name in requested {
        let entry = cache.get_mut(name).unwrap();
        if args[0] == "due" && !entry.due(now(), ttl) {
            continue;
        }
        let result = match name {
            "hoshira" => sources::hoshira(),
            "pacman" => sources::pacman(&dir),
            "aur" => sources::aur(),
            _ => unreachable!(),
        };
        // Compare successful snapshots under the cache lock. A failed check
        // retains the previous items, so recovery alone never repeats a toast.
        if let Ok(fresh) = &result
            && matches!(fresh.state, State::Available)
        {
            let known: std::collections::BTreeSet<_> = entry
                .items
                .iter()
                .map(|item| (&item.name, &item.latest))
                .collect();
            if fresh
                .items
                .iter()
                .any(|item| !known.contains(&(&item.name, &item.latest)))
            {
                new_updates.push(name);
            }
        }
        entry.update(result, now());
        save(&path, &cache)?;
    }
    let timestamp = now();
    for s in cache.values_mut() {
        s.stale = s.error.is_some()
            || s.checked_at
                .is_none_or(|t| t > timestamp || timestamp - t >= if ttl == 0 { TTL } else { ttl });
    }
    Ok(json!({"ok":true,"v":1,"sources":cache,"new_updates":new_updates}))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn retry_and_stale_data_are_independent() {
        let mut s = Source::default();
        assert!(s.due(10, TTL));
        s.update(
            Ok(Source {
                current: "old".into(),
                ..Source::default()
            }),
            10,
        );
        assert!(!s.due(10 + TTL - 1, TTL));
        assert!(s.due(10 + TTL, TTL));
        assert!(s.due(5, TTL));
        s.update(Err(Error::new("offline", "offline")), 20);
        assert_eq!(s.current, "old");
        assert_eq!(s.checked_at, Some(10));
        assert!(s.due(20 + RETRY, TTL));
        s.update(Err(Error::new("rate_limited", "retry")), 40);
        assert!(!s.due(40 + RETRY, TTL));
        assert!(s.due(40 + 3600, TTL));
    }
}
