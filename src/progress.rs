//! Transient, session-local progress published by scripts. No commands or history.
use crate::config::{Error, Result};
use serde::Serialize;
use serde_json::{Value, json};
use std::time::{Duration, Instant};

const CAPACITY: usize = 16;
const IDLE: Duration = Duration::from_secs(300);
const FINISHED: Duration = Duration::from_secs(5);

#[derive(Serialize, PartialEq)]
pub struct Task {
    id: String,
    title: String,
    detail: String,
    percent: Option<u8>,
}

#[derive(Default)]
pub struct Tasks(Vec<(Task, Instant)>);

fn check_id(id: &str) -> Result<()> {
    if id.is_empty()
        || id.len() > 64
        || !id
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || "._:-".contains(c))
    {
        return Err(Error::new(
            "invalid_value",
            "ID операции должен содержать от 1 до 64 символов A–Z, a–z, 0–9, . _ : -",
        ));
    }
    Ok(())
}

fn plain(text: &str, limit: usize) -> bool {
    text.chars().count() <= limit && !text.chars().any(|c| {
        c.is_control() || matches!(c, '\u{061c}' | '\u{200e}' | '\u{200f}' | '\u{2028}'..='\u{202e}' | '\u{2066}'..='\u{2069}')
    })
}

impl Tasks {
    pub fn snapshot(&self) -> Vec<&Task> {
        self.0.iter().map(|(task, _)| task).collect()
    }

    pub fn deadline(&self) -> Option<Instant> {
        self.0.iter().map(|(_, end)| *end).min()
    }

    pub fn expire(&mut self, now: Instant) -> bool {
        let before = self.0.len();
        self.0.retain(|(_, end)| *end > now);
        self.0.len() != before
    }

    pub fn remove(&mut self, id: &str) -> Result<bool> {
        check_id(id)?;
        let before = self.0.len();
        self.0.retain(|(task, _)| task.id != id);
        Ok(self.0.len() != before)
    }

    pub fn set(
        &mut self,
        id: String,
        title: Option<String>,
        percent: Option<u8>,
        detail: Option<String>,
        now: Instant,
    ) -> Result<bool> {
        check_id(&id)?;
        if percent.is_some_and(|p| p > 100) {
            return Err(Error::new("invalid_value", "Укажите процент от 0 до 100"));
        }
        let old = self.0.iter_mut().find(|(task, _)| task.id == id);
        let title = title
            .or_else(|| old.as_ref().map(|(t, _)| t.title.clone()))
            .ok_or_else(|| {
                Error::new(
                    "not_found",
                    "Операция не найдена. Создайте её через hoshira progress set",
                )
            })?;
        let done = percent == Some(100);
        let detail = detail.unwrap_or_else(|| {
            if done {
                "Готово".into()
            } else {
                old.as_ref()
                    .filter(|(t, _)| t.percent != Some(100))
                    .map(|(t, _)| t.detail.clone())
                    .unwrap_or_default()
            }
        });
        if title.trim().is_empty() || !plain(&title, 120) || !plain(&detail, 240) {
            return Err(Error::new(
                "invalid_value",
                "Нужны однострочные поля без управляющих символов. Заголовок от 1 до 120 знаков, описание до 240",
            ));
        }
        let task = Task {
            id,
            title,
            detail,
            percent,
        };
        let end = now + if done { FINISHED } else { IDLE };
        if let Some((previous, deadline)) = old {
            *deadline = end;
            if *previous == task {
                return Ok(false);
            }
            *previous = task;
        } else {
            if self.0.len() >= CAPACITY {
                return Err(Error::new("limit", "В острове уже 16 операций от скриптов"));
            }
            self.0.insert(0, (task, end));
        }
        Ok(true)
    }
}

pub fn request(args: &[&str]) -> Result<Value> {
    let percent = |raw: &str| match raw {
        "busy" => Ok(None),
        _ => raw
            .parse::<u8>()
            .ok()
            .filter(|p| *p <= 100)
            .map(Some)
            .ok_or_else(|| Error::new("invalid_value", "Укажите целое число от 0 до 100 или busy")),
    };
    Ok(match args {
        ["list"] => json!({"v":1, "op":"progress_list"}),
        ["remove", id] => json!({"v":1, "op":"progress_remove", "id":id}),
        ["finish", id, detail @ ..] if detail.len() <= 1 => {
            json!({"v":1, "op":"progress_finish", "id":id, "detail":detail.first()})
        }
        ["set", id, title, rest @ ..] if rest.len() <= 2 => {
            json!({"v":1, "op":"progress_set", "id":id, "title":title,
                "percent":percent(rest.first().copied().unwrap_or("busy"))?, "detail":rest.get(1)})
        }
        ["update", id, value, detail @ ..] if detail.len() <= 1 => {
            json!({"v":1, "op":"progress_set", "id":id, "percent":percent(value)?, "detail":detail.first()})
        }
        _ => {
            return Err(Error::new(
                "usage",
                "Проверьте аргументы hoshira progress в hoshira help",
            ));
        }
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn heartbeat_refreshes_expiry_without_a_visible_change() {
        let mut tasks = Tasks::default();
        let start = Instant::now();
        let set = |tasks: &mut Tasks, now| {
            tasks
                .set("a".into(), Some("A".into()), None, None, now)
                .unwrap()
        };
        assert!(set(&mut tasks, start));
        let heartbeat = start + Duration::from_secs(299);
        assert!(!set(&mut tasks, heartbeat));
        assert!(!tasks.expire(start + IDLE));
        assert_eq!(tasks.deadline(), Some(heartbeat + IDLE));
        assert!(tasks.expire(heartbeat + IDLE));
        assert!(tasks.snapshot().is_empty());
        assert_eq!(tasks.deadline(), None);
    }

    #[test]
    fn bounded_list_keeps_order_and_accepts_updates_when_full() {
        let mut tasks = Tasks::default();
        let now = Instant::now();
        let add = |tasks: &mut Tasks, id: usize| {
            tasks.set(id.to_string(), Some("X".into()), None, None, now)
        };
        for id in 0..CAPACITY {
            assert!(add(&mut tasks, id).unwrap());
        }
        assert_eq!(add(&mut tasks, CAPACITY).unwrap_err().code, "limit");
        let last = CAPACITY - 1;
        assert!(tasks.set("0".into(), None, Some(100), None, now).unwrap());
        assert_eq!(tasks.snapshot()[last].detail, "Готово");
        assert_eq!(tasks.deadline(), Some(now + FINISHED));
        assert!(tasks.expire(now + FINISHED));
        assert_eq!(tasks.snapshot().len(), last);
        assert!(add(&mut tasks, CAPACITY).unwrap());
    }
}
