// One-shot helper. Only accept device identifiers discovered in sysfs.
use crate::config::{self, Error, Result};
use serde_json::{Value, json};
use std::{
    fs,
    path::{Path, PathBuf},
    process::Command,
};

#[derive(serde::Deserialize, serde::Serialize)]
struct Reading {
    id: String,
    level: u32,
}

fn cache_path() -> Option<PathBuf> {
    config::absolute("XDG_CACHE_HOME")
        .or_else(|| config::absolute("HOME").map(|home| home.join(".cache")))
        .map(|base| base.join("sorae/brightness.json"))
}

// Informational only. Never use a cached bus or level to address a monitor.
fn cache_readings(path: &Path, readings: &[Reading]) -> Result<()> {
    if let Some(dir) = path.parent() {
        fs::create_dir_all(dir)?;
    }
    config::replace(
        path,
        &serde_json::to_vec(readings).map_err(|e| Error::new("brightness", e))?,
    )
}

fn remember(path: &Path, id: &str, level: u32) -> Result<()> {
    let mut readings: Vec<Reading> = fs::read(path)
        .ok()
        .and_then(|data| serde_json::from_slice(&data).ok())
        .unwrap_or_default();
    if let Some(old) = readings.iter_mut().find(|r| r.id == id) {
        old.level = level;
    } else {
        readings.push(Reading {
            id: id.into(),
            level,
        });
    }
    cache_readings(path, &readings)
}

fn confirmed(id: &str, level: u32) -> Value {
    if let Some(path) = cache_path() {
        let _ = remember(&path, id, level);
    }
    json!({"ok":true,"v":1,"id":id,"level":level})
}

enum Device {
    Panel(PathBuf),
    Ddc(u32),
}

fn number(path: PathBuf) -> Result<u32> {
    fs::read_to_string(path)?
        .trim()
        .parse()
        .map_err(|e| Error::new("brightness", e))
}
fn ddc(bus: u32, args: &[&str]) -> Result<String> {
    let out = Command::new("timeout")
        .args(["5", "ddcutil", "--bus", &bus.to_string(), "--terse"])
        .args(args)
        .output()?;
    if !out.status.success() {
        return Err(Error::new(
            "brightness",
            format!("DDC/CI bus {bus} {}: {}", args[0], out.status),
        ));
    }
    Ok(String::from_utf8_lossy(&out.stdout).into_owned())
}
fn parse_vcp(s: &str) -> Result<(u32, u32)> {
    let fields: Vec<_> = s.split_whitespace().collect();
    if let ["VCP", "10", "C", value, max] = fields.as_slice()
        && let (Ok(v), Ok(m)) = (value.parse(), max.parse())
    {
        return Ok((v, m));
    }
    Err(Error::new("brightness", "Invalid VCP 10 response"))
}
impl Device {
    fn read(&self) -> Result<(u32, u32)> {
        match self {
            Self::Panel(dir) => Ok((
                number(dir.join("brightness"))?,
                number(dir.join("max_brightness"))?,
            )),
            Self::Ddc(bus) => {
                let read = || parse_vcp(&ddc(*bus, &["getvcp", "10"])?);
                read().or_else(|_| {
                    std::thread::sleep(std::time::Duration::from_millis(200));
                    read()
                })
            }
        }
    }
    fn level(&self, change: impl FnOnce(u32) -> Option<u32>) -> Result<u32> {
        let (mut current, max) = self.read()?;
        if max == 0 || current > max {
            return Err(Error::new("brightness", "Invalid range"));
        }
        let relative =
            |value: u32| ((u64::from(value) * 100 + u64::from(max) / 2) / u64::from(max)) as u32;
        if let Some(p) = change(relative(current)) {
            let value = (u64::from(max) * u64::from(p) + 50) / 100;
            let value = value.max(1).to_string();
            match self {
                Self::Panel(dir) => fs::write(dir.join("brightness"), value)?,
                Self::Ddc(bus) => {
                    // Some monitors apply VCP 10 after ddcutil's immediate verification.
                    let sent = ddc(*bus, &["setvcp", "10", &value]);
                    std::thread::sleep(std::time::Duration::from_millis(200));
                    let actual = self.read()?.0;
                    if actual.to_string() != value {
                        sent?;
                        return Err(Error::new(
                            "brightness",
                            format!("Expected VCP 10 {value}, got {actual}"),
                        ));
                    }
                    return Ok(relative(actual));
                }
            }
            current = self.read()?.0;
        }
        Ok(relative(current))
    }
}
// Some drivers expose the DRM connector but omit its ddc symlink.
fn detected_buses(report: &str) -> Vec<(String, u32)> {
    let mut result = Vec::new();
    let mut display = false;
    let mut bus = None;
    for line in report.lines() {
        if !line.starts_with(char::is_whitespace) {
            display = line
                .strip_prefix("Display ")
                .is_some_and(|id| id.trim().parse::<u32>().is_ok());
            bus = None;
        } else if display {
            let field = line.trim();
            if let Some(value) = field.strip_prefix("I2C bus:") {
                bus = value
                    .trim()
                    .strip_prefix("/dev/i2c-")
                    .and_then(|s| s.parse().ok());
            } else if let Some(name) = field.strip_prefix("DRM connector:")
                && let Some(number) = bus.take()
            {
                result.push((name.trim().to_owned(), number));
            }
        }
    }
    result
}

fn detect() -> Vec<(String, u32)> {
    match Command::new("timeout")
        .env("LC_ALL", "C")
        .args(["10", "ddcutil", "detect", "--brief"])
        .output()
    {
        Ok(report) if report.status.success() => {
            detected_buses(&String::from_utf8_lossy(&report.stdout))
        }
        _ => vec![],
    }
}

fn devices(root: &Path) -> Vec<(String, Device)> {
    let mut list = vec![];
    let mut fallback = None;
    for entry in fs::read_dir(root.join("backlight"))
        .into_iter()
        .flatten()
        .flatten()
    {
        list.push((
            entry.file_name().to_string_lossy().into_owned(),
            Device::Panel(entry.path()),
        ));
    }
    for entry in fs::read_dir(root.join("drm"))
        .into_iter()
        .flatten()
        .flatten()
    {
        let path = entry.path();
        if !fs::read_to_string(path.join("status")).is_ok_and(|s| s.trim() == "connected") {
            continue;
        }
        let name = entry.file_name().to_string_lossy().into_owned();
        let bus = fs::canonicalize(path.join("ddc"))
            .ok()
            .and_then(|link| {
                link.file_name()?
                    .to_str()?
                    .strip_prefix("i2c-")?
                    .parse()
                    .ok()
            })
            .or_else(|| {
                fallback
                    .get_or_insert_with(detect)
                    .iter()
                    .find(|(connector, _)| connector == &name)
                    .map(|(_, bus)| *bus)
            });
        if let Some(bus) = bus {
            list.push((name, Device::Ddc(bus)));
        }
    }
    list
}
fn connector_matches(id: &str, output: &str) -> bool {
    id.split_once('-')
        .is_some_and(|(card, name)| card.starts_with("card") && name == output)
}

pub fn step(up: bool) -> Result<Value> {
    let state = crate::ipc::call(json!({"v":1,"op":"desktop"}))?;
    let output = state["desktop"]["workspaces"]
        .as_array()
        .and_then(|ws| ws.iter().find(|w| w["focused"] == true))
        .and_then(|w| w["output"].as_str())
        .ok_or_else(|| Error::new("brightness", "No focused output"))?;
    // Avoid overlapping slow DDC transactions on repeated key presses.
    let dir = crate::config::absolute("XDG_RUNTIME_DIR")
        .ok_or_else(|| Error::new("brightness", "Missing runtime directory"))?;
    let lock = fs::File::create(dir.join("sorae-brightness.lock"))?;
    lock.try_lock().map_err(|e| Error::new("brightness", e))?;
    let all = devices(Path::new("/sys/class"));
    let (id, device) = all
        .iter()
        .find(|(id, _)| connector_matches(id, output))
        .or_else(|| {
            if output.starts_with("eDP-") {
                all.iter().find(|(_, d)| matches!(d, Device::Panel(_)))
            } else {
                None
            }
        })
        .ok_or_else(|| Error::new("brightness", "No brightness control for focused output"))?;
    let level = device.level(|level| {
        let next = if up {
            (level + 5).min(100)
        } else {
            level.saturating_sub(5).max(1)
        };
        (next != level).then_some(next)
    })?;
    let mut reply = confirmed(id, level);
    reply["output"] = json!(output);
    Ok(reply)
}

pub fn run(change: Option<(&str, &str)>) -> Result<Value> {
    let devices = devices(Path::new("/sys/class"));
    if let Some((id, raw)) = change {
        let percent = raw
            .parse::<u32>()
            .ok()
            .filter(|p| (1..=100).contains(p))
            .ok_or_else(|| Error::new("invalid_value", "Expected 1..100"))?;
        let (_, device) = devices
            .iter()
            .find(|(name, _)| name == id)
            .ok_or_else(|| Error::new("brightness", "Unknown device"))?;
        return Ok(confirmed(id, device.level(|_| Some(percent))?));
    }
    let levels: Vec<_> = devices
        .iter()
        .filter_map(|(id, d)| {
            d.level(|_| None).ok().map(|level| Reading {
                id: id.clone(),
                level,
            })
        })
        .collect();
    if let Some(path) = cache_path() {
        let _ = cache_readings(&path, &levels);
    }
    Ok(json!({"ok":true,"v":1,"devices":levels}))
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn cache_preserves_other_displays() {
        let dir = std::env::temp_dir().join(format!("sorae-brightness-{}", std::process::id()));
        let path = dir.join("levels.json");
        remember(&path, "card2-DP-3", 45).unwrap();
        remember(&path, "card2-DP-4", 60).unwrap();
        remember(&path, "card2-DP-3", 70).unwrap();
        let rows: Value = serde_json::from_slice(&fs::read(&path).unwrap()).unwrap();
        assert_eq!(
            rows,
            json!([{"id":"card2-DP-3","level":70},{"id":"card2-DP-4","level":60}])
        );
        fs::remove_file(path).unwrap();
        fs::remove_dir(dir).unwrap();
    }

    #[test]
    fn detect_without_ddc_link() {
        let report = "Display 1\n   I2C bus: /dev/i2c-14\n   DRM connector: card2-DP-3\n\nDisplay 2\n   I2C bus: /dev/i2c-15\n   DRM connector: card2-DP-4\n";
        assert_eq!(
            detected_buses(report),
            vec![("card2-DP-3".into(), 14), ("card2-DP-4".into(), 15)]
        );
        let invalid = "Display 1\n   I2C bus: /dev/i2c-14\nDisplay 2\n   DRM connector: card2-DP-4\nInvalid display\n   I2C bus: /dev/i2c-15\n   DRM connector: card2-DP-3\n";
        assert!(detected_buses(invalid).is_empty());
    }
    #[test]
    fn exact_output() {
        assert!(connector_matches("card2-DP-3", "DP-3"));
        assert!(!connector_matches("card2-eDP-3", "DP-3"));
        assert!(!connector_matches("card2-DP-30", "DP-3"));
    }
    #[test]
    fn levels() {
        assert_eq!(parse_vcp("VCP 10 C 35 100\n").unwrap(), (35, 100));
        assert!(parse_vcp("VCP 10 ERR").is_err());
        let path = std::env::temp_dir().join(format!("sorae-light-{}", std::process::id()));
        fs::create_dir(&path).unwrap();
        fs::write(path.join("brightness"), "40").unwrap();
        fs::write(path.join("max_brightness"), "200").unwrap();
        let panel = Device::Panel(path.clone());
        assert_eq!(panel.level(|_| None).unwrap(), 20);
        assert_eq!(panel.level(|_| Some(65)).unwrap(), 65);
        fs::remove_dir_all(path).unwrap()
    }
}
