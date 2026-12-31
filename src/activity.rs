//! One monotonic interval for the focused app, regardless of UI or monitor count.
use crate::config::{Error, Result, absolute, replace};
use crate::i18n as tr;
use serde_json::{Value, json};
use std::{
    collections::BTreeMap,
    fs,
    path::PathBuf,
    time::{Instant, SystemTime, UNIX_EPOCH},
};

type Totals = BTreeMap<u64, BTreeMap<String, u64>>;
const DAY: u64 = 86400000;
fn path() -> Result<PathBuf> {
    absolute("XDG_STATE_HOME")
        .or_else(|| absolute("HOME").map(|p| p.join(".local/state")))
        .map(|dir| dir.join("hoshira/activity.json"))
        .ok_or_else(|| Error::new("environment", tr::ACTIVITY_MISSING_DIRECTORY))
}
fn local_ms(offset: i32) -> u64 {
    let ms = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as u64;
    ms.saturating_add_signed(i64::from(offset) * 60000)
}

fn date(mut day: u64) -> String {
    let mut year = 1970;
    loop {
        let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
        let lengths = [
            31,
            if leap { 29 } else { 28 },
            31,
            30,
            31,
            30,
            31,
            31,
            30,
            31,
            30,
            31,
        ];
        for (i, len) in lengths.into_iter().enumerate() {
            if day < len {
                return format!("{year}-{:02}-{:02}", i + 1, day + 1);
            }
            day -= len;
        }
        year += 1;
    }
}

#[derive(Default)]
pub struct Activity {
    totals: Option<Totals>,
    active: Option<usize>,
    since: Option<(Instant, String)>,
    offset: i32,
    dirty: bool,
}

impl Activity {
    fn load(&mut self) -> Result<()> {
        if self.totals.is_none() {
            self.totals = Some(match fs::read(path()?) {
                Ok(bytes) => serde_json::from_slice(&bytes)
                    .map_err(|_| Error::new("activity", tr::ACTIVITY_READ_FAILED))?,
                Err(e) if e.kind() == std::io::ErrorKind::NotFound => Totals::new(),
                Err(e) => return Err(e.into()),
            });
        }
        let today = local_ms(self.offset) / DAY;
        let totals = self.totals.as_mut().unwrap();
        let count = totals.len();
        totals.retain(|d, _| *d >= today.saturating_sub(29) && *d <= today + 1);
        self.dirty |= count != totals.len();
        Ok(())
    }
    fn save(&mut self) -> Result<()> {
        if self.dirty {
            let file = path()?;
            fs::create_dir_all(file.parent().unwrap())?;
            let bytes = serde_json::to_vec(&self.totals)
                .map_err(|_| Error::new("activity", tr::ACTIVITY_SAVE_FAILED))?;
            replace(&file, &bytes)?;
            self.dirty = false;
        }
        Ok(())
    }
    fn settle(&mut self, now: Instant, wall: u64) {
        if let Some((start, id)) = self.since.take() {
            let elapsed = now.saturating_duration_since(start).as_millis() as u64;
            let mut cursor = wall.saturating_sub(elapsed);
            while cursor < wall {
                let day = cursor / DAY;
                let end = wall.min((day + 1) * DAY);
                let apps = self.totals.get_or_insert_default().entry(day).or_default();
                if apps.len() < 256 || apps.contains_key(&id) {
                    let ms = apps.entry(id.clone()).or_default();
                    *ms = ms.saturating_add(end - cursor).min(DAY);
                    self.dirty = true;
                }
                cursor = end;
            }
        }
    }
    pub fn focus(&mut self, desktop: &Value) {
        if self.active.is_none() {
            return;
        }
        let id = desktop["windows"]
            .as_array()
            .and_then(|ws| ws.iter().find(|w| w["focused"] == true))
            .and_then(|w| w["app_id"].as_str())
            .filter(|s| !s.trim().is_empty() && s.len() <= 128 && !s.chars().any(char::is_control));
        if id == self.since.as_ref().map(|(_, id)| id.as_str()) {
            return;
        }
        let now = Instant::now();
        self.settle(now, local_ms(self.offset));
        self.since = id.map(|id| (now, id.to_owned()));
    }
    pub fn sync(&mut self, id: usize, active: bool, offset: i32, desktop: &Value) -> Result<()> {
        if !(-840..=840).contains(&offset) {
            return Err(Error::new("invalid_value", tr::ACTIVITY_INVALID_TIMEZONE));
        }
        self.settle(Instant::now(), local_ms(self.offset));
        self.offset = offset;
        self.load()?;
        self.active = active.then_some(id);
        self.focus(desktop);
        self.save()
    }
    pub fn stop(&mut self, client: Option<usize>) {
        if client.is_some() && self.active != client {
            return;
        }
        self.settle(Instant::now(), local_ms(self.offset));
        self.active = None;
        if let Err(e) = self.save() {
            eprintln!("activity: {}", e.code);
        }
    }
    pub fn get(&mut self, desktop: &Value) -> Result<Value> {
        self.load()?;
        self.settle(Instant::now(), local_ms(self.offset));
        self.focus(desktop);
        let days = self
            .totals
            .as_ref()
            .unwrap()
            .iter()
            .map(|(day, apps)| {
                let seconds = apps
                    .iter()
                    .filter(|(_, ms)| **ms >= 1000)
                    .map(|(id, ms)| (id, ms / 1000))
                    .collect::<BTreeMap<_, _>>();
                json!({"date":date(*day),"apps":seconds})
            })
            .collect::<Vec<_>>();
        Ok(json!({"v":1,"ok":true,"days":days}))
    }
    pub fn clear(&mut self, desktop: &Value) -> Result<()> {
        match fs::remove_file(path()?) {
            Err(e) if e.kind() != std::io::ErrorKind::NotFound => return Err(e.into()),
            _ => (),
        }
        self.totals = Some(Totals::new());
        self.dirty = false;
        self.since = None;
        self.focus(desktop);
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn split_midnight_and_pause() {
        assert_eq!(date(0), "1970-01-01");
        assert_eq!(date(19782), "2024-02-29");
        let start = Instant::now();
        let mut a = Activity {
            since: Some((start, "kitty".into())),
            ..Default::default()
        };
        a.settle(start + std::time::Duration::from_secs(5), DAY + 2000);
        a.settle(start + std::time::Duration::from_secs(80), DAY + 77000);
        let data = a.totals.unwrap();
        assert_eq!(data[&0]["kitty"], 3000);
        assert_eq!(data[&1]["kitty"], 2000);
    }
    #[test]
    fn only_focused_ids() {
        let mut a = Activity::default();
        let desk = json!({"windows":[{"focused":false,"app_id":"a"},{"focused":true,"app_id":"b","title":"private"}]});
        a.focus(&desk);
        assert!(a.since.is_none());
        a.active = Some(1);
        a.focus(&desk);
        assert_eq!(a.since.as_ref().unwrap().1, "b");
        a.focus(&Value::Null);
        assert!(a.since.is_none());
    }
}
