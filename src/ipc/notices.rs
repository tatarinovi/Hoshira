//! The archive contains only text and theme icon names. D-Bus objects never leave the UI.
use super::{Command, Core};
use crate::{
    config::{self, Error, Result, absolute},
    preferences::Preferences,
};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    collections::{HashSet, VecDeque},
    ffi::{c_char, c_int, c_long},
    fs, io,
    os::unix::fs::{DirBuilderExt, PermissionsExt},
    path::{Path, PathBuf},
    time::{Duration, SystemTime, UNIX_EPOCH},
};

// A size guard for files and trusted notification replies, never a count-based eviction policy.
pub(super) const ARCHIVE_BYTES: u64 = 64 * 1024 * 1024;
const MINUTE: u64 = 60_000;
const WEEK: u64 = 10_080 * MINUTE;

pub(super) fn now_ms() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as u64
}

#[derive(Deserialize)]
pub(super) enum Delay {
    #[serde(rename = "15m")]
    Quarter,
    #[serde(rename = "1h")]
    Hour,
    #[serde(rename = "tomorrow")]
    Tomorrow,
    #[serde(rename = "off")]
    Off,
}

impl Delay {
    pub(super) fn deadline(&self, now: u64) -> Result<u64> {
        Ok(match self {
            Self::Quarter => now + 15 * MINUTE,
            Self::Hour => now + 60 * MINUTE,
            Self::Tomorrow => tomorrow(now)
                .ok_or_else(|| Error::new("invalid_value", "Не удалось вычислить местное время"))?,
            Self::Off => 0,
        })
    }
}

// Calendar date, not a fixed interval: tomorrow may start on a different UTC offset.
fn tomorrow(now: u64) -> Option<u64> {
    #[repr(C)]
    struct LocalTime {
        fields: [c_int; 9],
        offset: c_long,
        zone: *const c_char,
    }
    unsafe extern "C" {
        fn localtime_r(time: *const c_long, result: *mut LocalTime) -> *mut LocalTime;
        fn mktime(time: *mut LocalTime) -> c_long;
    }
    let seconds = (now / 1000) as c_long;
    let mut local = LocalTime {
        fields: [0; 9],
        offset: 0,
        zone: std::ptr::null(),
    };
    // SAFETY: Linux time_t and struct tm; both pointers remain valid throughout the call.
    if unsafe { localtime_r(&seconds, &mut local) }.is_null() {
        return None;
    }
    local.fields[..3].copy_from_slice(&[0, 0, 9]); // 09:00:00
    local.fields[3] += 1; // tm_mday
    local.fields[8] = -1; // tm_isdst
    // SAFETY: same initialized tm; mktime normalizes month boundaries and DST.
    let next = unsafe { mktime(&mut local) };
    (next > seconds).then(|| next as u64 * 1000)
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
struct Entry {
    key: String,
    app: String,
    #[serde(default)]
    icon: String,
    summary: String,
    body: String,
    received_ms: u64,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    remind_ms: Option<u64>,
    #[serde(default, skip_serializing_if = "std::ops::Not::not")]
    reminder_pending: bool,
}

impl Entry {
    fn valid(&self, prefs: &Preferences) -> bool {
        !self.key.is_empty()
            && self.key.len() <= 128
            && prefs
                .notice_rules
                .get(&self.app)
                .is_none_or(|rule| rule.history)
            && self.icon.len() <= 256
            && self
                .icon
                .chars()
                .all(|c| c.is_alphanumeric() || "._-+".contains(c))
    }
}

#[derive(Default, Serialize, Deserialize)]
pub(super) struct Inbox {
    notifications: VecDeque<Entry>,
    unread_count: usize,
    #[serde(default)]
    snoozed: Vec<Entry>,
    #[serde(default, skip_serializing, rename = "notification_storage_error")]
    storage_error: bool,
}

fn file() -> Result<PathBuf> {
    let base = absolute("XDG_STATE_HOME")
        .or_else(|| absolute("HOME").map(|p| p.join(".local/state")))
        .ok_or_else(|| Error::new("environment", "Missing state directory"))?;
    Ok(base.join("hoshira/notifications/history.json"))
}

fn remove(path: &Path) -> Result<()> {
    match fs::remove_file(path) {
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(()),
        result => Ok(result?),
    }
}

fn private_dir(dir: &Path, create: bool) -> Result<bool> {
    if create {
        fs::DirBuilder::new()
            .recursive(true)
            .mode(0o700)
            .create(dir)?;
    }
    match fs::symlink_metadata(dir) {
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(false),
        Ok(m) if m.is_dir() && m.permissions().mode() & 0o077 == 0 => Ok(true),
        _ => Err(Error::new("io", "Недоступен закрытый каталог уведомлений")),
    }
}

impl Inbox {
    fn load() -> Result<Self> {
        let path = file()?;
        if !private_dir(path.parent().unwrap(), false)? {
            return Ok(Self::default());
        }
        let meta = match fs::symlink_metadata(&path) {
            Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(Self::default()),
            other => other?,
        };
        if !meta.is_file() || meta.permissions().mode() & 0o077 != 0 || meta.len() > ARCHIVE_BYTES {
            return Err(Error::new(
                "invalid_history",
                "Некорректный файл уведомлений",
            ));
        }
        serde_json::from_slice(&fs::read(path)?).map_err(|e| Error::new("invalid_history", e))
    }

    fn save(&self, enabled: bool, purge: bool) -> Result<()> {
        let path = file()?;
        let keep = enabled && (!self.notifications.is_empty() || !self.snoozed.is_empty());
        if !private_dir(path.parent().unwrap(), keep)? {
            return Ok(());
        }
        let temp = path.with_extension("tmp");
        if !keep {
            remove(&path)?;
            return remove(&temp);
        }
        let data = serde_json::to_vec(self).unwrap();
        let result = if data.len() as u64 > ARCHIVE_BYTES {
            Err(Error::new(
                "invalid_history",
                "Архив уведомлений превышает допустимый размер",
            ))
        } else {
            config::replace(&path, &data)
        };
        if result.is_err() {
            // Keep the last committed archive unless the user removed private text.
            let _ = remove(&temp);
            if purge {
                remove(&path)?;
            }
        }
        result
    }

    pub(super) fn restore(handover: Option<Self>, prefs: &Preferences) -> Self {
        let memory = handover.unwrap_or_default();
        let mut inbox = if prefs.persist_notifications && !memory.storage_error {
            // Prefer the last disk commit unless the previous Core could not save.
            Self::load().unwrap_or(Self {
                storage_error: true,
                ..memory
            })
        } else {
            memory
        };
        // Validate the envelope once, including snapshots from an older Core.
        inbox.notifications.retain(|n| n.remind_ms.is_none());
        inbox.snoozed.retain(|n| n.remind_ms.is_some());
        inbox.snoozed.sort_by_key(|n| n.remind_ms);
        let mut seen = HashSet::new();
        inbox.retain(|n| seen.insert(n.key.clone()));
        let before = inbox.notifications.len() + inbox.snoozed.len();
        inbox.advance(prefs, now_ms());
        let purged = before > inbox.notifications.len() + inbox.snoozed.len();
        // Preserve an unreadable archive until the next explicit change.
        if !inbox.storage_error || !prefs.persist_notifications {
            inbox.storage_error = inbox.save(prefs.persist_notifications, purged).is_err();
        }
        inbox
    }

    fn retain(&mut self, mut keep: impl FnMut(&Entry) -> bool) -> bool {
        let before = self.notifications.len() + self.snoozed.len();
        let mut unread = 0;
        let mut index = 0;
        self.notifications.retain(|entry| {
            let valid = keep(entry);
            if valid && index < self.unread_count {
                unread += 1;
            }
            index += 1;
            valid
        });
        self.unread_count = unread;
        self.snoozed.retain(keep);
        before != self.notifications.len() + self.snoozed.len()
    }

    fn insert(&mut self, entry: Entry) {
        self.notifications.push_front(entry);
        self.unread_count = (self.unread_count + 1).min(self.notifications.len());
    }

    fn snooze(&mut self, key: &str, delay: Delay, now: u64) -> Result<()> {
        let deadline = delay.deadline(now)?;
        let missing = || Error::new("invalid_value", "Уведомление больше недоступно");
        if deadline == 0 {
            let index = self
                .snoozed
                .iter()
                .position(|n| n.key == key)
                .ok_or_else(missing)?;
            let mut entry = self.snoozed.remove(index);
            entry.remind_ms = None;
            entry.received_ms = now;
            self.insert(entry);
        } else {
            let index = self
                .notifications
                .iter()
                .position(|n| n.key == key)
                .ok_or_else(missing)?;
            let mut entry = self.notifications.remove(index).unwrap();
            if index < self.unread_count {
                self.unread_count -= 1;
            }
            entry.remind_ms = Some(deadline);
            entry.reminder_pending = false;
            let at = self
                .snoozed
                .partition_point(|n| n.remind_ms <= entry.remind_ms);
            self.snoozed.insert(at, entry);
        }
        Ok(())
    }

    fn ttl(prefs: &Preferences) -> Option<u64> {
        match prefs.retention_minutes {
            0 => prefs.persist_notifications.then_some(WEEK),
            m => Some(u64::from(m) * MINUTE),
        }
    }

    fn advance(&mut self, prefs: &Preferences, now: u64) -> bool {
        let ttl = Self::ttl(prefs);
        let mut changed = self.retain(|n| {
            let at = n.remind_ms.unwrap_or(n.received_ms);
            n.valid(prefs)
                && at <= now.saturating_add(WEEK)
                && ttl.is_none_or(|ms| at.saturating_add(ms) > now)
        });
        let due = self
            .snoozed
            .partition_point(|n| n.remind_ms.unwrap_or_default() <= now);
        for mut n in self.snoozed.drain(..due) {
            n.received_ms = n.remind_ms.take().unwrap_or(now);
            n.reminder_pending = true;
            self.notifications.push_front(n);
            self.unread_count += 1;
            changed = true;
        }
        changed
    }

    fn next(&self, prefs: &Preferences, now: u64) -> Option<u64> {
        let ttl = Self::ttl(prefs);
        let expiry = self
            .notifications
            .iter()
            .filter_map(|n| ttl.map(|ms| n.received_ms.saturating_add(ms)))
            .min();
        let quiet = (prefs.quiet_until_ms > 0).then_some(if prefs.quiet_until_ms <= now {
            // Retry only the failed preference write. Other deadlines must still fire on time.
            now + 30_000
        } else {
            prefs.quiet_until_ms
        });
        self.snoozed
            .first()
            .and_then(|entry| entry.remind_ms)
            .into_iter()
            .chain(expiry)
            .chain(quiet)
            .min()
    }

    pub(super) fn describe(&self, reply: &mut Value) {
        reply["notifications"] = json!(self.notifications);
        reply["snoozed"] = json!(self.snoozed);
        reply["unread_count"] = json!(self.unread_count);
        reply["unread"] = json!(self.unread_count > 0);
        reply["notification_storage_error"] = json!(self.storage_error);
    }
}

impl Core {
    fn notice_event(&mut self, purge: bool) {
        let prefs = &self.store.current.preferences;
        if prefs.persist_notifications || self.inbox.storage_error {
            self.inbox.storage_error = self.inbox.save(prefs.persist_notifications, purge).is_err();
        }
        if !self.watchers.values().any(|watcher| watcher.notifications) {
            return;
        }
        let mut event = json!({"v":1,"ok":true,"event":"notifications"});
        self.inbox.describe(&mut event);
        self.broadcast(event, false);
    }

    pub(super) fn expire(&mut self, now: u64) -> Option<Duration> {
        let until = self.store.current.preferences.quiet_until_ms;
        if until != 0
            && until <= now
            && let Ok(true) = self.store.set("preferences", json!({"quiet_until_ms":0}))
        {
            self.broadcast(
                json!({"v":1,"ok":true,"event":"changed","config":self.store.current}),
                false,
            );
        }
        let before = self.inbox.notifications.len() + self.inbox.snoozed.len();
        if self.inbox.advance(&self.store.current.preferences, now) {
            self.notice_event(before > self.inbox.notifications.len() + self.inbox.snoozed.len());
        }
        // Recheck wall-clock deadlines after suspend or a clock correction.
        self.inbox
            .next(&self.store.current.preferences, now)
            .map(|at| Duration::from_millis(at.saturating_sub(now).min(30_000)))
    }

    pub(super) fn notice_preferences(&mut self, previous: &Preferences) {
        let prefs = &self.store.current.preferences;
        let storage = prefs.persist_notifications != previous.persist_notifications;
        if storage
            || prefs.notice_rules != previous.notice_rules
            || prefs.retention_minutes != previous.retention_minutes
        {
            let changed = self.inbox.advance(prefs, now_ms());
            if storage && !prefs.persist_notifications {
                self.inbox.storage_error = self.inbox.save(false, true).is_err();
            }
            if storage || changed {
                self.notice_event(changed);
            }
            let _ = self.timer.try_send(());
        } else if prefs.quiet_until_ms != previous.quiet_until_ms {
            let _ = self.timer.try_send(());
        }
    }

    pub(super) fn notice_command(&mut self, command: Command) -> Result<Value> {
        let mut reply = json!({"v":1,"ok":true});
        let inbox = &mut self.inbox;
        let mut purge = false;
        match command {
            Command::Notifications {} => {
                inbox.describe(&mut reply);
                return Ok(reply);
            }
            Command::Notify {
                key,
                icon,
                app,
                summary,
                body,
                transient,
            } => {
                if key.is_empty() || key.len() > 128 {
                    return Err(Error::new("invalid_value", "Invalid notification key"));
                }
                let mut n = Entry {
                    key,
                    icon,
                    app,
                    summary,
                    body,
                    received_ms: now_ms(),
                    remind_ms: None,
                    reminder_pending: false,
                };
                if n.icon.len() > 256
                    || !n
                        .icon
                        .chars()
                        .all(|c| c.is_alphanumeric() || "._-+".contains(c))
                {
                    n.icon.clear();
                }
                let removed = inbox.retain(|item| item.key != n.key);
                if !transient && n.valid(&self.store.current.preferences) {
                    inbox.insert(n);
                } else if !removed {
                    return Ok(reply);
                } else {
                    purge = true;
                }
            }
            Command::DismissNotification { key } => {
                return self.notice_command(Command::DismissNotifications { keys: vec![key] });
            }
            Command::DismissNotifications { keys } => {
                if keys.iter().any(|key| key.is_empty() || key.len() > 128) {
                    return Err(Error::new("invalid_value", "Invalid notification keys"));
                }
                purge = true;
                let keys: HashSet<_> = keys.into_iter().collect();
                if !inbox.retain(|item| !keys.contains(&item.key)) {
                    return Ok(reply);
                }
            }
            Command::SnoozeNotification { key, delay } => inbox.snooze(&key, delay, now_ms())?,
            Command::TakeNotificationReminders {} => {
                let mut keys = Vec::new();
                for item in &mut inbox.notifications {
                    if std::mem::take(&mut item.reminder_pending) {
                        keys.push(&item.key);
                    }
                }
                reply["reminders"] = json!(keys);
                if keys.is_empty() {
                    return Ok(reply);
                }
            }
            Command::ReadNotifications {} => inbox.unread_count = 0,
            Command::ClearNotifications {} => {
                inbox.notifications.clear();
                inbox.snoozed.clear();
                inbox.unread_count = 0;
            }
            _ => unreachable!(),
        }
        self.notice_event(purge);
        let _ = self.timer.try_send(());
        Ok(reply)
    }
}
