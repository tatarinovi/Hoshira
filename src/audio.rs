//! One WirePlumber fragment owns the disabled endpoints, even when unplugged.
use crate::config::{self, Error, Result};
use serde_json::{Value, json};
use std::{collections::BTreeMap, fs, io::ErrorKind, process::Command};

type Devices = BTreeMap<String, String>;

fn error(reason: &str) -> Error {
    Error::new("audio", reason)
}

fn direction(name: &str) -> Option<&'static str> {
    if name.starts_with("alsa_output.") {
        Some("output")
    } else if name.starts_with("alsa_input.") {
        Some("input")
    } else {
        None
    }
}

fn devices() -> Result<Devices> {
    let result = Command::new("pw-dump").arg("Node").output()?;
    let nodes: Vec<Value> = serde_json::from_slice(&result.stdout)
        .map_err(|_| error("Не удалось получить устройства PipeWire"))?;
    if !result.status.success() {
        return Err(error("PipeWire недоступен"));
    }
    let mut found = Devices::new();
    for node in nodes {
        let p = &node["info"]["props"];
        let Some(id) = p["node.name"].as_str() else {
            continue;
        };
        if p["device.api"] != "alsa"
            || !matches!(
                (direction(id), p["media.class"].as_str()),
                (Some("output"), Some("Audio/Sink")) | (Some("input"), Some("Audio/Source"))
            )
        {
            continue;
        }
        found.insert(
            id.into(),
            p["node.description"].as_str().unwrap_or(id).into(),
        );
    }
    Ok(found)
}

fn fragment(disabled: &Devices) -> String {
    let rules: Vec<_> = disabled
        .keys()
        .map(|id| {
            json!({
                "matches":[{"node.name":id}],
                "actions":{"update-props":{"node.disabled":true}}
            })
        })
        .collect();
    format!(
        "# Hoshira audio v1 {}\n{}\n",
        json!(disabled),
        json!({"monitor.alsa.rules":rules})
    )
}

fn parse(raw: &str) -> Result<Devices> {
    let invalid =
        || error("Файл 90-hoshira-audio.conf изменён вручную. Проверьте его перед сохранением.");
    let disabled: Devices = raw
        .lines()
        .next()
        .and_then(|s| s.strip_prefix("# Hoshira audio v1 "))
        .and_then(|s| serde_json::from_str(s).ok())
        .ok_or_else(invalid)?;
    if disabled.keys().any(|k| direction(k).is_none()) || fragment(&disabled) != raw {
        return Err(invalid());
    }
    Ok(disabled)
}

fn applied(disabled: &Devices) -> bool {
    // A successful systemd job alone does not prove that the policy loaded.
    std::thread::sleep(std::time::Duration::from_millis(850));
    devices().is_ok_and(|nodes| nodes.keys().all(|id| !disabled.contains_key(id)))
}

fn restart() -> bool {
    Command::new("systemctl")
        .args(["--user", "restart", "wireplumber.service"])
        .output()
        .is_ok_and(|r| r.status.success())
}

pub fn run(args: &[&str]) -> Result<Value> {
    let changes = match args {
        ["list"] => None,
        ["apply", data] => Some(
            serde_json::from_str::<BTreeMap<String, bool>>(data).map_err(|_| {
                error("Нужен JSON-объект с именами устройств и логическими значениями")
            })?,
        ),
        _ => return Err(Error::new("usage", "audio list | audio apply JSON")),
    };
    let base = config::absolute("XDG_CONFIG_HOME")
        .or_else(|| config::absolute("HOME").map(|h| h.join(".config")))
        .ok_or_else(|| error("Не найден каталог настроек"))?;
    let dir = base.join("wireplumber/wireplumber.conf.d");
    let path = dir.join("90-hoshira-audio.conf");
    let _lock = if changes.is_some() {
        fs::create_dir_all(&dir)?;
        let lock = fs::File::open(&dir)?;
        lock.try_lock()
            .map_err(|_| error("Уже применяется другая настройка звука"))?;
        Some(lock)
    } else {
        None
    };
    if path.is_symlink() {
        return Err(error("Файл настроек звука является ссылкой"));
    }
    let previous = match fs::read_to_string(&path) {
        Ok(raw) => Some(raw),
        Err(e) if e.kind() == ErrorKind::NotFound => None,
        Err(e) => return Err(e.into()),
    };
    let mut disabled = previous
        .as_deref()
        .map(parse)
        .transpose()?
        .unwrap_or_default();
    let mut known = devices()?;
    known.extend(disabled.clone());
    let mut changed = false;
    if let Some(changes) = changes {
        for (id, enabled) in changes {
            let label = known
                .get(&id)
                .ok_or_else(|| error("Устройство недоступно. Обновите список."))?;
            if enabled {
                changed |= disabled.remove(&id).is_some();
            } else {
                changed |= disabled.insert(id, label.clone()).is_none();
            }
        }
    }
    if changed {
        if !Command::new("systemctl")
            .args(["--user", "is-active", "--quiet", "wireplumber.service"])
            .status()?
            .success()
        {
            return Err(error("Служба WirePlumber не запущена"));
        }
        config::replace(&path, fragment(&disabled).as_bytes())?;
        if !restart() || !applied(&disabled) {
            if let Some(raw) = previous {
                config::replace(&path, raw.as_bytes())?
            } else {
                fs::remove_file(&path)?
            }
            return Err(error(if restart() {
                "Не удалось применить настройки. Возвращены прежние правила."
            } else {
                "Правила восстановлены. Проверьте службу WirePlumber."
            }));
        }
    }
    let rows: Vec<_> = known
        .iter()
        .map(|(id, label)| {
            json!({
                "id":id, "label":label, "direction":direction(id),
                "enabled":!disabled.contains_key(id)
            })
        })
        .collect();
    Ok(json!({"v":1,"ok":true,"changed":changed,"devices":rows}))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn exact_rules() {
        let disabled = Devices::from([
            ("alsa_input.usb-1".into(), "Микрофон".into()),
            ("alsa_output.pci-1.hdmi".into(), "Экран".into()),
        ]);
        let raw = fragment(&disabled);
        assert_eq!(parse(&raw).unwrap(), disabled);
        let conf: Value = serde_json::from_str(raw.lines().nth(1).unwrap()).unwrap();
        let rules = conf["monitor.alsa.rules"].as_array().unwrap();
        assert_eq!(rules.len(), 2);
        assert_eq!(rules[0]["matches"][0]["node.name"], "alsa_input.usb-1");
        assert_eq!(rules[1]["actions"]["update-props"]["node.disabled"], true);
        assert!(parse(&(raw + "# custom")).is_err());
    }
}
