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
    #[serde(default, skip_serializing_if = "Option::is_none")]
    range: Option<(u64, u32)>,
}

fn cache_dir() -> Option<PathBuf> {
    config::absolute("XDG_CACHE_HOME")
        .or_else(|| config::absolute("HOME").map(|home| home.join(".cache")))
}
fn cache_path() -> Option<PathBuf> {
    Some(cache_dir()?.join("hoshira/brightness.json"))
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

fn remember(path: &Path, id: &str, level: u32, range: Option<(u64, u32)>) -> Result<()> {
    let mut readings: Vec<Reading> = fs::read(path)
        .ok()
        .and_then(|data| serde_json::from_slice(&data).ok())
        .unwrap_or_default();
    if let Some(old) = readings.iter_mut().find(|r| r.id == id) {
        old.level = level;
        old.range = range;
    } else {
        readings.push(Reading {
            id: id.into(),
            level,
            range,
        });
    }
    cache_readings(path, &readings)
}

fn confirmed(id: &str, level: u32, range: Option<(u64, u32)>) -> Value {
    if let Some(path) = cache_path() {
        let _ = remember(&path, id, level, range);
    }
    json!({"ok":true,"v":1,"id":id,"level":level})
}

enum Device {
    Panel(PathBuf),
    Ddc(Address),
}

enum Address {
    Bus(u32),
    Edid(String, Vec<u32>),
}

fn identity(root: &Path, id: &str) -> Option<u64> {
    use std::hash::{DefaultHasher, Hash, Hasher};
    let bytes = fs::read(root.join("drm").join(id).join("edid")).ok()?;
    let mut hash = DefaultHasher::new();
    bytes.get(..128)?.hash(&mut hash);
    Some(hash.finish())
}

fn cached_max(id: &str, identity: u64) -> Option<u32> {
    let data = fs::read(cache_path()?).ok()?;
    let rows: Vec<Reading> = serde_json::from_slice(&data).ok()?;
    let (key, max) = rows.into_iter().find(|r| r.id == id)?.range?;
    (identity == key && (1..=65535).contains(&max)).then_some(max)
}

fn number(path: PathBuf) -> Result<u32> {
    fs::read_to_string(path)?
        .trim()
        .parse()
        .map_err(|e| Error::new("brightness", e))
}
// A ddcutil DSA hint is only useful for narrowing discovery. Never address a
// bus by a cached number or a one-byte checksum. Keep full EDID matching, and
// repeat normal discovery if the monitor moved or filtering is unsupported.
fn display_hint(report: &str, check: u8) -> Option<u32> {
    let mut lines = report.lines();
    if lines.next()?.trim() != "FORMAT 2" {
        return None;
    }
    let mut candidates = lines.filter_map(|row| {
        let mut fields = row.split_whitespace();
        let bus = fields.next()?.strip_prefix("i2c-")?.parse::<u32>().ok()?;
        (u8::from_str_radix(fields.next()?, 16).ok()? == check).then_some(bus)
    });
    let candidate = candidates.next()?;
    candidates.next().is_none().then_some(candidate)
}

fn excluded_buses(root: &Path, edid: &str) -> Option<Vec<u32>> {
    let report = cache_dir()?.join("ddcutil/dsa");
    let hint = display_hint(
        &fs::read_to_string(report).ok()?,
        u8::from_str_radix(edid.get(254..)?, 16).ok()?,
    )?;
    let mut buses: Vec<u32> = fs::read_dir(root.join("i2c-dev"))
        .ok()?
        .flatten()
        .filter_map(|entry| {
            entry
                .file_name()
                .to_str()?
                .strip_prefix("i2c-")?
                .parse()
                .ok()
        })
        .collect();
    if !buses.contains(&hint) || buses.len() > 64 {
        return None;
    }
    buses.retain(|bus| *bus != hint);
    Some(buses)
}
fn ddc(address: &Address, args: &[&str]) -> Result<String> {
    if let Address::Edid(_, skip) = address
        && !skip.is_empty()
        && let Ok(response) = invoke_ddc(address, args, skip)
    {
        return Ok(response);
    }
    invoke_ddc(address, args, &[])
}
fn invoke_ddc(address: &Address, args: &[&str], skip: &[u32]) -> Result<String> {
    let mut cmd = Command::new("timeout");
    cmd.args(["5", "ddcutil", "--terse", "--skip-ddc-checks"]);
    match address {
        Address::Bus(bus) => cmd.args(["--bus", &bus.to_string()]),
        Address::Edid(edid, _) => cmd.args(["--edid", edid]),
    };
    for bus in skip {
        cmd.arg(format!("--ignore-bus={bus}"));
    }
    let out = cmd.args(args).output()?;
    if !out.status.success() {
        return Err(Error::new(
            "brightness",
            format!("DDC/CI {}: {}", args[0], out.status),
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
                let read = || parse_vcp(&ddc(bus, &["getvcp", "10"])?);
                read().or_else(|_| {
                    std::thread::sleep(std::time::Duration::from_millis(200));
                    read()
                })
            }
        }
    }
    fn measure(&self) -> Result<(u32, u32)> {
        let (current, max) = self.read()?;
        if max == 0 || current > max {
            return Err(Error::new("brightness", "Invalid range"));
        }
        Ok((percent(current, max), max))
    }

    fn set(&self, target: u32, max: u32) -> Result<u32> {
        let value = native_level(target, max);
        match self {
            Self::Panel(dir) => {
                fs::write(dir.join("brightness"), value.to_string())?;
                Ok(self.measure()?.0)
            }
            Self::Ddc(address) => {
                // One verified transaction. Only delayed monitors need a second read.
                if let Err(error) = ddc(address, &["setvcp", "10", &value.to_string(), "--verify"])
                {
                    std::thread::sleep(std::time::Duration::from_millis(200));
                    if self.read()?.0 != value {
                        return Err(error);
                    }
                }
                Ok(percent(value, max))
            }
        }
    }
}
fn native_level(target: u32, max: u32) -> u32 {
    ((u64::from(max) * u64::from(target) + 50) / 100).max(1) as u32
}
fn percent(current: u32, max: u32) -> u32 {
    ((u64::from(current) * 100 + u64::from(max) / 2) / u64::from(max)) as u32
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

// A driver may not expose a bus link. Let ddcutil select by the unique
// EDID block instead of a separate full detect on every movement.
fn unique_edid(root: &Path, path: &Path) -> Option<Address> {
    use std::fmt::Write;
    let bytes = fs::read(path.join("edid")).ok()?;
    let block = bytes.get(..128)?;
    for entry in fs::read_dir(root.join("drm")).ok()?.flatten() {
        if entry.path() != path
            && fs::read(entry.path().join("edid"))
                .is_ok_and(|other| other.get(..128) == Some(block))
        {
            return None;
        }
    }
    let mut hex = String::with_capacity(256);
    for byte in block {
        write!(hex, "{byte:02x}").ok()?;
    }
    let skip = excluded_buses(root, &hex).unwrap_or_default();
    Some(Address::Edid(hex, skip))
}

fn devices(root: &Path, target: Option<&str>) -> Vec<(String, Device)> {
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
    if !list.is_empty()
        && target.is_some_and(|id| id.starts_with("eDP-") || id.starts_with("LVDS-"))
    {
        return list;
    }
    for entry in fs::read_dir(root.join("drm"))
        .into_iter()
        .flatten()
        .flatten()
    {
        let path = entry.path();
        let name = entry.file_name().to_string_lossy().into_owned();
        if target.is_some_and(|id| id != name && !connector_matches(&name, id)) {
            continue;
        }
        if !fs::read_to_string(path.join("status")).is_ok_and(|s| s.trim() == "connected") {
            continue;
        }
        let bus = fs::canonicalize(path.join("ddc"))
            .ok()
            .and_then(|link| {
                link.file_name()?
                    .to_str()?
                    .strip_prefix("i2c-")?
                    .parse()
                    .ok()
            })
            .map(Address::Bus)
            .or_else(|| unique_edid(root, &path))
            .or_else(|| {
                fallback
                    .get_or_insert_with(detect)
                    .iter()
                    .find(|(connector, _)| connector == &name)
                    .map(|(_, bus)| Address::Bus(*bus))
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
    let lock = open_lock(&dir)?;
    lock.try_lock().map_err(|e| Error::new("brightness", e))?;
    let root = Path::new("/sys/class");
    let all = devices(root, Some(output));
    let (id, device) = resolve(&all, output)?;
    let (level, max) = device.measure()?;
    let next = if up {
        (level + 5).min(100)
    } else {
        level.saturating_sub(5).max(1)
    };
    let actual = if next == level {
        level
    } else {
        device.set(next, max)?
    };
    let mut reply = confirmed(id, actual, identity(root, id).map(|key| (key, max)));
    reply["output"] = json!(output);
    Ok(reply)
}

fn resolve<'a>(all: &'a [(String, Device)], target: &str) -> Result<&'a (String, Device)> {
    if let Some(device) = all.iter().find(|(name, _)| name == target) {
        return Ok(device);
    }
    let ambiguous = || Error::new("brightness", "Ambiguous output, specify the device ID");
    if target.starts_with("eDP-") || target.starts_with("LVDS-") {
        let mut panels = all.iter().filter(|(_, d)| matches!(d, Device::Panel(_)));
        if let Some(panel) = panels.next() {
            return if panels.next().is_some() {
                Err(ambiguous())
            } else {
                Ok(panel)
            };
        }
    }
    let mut matches = all
        .iter()
        .filter(|(name, _)| connector_matches(name, target));
    let selected = matches
        .next()
        .ok_or_else(|| Error::new("brightness", "Unknown device"))?;
    if matches.next().is_some() {
        return Err(ambiguous());
    }
    Ok(selected)
}

fn open_lock(dir: &Path) -> Result<fs::File> {
    Ok(fs::File::options()
        .create(true)
        .truncate(false)
        .write(true)
        .open(dir.join("hoshira-brightness.lock"))?)
}

pub fn run(change: Option<(&str, &str)>) -> Result<Value> {
    // Serialize cache updates with keyboard shortcuts and concurrent CLI calls.
    let lock = config::absolute("XDG_RUNTIME_DIR")
        .map(|dir| open_lock(&dir))
        .transpose()?;
    if let Some(file) = &lock {
        file.lock()?;
    }
    run_at(Path::new("/sys/class"), change)
}

fn run_at(root: &Path, change: Option<(&str, &str)>) -> Result<Value> {
    let devices = devices(root, change.map(|(id, _)| id));
    if let Some((id, raw)) = change {
        let percent = raw
            .parse::<u32>()
            .ok()
            .filter(|p| (1..=100).contains(p))
            .ok_or_else(|| Error::new("invalid_value", "Expected 1..100"))?;
        let (name, device) = resolve(&devices, id)?;
        let key = identity(root, name);
        let max = match key.and_then(|k| cached_max(name, k)) {
            Some(max) => {
                if let Device::Ddc(address) = device
                    && std::env::var("HOSHIRA_BRIGHTNESS_DRAG").as_deref() == Ok("1")
                {
                    let value = native_level(percent, max);
                    // A preview never updates the cache. Reduce the post-write
                    // sleep here only. The final set uses normal monitor timing.
                    if ddc(
                        address,
                        &[
                            "--sleep-multiplier=0.2",
                            "setvcp",
                            "10",
                            &value.to_string(),
                            "--noverify",
                        ],
                    )
                    .is_ok()
                    {
                        return Ok(
                            json!({"ok":true,"v":1,"id":name,"level":percent,"preview":true}),
                        );
                    }
                }
                max
            }
            None => device.measure()?.1,
        };
        return Ok(confirmed(
            name,
            device.set(percent, max)?,
            key.map(|k| (k, max)),
        ));
    }
    let levels: Vec<_> = devices
        .iter()
        .filter_map(|(id, d)| {
            d.measure().ok().map(|(level, max)| Reading {
                id: id.clone(),
                level,
                range: identity(root, id).map(|k| (k, max)),
            })
        })
        .collect();
    if let Some(path) = cache_path() {
        let _ = cache_readings(&path, &levels);
    }
    let public: Vec<_> = levels
        .iter()
        .map(|r| json!({"id":r.id,"level":r.level}))
        .collect();
    Ok(json!({"ok":true,"v":1,"devices":public}))
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn cache_preserves_other_displays() {
        let dir = std::env::temp_dir().join(format!("hoshira-brightness-{}", std::process::id()));
        let path = dir.join("levels.json");
        remember(&path, "card2-DP-3", 45, None).unwrap();
        remember(&path, "card2-DP-4", 60, None).unwrap();
        remember(&path, "card2-DP-3", 70, None).unwrap();
        let rows: Value = serde_json::from_slice(&fs::read(&path).unwrap()).unwrap();
        assert_eq!(
            rows,
            json!([{"id":"card2-DP-3","level":70},{"id":"card2-DP-4","level":60}])
        );
        fs::remove_file(path).unwrap();
        fs::remove_dir(dir).unwrap();
    }

    #[test]
    fn only_a_unique_dsa_hint_can_narrow_edid_discovery() {
        let report = "FORMAT 2\n* DEV EC C I L Values\ni2c-14 2e 6 3 10\ni2c-15 95 0 3 5\n";
        assert_eq!(display_hint(report, 0x2e), Some(14));
        assert_eq!(display_hint(report, 0x95), Some(15));
        assert_eq!(display_hint(report, 0xf1), None);
        assert_eq!(display_hint(&format!("{report}i2c-17 2E 0 1"), 0x2e), None);
        assert_eq!(display_hint("FORMAT 1\ni2c-15 95", 0x95), None);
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
    fn exact_panel_and_ambiguous_output() {
        let all = vec![
            ("card2-DP-3".into(), Device::Ddc(Address::Bus(1))),
            ("card3-DP-3".into(), Device::Ddc(Address::Bus(2))),
            ("card2-eDP-1".into(), Device::Ddc(Address::Bus(3))),
            ("intel_backlight".into(), Device::Panel(PathBuf::new())),
        ];
        assert!(resolve(&all, "DP-3").is_err());
        assert_eq!(resolve(&all, "card3-DP-3").unwrap().0, "card3-DP-3");
        assert_eq!(resolve(&all, "eDP-1").unwrap().0, "intel_backlight");
        assert!(resolve(&all, "DP-8").is_err());
    }
    #[test]
    fn active_output_and_duplicate_edids() {
        let dir = std::env::temp_dir().join(format!("hoshira-edid-{}", std::process::id()));
        let a = dir.join("drm/card2-DP-3");
        let b = dir.join("drm/card2-DP-4");
        for connector in [&a, &b] {
            fs::create_dir_all(connector).unwrap();
            fs::write(connector.join("status"), "connected").unwrap();
        }
        fs::write(a.join("edid"), [1_u8; 128]).unwrap();
        fs::write(b.join("edid"), [2_u8; 128]).unwrap();
        let devices = devices(&dir, Some("DP-3"));
        assert_eq!(devices.len(), 1);
        assert_eq!(resolve(&devices, "DP-3").unwrap().0, "card2-DP-3");
        assert!(resolve(&devices, "DP-4").is_err());
        assert!(matches!(devices[0].1, Device::Ddc(Address::Edid(..))));
        fs::write(b.join("edid"), [1_u8; 128]).unwrap();
        assert!(unique_edid(&dir, &a).is_none());
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn drag_preserves_verified_cache_and_matches_edid() {
        use std::os::unix::fs::PermissionsExt;
        // Only the child has a synthetic cache and a PATH with no real ddcutil.
        let root = std::env::temp_dir().join(format!("hoshira-ddc-{}", std::process::id()));
        if std::env::var("HOSHIRA_TEST_DDC_CHILD").as_deref() != Ok("1") {
            fs::create_dir(&root).unwrap();
            let bin = root.join("bin");
            fs::create_dir(&bin).unwrap();
            std::os::unix::fs::symlink("/usr/bin/timeout", bin.join("timeout")).unwrap();
            let status = Command::new(std::env::current_exe().unwrap())
                .args([
                    "--exact",
                    "brightness::tests::drag_preserves_verified_cache_and_matches_edid",
                ])
                .env_clear()
                .env("PATH", &bin)
                .env("XDG_CACHE_HOME", &root)
                .env("HOSHIRA_TEST_DDC_CHILD", "1")
                .env("HOSHIRA_BRIGHTNESS_DRAG", "1")
                .status()
                .unwrap();
            fs::remove_dir_all(root).unwrap();
            assert!(status.success());
            return;
        }
        let root = cache_dir().unwrap();
        assert_eq!(
            std::env::var_os("PATH").unwrap(),
            root.join("bin").as_os_str()
        );
        let bin = root.join("bin");
        let stub = bin.join("ddcutil");
        fs::write(
            &stub,
            r#"#!/bin/sh
echo "$*" >>"$XDG_CACHE_HOME/calls"
case "$*" in
    *--ignore-bus=14*) exit 1 ;;
    *getvcp*) echo 'VCP 10 C 20 200' ;;
esac
"#,
        )
        .unwrap();
        fs::set_permissions(stub, fs::Permissions::from_mode(0o700)).unwrap();
        let id = "card2-DP-3";
        let drm = root.join("drm").join(id);
        for dir in [
            &drm,
            &root.join("i2c-dev/i2c-14"),
            &root.join("i2c-dev/i2c-15"),
            &root.join("ddcutil"),
        ] {
            fs::create_dir_all(dir).unwrap();
        }
        fs::write(root.join("ddcutil/dsa"), "FORMAT 2\ni2c-14 2e\ni2c-15 95\n").unwrap();
        fs::write(drm.join("edid"), [46u8; 128]).unwrap();
        fs::write(drm.join("status"), "connected").unwrap();
        let path = cache_path().unwrap();
        remember(&path, id, 10, Some((identity(&root, id).unwrap(), 200))).unwrap();
        let before = fs::read(&path).unwrap();
        let result = run_at(&root, Some(("DP-3", "45"))).unwrap();
        assert_eq!(result["preview"], true);
        assert_eq!(fs::read(&path).unwrap(), before);
        fs::write(drm.join("edid"), [149u8; 128]).unwrap();
        let final_result = run_at(&root, Some(("DP-3", "60"))).unwrap();
        assert_eq!(final_result["level"], 60);
        assert!(final_result.get("preview").is_none());
        let calls = fs::read_to_string(root.join("calls")).unwrap();
        let lines: Vec<_> = calls.lines().collect();
        assert!(lines[0].contains("--edid 2e2e") && lines[0].contains("setvcp 10 90 --noverify"));
        assert!(lines[0].contains("--ignore-bus=15"));
        assert!(lines[1].contains("--ignore-bus=14"));
        assert!(!lines[2].contains("--ignore-bus"));
        assert!(lines[1].contains("--edid 9595") && lines[1].contains("getvcp 10"));
        assert!(lines.last().unwrap().contains("setvcp 10 120 --verify"));
    }
    #[test]
    fn levels() {
        assert_eq!(parse_vcp("VCP 10 C 35 100\n").unwrap(), (35, 100));
        assert!(parse_vcp("VCP 10 ERR").is_err());
        let path = std::env::temp_dir().join(format!("hoshira-light-{}", std::process::id()));
        fs::create_dir(&path).unwrap();
        fs::write(path.join("brightness"), "40").unwrap();
        fs::write(path.join("max_brightness"), "200").unwrap();
        let panel = Device::Panel(path.clone());
        assert_eq!(panel.measure().unwrap().0, 20);
        assert_eq!(panel.set(65, 200).unwrap(), 65);
        fs::remove_dir_all(path).unwrap()
    }
}
