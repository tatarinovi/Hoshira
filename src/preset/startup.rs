//! A short-lived launcher for entries that need placement, a delay or network.
use super::{Error, Result, Value, absolute, invalid, json};
use crate::niri;
use serde::{Deserialize, Serialize};
use std::{
    collections::{BTreeMap, HashSet},
    fs,
    io::{BufRead, BufReader},
    os::unix::{net::UnixStream, process::CommandExt},
    process::{Command, Stdio},
    thread,
    time::{Duration, Instant},
};

pub(super) const HELPER: &str = "~/.local/bin/sorae";

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Launch {
    pub command: String,
    pub shell: bool,
    pub workspace: String,
    pub app_id: String,
    pub delay: u16,
    pub network: bool,
}

impl Launch {
    pub fn from_value(value: Value) -> Result<Self> {
        let launch: Self = serde_json::from_value(value).map_err(|_| invalid())?;
        let valid = |s: &str| s.len() <= 4096 && !s.chars().any(char::is_control);
        if launch.delay > 300
            || !valid(&launch.workspace)
            || launch.workspace.trim() != launch.workspace
            || !valid(&launch.app_id)
            || !valid(&launch.command)
            || launch.command.trim().is_empty()
        {
            return Err(invalid());
        }
        Ok(launch)
    }

    pub fn argv(&self) -> Result<Vec<String>> {
        if self.shell {
            return Ok(vec!["sh".into(), "-c".into(), self.command.clone()]);
        }
        let args: Vec<String> = serde_json::from_str(&self.command).map_err(|_| {
            Error::new("invalid_value", r#"Для прямого запуска нужен список аргументов JSON, например ["kitty", "-e", "fish"]."#)
        })?;
        if args.first().is_none_or(|s| s.trim().is_empty())
            || args.iter().any(|arg| arg.chars().any(char::is_control))
            || matches!(args.as_slice(), [bin, op, ..] if bin == HELPER && op == "startup")
        {
            return Err(invalid());
        }
        Ok(args)
    }
}

// Count dangling references even on disabled entries. The caller holds the
// preset directory lock while checking and committing both sides.
pub(super) fn orphans(config: &str, startup: &str) -> Result<BTreeMap<String, usize>> {
    let desks = super::entries::read(config, "workspaces")?;
    let names = desks
        .as_array()
        .ok_or_else(invalid)?
        .iter()
        .filter_map(|row| row["name"].as_str())
        .collect::<HashSet<_>>();
    let entries = super::entries::read(startup, "autostart")?;
    let mut missing = BTreeMap::new();
    for row in entries.as_array().ok_or_else(invalid)? {
        if let Some(name) = row["workspace"].as_str()
            && !name.is_empty()
            && !names.contains(name)
        {
            *missing.entry(name.to_string()).or_default() += 1;
        }
    }
    Ok(missing)
}

fn belongs(pid: u32, leader: u32) -> bool {
    if pid == leader {
        return true;
    }
    // gtk-launch exits after spawning its child. A dedicated process group
    // survives that exit and uniquely identifies our launch, unlike app-id.
    let Ok(stat) = fs::read_to_string(format!("/proc/{pid}/stat")) else {
        return false;
    };
    stat.rsplit_once(')')
        .and_then(|(_, s)| s.split_whitespace().nth(2))
        .and_then(|n| n.parse::<u32>().ok())
        == Some(leader)
}

fn window(event: &Value, leader: u32) -> Option<u64> {
    let win = event.pointer("/WindowOpenedOrChanged/window")?;
    let pid = u32::try_from(win["pid"].as_u64()?).ok()?;
    if !belongs(pid, leader) {
        return None;
    }
    win["id"].as_u64()
}

fn wait_for_window(mut events: BufReader<UnixStream>, leader: u32) -> Result<u64> {
    let deadline = Instant::now() + Duration::from_secs(20);
    let mut line = String::new();
    while Instant::now() < deadline {
        events.get_ref().set_read_timeout(Some(
            deadline
                .saturating_duration_since(Instant::now())
                .max(Duration::from_millis(1)),
        ))?;
        line.clear();
        if !matches!(events.read_line(&mut line), Ok(1..)) {
            break;
        }
        if let Ok(event) = serde_json::from_str(&line)
            && let Some(id) = window(&event, leader)
        {
            return Ok(id);
        }
    }
    Err(Error::new(
        "startup_window",
        "Окно запущенной программы не найдено. Другие окна не перемещены.",
    ))
}

pub(crate) fn run(raw: &str) -> Result<Value> {
    let launch = Launch::from_value(serde_json::from_str(raw).map_err(|_| invalid())?)?;
    let args = launch.argv()?;
    if launch.network
        && !Command::new("nm-online")
            .args(["-q", "-t", "45"])
            .status()
            .is_ok_and(|s| s.success())
    {
        return Err(Error::new(
            "network",
            "Нет подключения к сети или недоступен nm-online. Запуск пропущен.",
        ));
    }
    thread::sleep(Duration::from_secs(launch.delay.into()));
    // Match Niri's expansion of ~/ for the executable only. No shell is
    // involved for argument arrays, including arguments with $ or spaces.
    let mut command = if let Some(relative) = args[0].strip_prefix("~/") {
        Command::new(
            absolute("HOME")
                .ok_or_else(invalid)?
                .join(relative.trim_start_matches('/')),
        )
    } else {
        Command::new(&args[0])
    };
    command.args(&args[1..]);
    if launch.workspace.is_empty() {
        return Err(command.exec().into());
    }
    // Subscribe before spawning, even if the core is still starting. Failure
    // to place an application must not suppress the launch or steal focus.
    let socket = absolute("NIRI_SOCKET").ok_or_else(|| Error::new("niri", "Нет соединения с Niri"));
    let stream =
        socket.and_then(|path| niri::request(&path, json!("EventStream")).map(|s| (path, s)));
    let mut child = command.process_group(0).stdout(Stdio::null()).spawn()?;
    let (path, events) = stream?;
    let id = wait_for_window(events, child.id());
    let _ = child.try_wait();
    let id = id?;
    niri::request(
        &path,
        json!({"Action":{"MoveWindowToWorkspace":{
            "window_id": id, "reference":{"Name":launch.workspace}, "focus": false
        }}}),
    )?;
    Ok(json!({"ok":true,"v":1,"window":id.to_string()}))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn only_a_new_window_from_our_launch_is_eligible() {
        let leader = std::process::id();
        let event = |pid| json!({"WindowOpenedOrChanged":{"window":{"app_id":"org.quickshell","id":9,"pid":pid}}});
        assert_eq!(window(&event(leader), leader), Some(9));
        assert_eq!(window(&event(0), leader), None);
        assert_eq!(
            window(
                &json!({"WindowsChanged":{"windows":[{"pid":leader,"id":5}]}}),
                leader
            ),
            None
        );
    }
}
