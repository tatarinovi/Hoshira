//! On-demand only. Never read journals, environment or command-line arguments.
use crate::i18n as tr;
use serde_json::{Value, json};
use std::{
    collections::HashMap,
    fs,
    path::{Component, Path, PathBuf},
    process::Command,
    time::{Duration, Instant},
};

const USER: &[(&str, &str, &str)] = &[
    ("hoshira-core.service", tr::SERVICE_CORE, "shell"),
    ("hoshira-ui.service", tr::SERVICE_UI, "shell"),
    ("yandex-music.service", tr::SERVICE_MUSIC, "external"),
    ("hoshira-connect.service", "Hoshira Connect", "modules"),
    ("rawline.service", "Rawline", "external"),
];
const SYSTEM: &[(&str, &str, &str)] = &[
    ("sakura.service", "Sakura", "external"),
    ("ngatetun.service", "NGate TUN", "external"),
];
const HELPERS: &[(&str, &str)] = &[
    ("hoshira-motion", tr::SERVICE_POINTER),
    ("hoshira-naomi-3d", tr::SERVICE_RENDERER),
];

fn query(scope: &str, units: &[(&str, &str, &str)]) -> String {
    Command::new("timeout")
        .args([
            "5",
            "systemctl",
            scope,
            "show",
            "--no-pager",
            "--property=Id,LoadState,ActiveState,Result,UnitFileState,ControlGroup",
        ])
        .args(units.iter().map(|u| u.0))
        .output()
        .map(|o| String::from_utf8_lossy(&o.stdout).into_owned())
        .unwrap_or_default()
}

fn group_path(group: &str, unit: &str) -> Option<PathBuf> {
    let relative = Path::new(group).strip_prefix("/").ok()?;
    if !relative
        .components()
        .all(|c| matches!(c, Component::Normal(_)))
        || relative.file_name()? != unit
    {
        return None;
    }
    Some(Path::new("/sys/fs/cgroup").join(relative))
}

struct Service {
    row: Value,
    group: Option<PathBuf>,
}

fn parse(text: &str, units: &[(&str, &str, &str)], scope: &str) -> Vec<Service> {
    let rows: Vec<HashMap<_, _>> = text
        .split("\n\n")
        .map(|group| group.lines().filter_map(|l| l.split_once('=')).collect())
        .collect();
    let mut services = Vec::with_capacity(units.len());
    for &(unit, title, category) in units {
        let row = rows.iter().find(|r| r.get("Id") == Some(&unit));
        let field = |key| row.and_then(|r| r.get(key).copied()).unwrap_or("");
        let state = match (field("LoadState"), field("ActiveState")) {
            ("not-found", _) => "missing",
            (
                _,
                s
                @ ("active" | "inactive" | "failed" | "activating" | "deactivating" | "reloading"),
            ) => s,
            _ => "unknown",
        };
        let enabled = field("UnitFileState");
        let restartable = scope == "user"
            && matches!(unit, "hoshira-connect.service" | "yandex-music.service")
            && field("LoadState") == "loaded"
            && !enabled.starts_with("masked")
            && matches!(state, "active" | "failed");
        services.push(Service {
            row: json!({
                "unit": unit, "title": title, "category": category, "scope": scope,
                "state": state, "result": field("Result"), "enabled": enabled,
                "restartable": restartable
            }),
            group: group_path(field("ControlGroup"), unit),
        });
    }
    services
}

fn usage(path: &Path) -> Option<u64> {
    fs::read_to_string(path.join("cpu.stat"))
        .ok()?
        .lines()
        .find_map(|line| line.strip_prefix("usage_usec ")?.parse().ok())
}

fn percent(before: Option<u64>, after: Option<u64>, micros: f64) -> Option<f64> {
    let delta = after?.checked_sub(before?)?;
    (micros > 0.).then(|| (delta as f64 * 1000. / micros).round() / 10.)
}

#[derive(Default)]
struct Helpers {
    available: bool,
    processes: HashMap<(String, u32, u64), (u64, u64)>,
}

// Only inspect members of the UI service. The kernel's comm truncates long names.
// Match the executable basename, and use start time to protect against PID reuse.
fn helpers(group: &Path, procfs: &Path) -> Helpers {
    let Ok(pids) = fs::read_to_string(group.join("cgroup.procs")) else {
        return Helpers::default();
    };
    let mut result = Helpers {
        available: true,
        ..Helpers::default()
    };
    for pid in pids.lines().filter_map(|s| s.parse::<u32>().ok()) {
        let path = procfs.join(pid.to_string());
        let Ok(exe) = fs::read_link(path.join("exe")) else {
            if path.exists() {
                result.available = false;
            }
            continue;
        };
        let Some(name) = exe.file_name().and_then(|n| n.to_str()) else {
            continue;
        };
        let name = name.strip_suffix(" (deleted)").unwrap_or(name);
        if !HELPERS.iter().any(|h| h.0 == name) {
            continue;
        }
        let Some((start, ticks, pages)) = crate::processes::counters(&path) else {
            result.available = false;
            continue;
        };
        result
            .processes
            .insert((name.into(), pid, start), (ticks, pages));
    }
    result
}

fn helper_rows(
    before: &Helpers,
    after: &Helpers,
    micros: f64,
    hz: Option<f64>,
    ui_state: &str,
) -> Vec<Value> {
    let mut rows = Vec::with_capacity(HELPERS.len());
    for &(unit, title) in HELPERS {
        let matching = after.processes.iter().filter(|(key, _)| key.0 == unit);
        let count = matching.clone().count();
        let state = if count > 0 {
            "active"
        } else if after.available || matches!(ui_state, "inactive" | "missing" | "failed") {
            "inactive"
        } else {
            "unknown"
        };
        let memory = (count > 0).then(|| {
            matching.clone().map(|(_, v)| v.1).sum::<u64>() * crate::processes::page_bytes()
        });
        let cpu = hz.filter(|_| count > 0).and_then(|hz| {
            let delta = matching.clone().try_fold(0u64, |total, (key, value)| {
                total.checked_add(value.0.checked_sub(before.processes.get(key)?.0)?)
            })?;
            percent(Some(0), Some((delta as f64 * 1e6 / hz) as u64), micros)
        });
        rows.push(json!({
            "unit": unit, "title": title, "state": state, "scope": "process",
            "category": "modules", "restartable": false, "parent": "hoshira-ui.service",
            "process_count": count, "cpu_percent": cpu, "memory_bytes": memory,
            "enabled": "", "result": ""
        }));
    }
    rows
}

pub fn report() -> Value {
    let (user, system) = std::thread::scope(|scope| {
        let system = scope.spawn(|| query("--system", SYSTEM));
        (query("--user", USER), system.join().unwrap_or_default())
    });
    let mut services = parse(&user, USER, "user");
    let available = services.iter().any(|s| s.row["state"] != "unknown");
    services.extend(parse(&system, SYSTEM, "system"));
    let ui = services
        .iter()
        .find(|s| s.row["unit"] == "hoshira-ui.service")
        .unwrap();
    let sample = || {
        ui.group
            .as_deref()
            .map(|g| helpers(g, Path::new("/proc")))
            .unwrap_or_default()
    };
    let hz = ui.group.as_ref().and_then(|_| {
        let out = Command::new("getconf").arg("CLK_TCK").output().ok()?;
        String::from_utf8(out.stdout)
            .ok()?
            .trim()
            .parse::<u32>()
            .ok()
            .filter(|n| *n > 0)
            .map(f64::from)
    });
    let start = Instant::now();
    let initial: Vec<_> = services
        .iter()
        .map(|s| s.group.as_deref().and_then(usage))
        .collect();
    let first = sample();
    if initial.iter().any(Option::is_some) || !first.processes.is_empty() {
        std::thread::sleep(Duration::from_millis(450));
    }
    let last = sample();
    let elapsed = start.elapsed().as_secs_f64() * 1e6;
    let children = helper_rows(
        &first,
        &last,
        elapsed,
        hz,
        ui.row["state"].as_str().unwrap_or_default(),
    );
    let mut rows = Vec::new();
    for (s, before) in services.into_iter().zip(initial) {
        let mut row = s.row;
        let group = s.group.as_deref();
        row["cpu_percent"] = json!(percent(before, group.and_then(usage), elapsed));
        row["memory_bytes"] = json!(group.and_then(|p| {
            fs::read_to_string(p.join("memory.current"))
                .ok()?
                .trim()
                .parse::<u64>()
                .ok()
        }));
        rows.push(row);
    }
    rows.extend(children);
    json!({"v":1,"ok":true,"available":available,"sample_ms":(elapsed/1000.).round() as u64,"services":rows})
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn distinguishes_missing_and_disconnected() {
        let rows = parse(
            "Id=yandex-music.service\nLoadState=not-found\nActiveState=inactive\n\nId=hoshira-core.service\nActiveState=failed\nResult=timeout\nSecret=not-public\n",
            USER,
            "user",
        );
        assert_eq!(rows[2].row["state"], "missing");
        assert_eq!(rows[0].row["result"], "timeout");
        assert_eq!(rows[1].row["state"], "unknown");
        assert!(!rows[0].row.to_string().contains("not-public"));
        assert!(rows.iter().all(|s| s.row["restartable"] == false));
    }
    #[test]
    fn only_allow_known_loaded_units() {
        let records = USER
            .iter()
            .map(|u| format!("Id={}\nLoadState=loaded\nActiveState=active", u.0))
            .collect::<Vec<_>>()
            .join("\n\n");
        let list = parse(&records, USER, "user");
        assert_eq!(
            list.iter().filter(|s| s.row["restartable"] == true).count(),
            2
        );
        assert!(
            parse(&records, USER, "system")
                .iter()
                .all(|s| s.row["restartable"] == false)
        );
        assert!(group_path("/../../hoshira-ui.service", "hoshira-ui.service").is_none());
        assert!(group_path("/app.slice/other.service", "hoshira-ui.service").is_none());
    }
    #[test]
    fn cpu_is_per_core_and_new_pids_are_unknown() {
        assert_eq!(percent(Some(300), Some(900), 300.), Some(200.));
        assert_eq!(percent(Some(900), Some(300), 300.), None);
        let mut before = Helpers::default();
        let mut after = Helpers::default();
        let key = ("hoshira-motion".to_string(), 7, 20);
        before.processes.insert(key.clone(), (10, 2));
        after.processes.insert(key.clone(), (20, 2));
        let row = helper_rows(&before, &after, 500000., Some(100.), "active");
        assert_eq!(row[0]["cpu_percent"], 20.);
        assert_eq!(row[1]["state"], "unknown");
        before.processes.clear();
        before.processes.insert((key.0, 7, 10), (5, 2));
        assert!(
            helper_rows(&before, &after, 500000., Some(100.), "active")[0]["cpu_percent"].is_null()
        );
    }
}
