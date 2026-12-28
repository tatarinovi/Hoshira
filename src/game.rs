//! Opt-in game policy. No process scanner, title history or polling.
use crate::config::{Error, Result};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    collections::{BTreeMap, BTreeSet},
    time::{Duration, Instant},
};

const LIMIT: usize = 64;
pub type Rules = BTreeMap<String, Rule>;

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Scope {
    #[default]
    All,
    Game,
}

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Mode {
    #[default]
    Off,
    Auto,
    On,
}

#[derive(Clone, Copy, Debug, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Rule {
    Auto,
    Always,
    Never,
}

fn normalize(raw: &str) -> Option<String> {
    let id = raw.trim();
    (!id.is_empty() && id.len() <= 256 && !raw.chars().any(char::is_control))
        .then(|| id.to_ascii_lowercase())
}

fn detected(id: &str) -> bool {
    id.strip_prefix("steam_app_").is_some_and(|number| {
        number.bytes().all(|b| b.is_ascii_digit()) && number.parse::<u32>().is_ok_and(|n| n > 0)
    })
}

pub fn validate(rules: &Rules) -> Result<()> {
    if rules.len() > LIMIT || rules.keys().any(|id| normalize(id).as_ref() != Some(id)) {
        return Err(Error::new(
            "invalid_value",
            "Допустимо до 64 разных нормализованных app_id игр",
        ));
    }
    Ok(())
}

// Apply one edit to the latest state, so two UI clients cannot lose unrelated rules.
pub fn edit(rules: &mut Rules, value: Value) -> Result<()> {
    #[derive(Deserialize)]
    #[serde(deny_unknown_fields)]
    struct Edit {
        app_id: String,
        rule: Value,
    }
    let invalid = |e| Error::new("invalid_value", e);
    let change: Edit = serde_json::from_value(value).map_err(invalid)?;
    let id = normalize(&change.app_id)
        .ok_or_else(|| Error::new("invalid_value", "Некорректный app_id игры"))?;
    if change.rule == "forget" {
        rules.remove(&id);
    } else {
        rules.insert(id, serde_json::from_value(change.rule).map_err(invalid)?);
    }
    validate(rules)
}

fn windows(desktop: &Value) -> &[Value] {
    desktop["windows"]
        .as_array()
        .map(Vec::as_slice)
        .unwrap_or_default()
}

fn steam_windows(desktop: &Value) -> impl Iterator<Item = String> + '_ {
    windows(desktop)
        .iter()
        .filter_map(|w| normalize(w["app_id"].as_str()?))
        .filter(|id| detected(id))
}

// An explicit forget stays effective until the app closes and opens again.
// A full list never evicts a user rule or prevents runtime detection.
pub fn discovered(previous: &Value, desktop: &Value, rules: &Rules) -> Option<Rules> {
    if rules.len() >= LIMIT {
        return None;
    }
    let mut next = None;
    for id in steam_windows(desktop) {
        if !rules.contains_key(&id) && !steam_windows(previous).any(|old| old == id) {
            let updated = next.get_or_insert_with(|| rules.clone());
            updated.insert(id, Rule::Auto);
            if updated.len() == LIMIT {
                break;
            }
        }
    }
    next
}

// Only runtime state carries Niri window ids. Each window has its own non-renewable
// Alt+Tab grace period. Dropping the window also drops its pending deadline.
const GRACE: Duration = Duration::from_secs(10);

struct Holder {
    output: String,
    app: String,
    until: Option<Instant>,
}

#[derive(Default)]
pub struct Session {
    holders: BTreeMap<String, Holder>,
}

impl Session {
    pub fn refresh(
        &mut self,
        desktop: &Value,
        prefs: &crate::preferences::Preferences,
        now: Instant,
    ) {
        if prefs.game_mode != Mode::Auto {
            self.holders.clear();
            return;
        }
        let Some(spaces) = desktop["workspaces"].as_array() else {
            self.holders.clear();
            return;
        };
        let mut next = BTreeMap::new();
        for window in windows(desktop) {
            let Some(id) = window["id"].as_str() else {
                continue;
            };
            let Some(space) = spaces
                .iter()
                .find(|s| s["active"] == true && s["id"] == window["workspace"])
            else {
                continue;
            };
            let Some(output) = space["output"].as_str().filter(|name| !name.is_empty()) else {
                continue;
            };
            let current = if space["active_window"].is_null() {
                window["focused"] == true && space["focused"] == true
            } else {
                window["id"] == space["active_window"]
            };
            let prior = self.holders.get(id);
            if !current && prior.is_none() {
                continue;
            }
            let Some(app) = window["app_id"].as_str().and_then(normalize) else {
                continue;
            };
            let eligible = match prefs.game_apps.get(&app) {
                Some(Rule::Always) => true,
                Some(Rule::Never) => false,
                Some(Rule::Auto) | None => detected(&app),
            };
            if !eligible {
                continue;
            }
            let until = if current {
                None
            } else if let Some(holder) = prior.filter(|holder| holder.app == app) {
                let end = holder.until.unwrap_or(now + GRACE);
                if end <= now {
                    continue;
                }
                Some(end)
            } else {
                continue;
            };
            next.insert(
                id.to_owned(),
                Holder {
                    output: output.to_owned(),
                    app,
                    until,
                },
            );
        }
        self.holders = next;
    }

    pub fn deadline(&self) -> Option<Instant> {
        self.holders.values().filter_map(|h| h.until).min()
    }

    pub fn expire(&mut self, now: Instant) -> bool {
        let before = self.holders.len();
        self.holders
            .retain(|_, h| h.until.is_none_or(|end| end > now));
        before != self.holders.len()
    }

    pub fn describe(&self, mode: Mode, reply: &mut Value) {
        let returning =
            !self.holders.is_empty() && self.holders.values().all(|h| h.until.is_some());
        let apps: BTreeSet<_> = self
            .holders
            .values()
            .filter(|h| returning || h.until.is_none())
            .map(|h| &h.app)
            .collect();
        reply["game_active"] = json!(mode == Mode::On || !apps.is_empty());
        reply["game_sources"] = json!(apps);
        // A second monitor may still be in its grace period while another game is active.
        let outputs: BTreeSet<_> = self.holders.values().map(|h| &h.output).collect();
        reply["game_outputs"] = json!(outputs);
        reply["game_returning"] = json!(returning);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::preferences::Preferences;

    fn state(game: &Session) -> Value {
        let mut v = json!({});
        game.describe(Mode::Auto, &mut v);
        v
    }

    #[test]
    fn grace_is_bounded_and_cancelled_on_return() {
        let now = Instant::now();
        let preferences = Preferences {
            game_mode: Mode::Auto,
            ..Default::default()
        };
        let mut session = Session::default();
        let mut desktop = json!({"workspaces":[{"id":"1","active":true,"output":"A","active_window":"2"}],
            "windows":[{"id":"2","workspace":"1","app_id":"steam_app_212"}]});
        session.refresh(&desktop, &preferences, now);
        assert_eq!(state(&session)["game_active"], true);
        desktop["workspaces"][0]["active_window"] = json!("3");
        session.refresh(&desktop, &preferences, now);
        assert_eq!(session.deadline(), Some(now + Duration::from_secs(10)));
        for second in 1..10 {
            session.refresh(&desktop, &preferences, now + Duration::from_secs(second));
            assert_eq!(session.deadline(), Some(now + GRACE));
        }
        assert!(session.expire(now + GRACE));
        session.refresh(&desktop, &preferences, now + GRACE);
        assert_eq!(state(&session)["game_active"], false);
        for id in ["2", "3", "2"] {
            desktop["workspaces"][0]["active_window"] = json!(id);
            session.refresh(&desktop, &preferences, now + GRACE);
        }
        assert_eq!(session.deadline(), None);
        assert!(!session.expire(now + GRACE * 3));
        assert_eq!(state(&session)["game_sources"], json!(["steam_app_212"]));
        session.refresh(&desktop, &Preferences::default(), now + GRACE * 3);
        assert_eq!(state(&session)["game_active"], false);
    }

    #[test]
    fn game_outputs_follow_moves_and_expire_independently() {
        let now = Instant::now();
        let mut prefs = Preferences {
            game_mode: Mode::Auto,
            game_scope: Scope::Game,
            ..Default::default()
        };
        let mut session = Session::default();
        let mut desktop = json!({"workspaces":[
            {"id":"1","active":true,"focused":true,"output":"DP-1","active_window":"1"},
            {"id":"2","active":true,"focused":false,"output":"DP-2","active_window":"2"}],
            "windows":[{"id":"2","workspace":"2","app_id":"steam_app_11"}]});
        session.refresh(&desktop, &prefs, now);
        assert_eq!(state(&session)["game_outputs"], json!(["DP-2"]));
        desktop["windows"]
            .as_array_mut()
            .unwrap()
            .push(json!({"id":"1","workspace":"1","app_id":"steam_app_11"}));
        session.refresh(&desktop, &prefs, now);
        assert_eq!(state(&session)["game_outputs"], json!(["DP-1", "DP-2"]));
        desktop["workspaces"][1]["active_window"] = json!("3");
        session.refresh(&desktop, &prefs, now);
        assert_eq!(state(&session)["game_outputs"], json!(["DP-1", "DP-2"]));
        assert!(session.expire(now + GRACE));
        assert_eq!(state(&session)["game_outputs"], json!(["DP-1"]));
        desktop["workspaces"][0]["output"] = json!("DP-3");
        session.refresh(&desktop, &prefs, now + GRACE);
        assert_eq!(state(&session)["game_outputs"], json!(["DP-3"]));
        prefs.game_mode = Mode::On;
        session.refresh(&desktop, &prefs, now + GRACE);
        let mut manual = json!({});
        session.describe(Mode::On, &mut manual);
        assert_eq!(manual["game_outputs"], json!([]));
        assert_eq!(manual["game_active"], true);
        prefs.game_mode = Mode::Auto;
        session.refresh(&desktop, &prefs, now + GRACE);
        session.refresh(&Value::Null, &prefs, now + GRACE);
        assert_eq!(state(&session)["game_outputs"], json!([]));
        assert_eq!(state(&session)["game_active"], false);
    }

    #[test]
    fn full_list_keeps_existing_rules() {
        let rules = (0..LIMIT).map(|n| (n.to_string(), Rule::Never)).collect();
        let desktop = json!({"windows":[{"app_id":"steam_app_210"}]});
        assert!(discovered(&Value::Null, &desktop, &rules).is_none());
        assert!(validate(&rules).is_ok());
    }
}
