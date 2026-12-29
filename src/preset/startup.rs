//! One-shot launches for startup entries and application shortcuts.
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

pub(super) const HELPER: &str = "~/.local/bin/hoshira";

pub(super) fn is_startup(args: &[String]) -> bool {
    matches!(args, [bin, op, ..]
        if bin == HELPER && op == "startup")
}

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
            || is_startup(&args)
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
    let id = place(command, &launch.workspace, false)?;
    Ok(json!({"ok":true,"v":1,"window":id.to_string()}))
}

fn recent_window(windows: &Value, app: &str) -> Option<String> {
    windows
        .as_array()?
        .iter()
        .filter_map(|win| {
            if !win["app_id"].as_str()?.eq_ignore_ascii_case(app) {
                return None;
            }
            let time = &win["focus_timestamp"];
            Some((
                win["is_focused"] == true,
                time["secs"].as_u64(),
                time["nanos"].as_u64(),
                win["id"].as_u64()?,
            ))
        })
        .max()
        .map(|(_, _, _, id)| id.to_string())
}

fn check_launch(status: std::process::ExitStatus) -> Result<()> {
    if status.success() {
        Ok(())
    } else {
        Err(Error::new(
            "launch",
            "Проверьте, что приложение установлено и доступно в меню.",
        ))
    }
}

pub(crate) fn open_app(args: &[&str]) -> Result<Value> {
    let usage = || {
        Error::new(
            "usage",
            "hoshira open-app DESKTOP_ID [--focus] [--workspace NAME]",
        )
    };
    let (&app, mut rest) = args.split_first().ok_or_else(usage)?;
    if app.is_empty()
        || app.starts_with('-')
        || app.contains('/')
        || app.chars().any(char::is_control)
        || app.len() > 247
    {
        return Err(usage());
    }
    let mut focus = false;
    let mut workspace = None;
    while !rest.is_empty() {
        match rest {
            ["--focus", tail @ ..] if !focus => {
                focus = true;
                rest = tail;
            }
            ["--workspace", name, tail @ ..]
                if workspace.is_none()
                    && !name.is_empty()
                    && !name.starts_with("--")
                    && name.trim() == *name
                    && name.len() <= 4096
                    && !name.chars().any(char::is_control) =>
            {
                workspace = Some(*name);
                rest = tail;
            }
            _ => return Err(usage()),
        }
    }
    if crate::compositor::umbriel() {
        if workspace.is_some() {
            return Err(Error::new(
                "unsupported",
                "Размещение нового окна недоступно в Umbriel",
            ));
        }
        if focus {
            // ID Umbriel живут в таблице Core. Выбираем окно в порядке последнего фокуса.
            let reply = crate::ipc::call(json!({"v":1,"op":"desktop"}))?;
            let desktop = &reply["desktop"];
            if reply["compositor"] != "umbriel" || desktop.is_null() {
                return Err(Error::new(
                    "unavailable",
                    "Нет данных рабочего стола Umbriel",
                ));
            }
            let windows = desktop["windows"].as_array().map_or(&[][..], Vec::as_slice);
            if let Some(id) = desktop["recent_windows"]
                .as_array()
                .into_iter()
                .flatten()
                .find(|id| {
                    windows.iter().any(|w| {
                        w["id"] == **id
                            && w["app_id"]
                                .as_str()
                                .is_some_and(|a| a.eq_ignore_ascii_case(app))
                    })
                })
            {
                let result = crate::ipc::call(json!({"v":1,"op":"focus","kind":"window","id":id}))?;
                if result["ok"] != true {
                    return Ok(result);
                }
                return Ok(json!({"ok":true,"v":1,"focused":true,"window":id}));
            }
        }
    } else if focus
        && absolute("NIRI_SOCKET").is_some()
        && let Some(id) = recent_window(&niri::query("Windows")?, app)
    {
        niri::focus(niri::Target::Window, &id)?;
        return Ok(json!({"ok":true,"v":1,"focused":true,"window":id}));
    }
    let mut command = Command::new("gtk-launch");
    command.arg(format!("{app}.desktop")).stdout(Stdio::null());
    let window = if let Some(name) = workspace {
        Some(place(command, name, true)?.to_string())
    } else {
        check_launch(command.status()?)?;
        None
    };
    Ok(json!({"ok":true,"v":1,"focused":false,"window":window}))
}

fn place(mut command: Command, workspace: &str, wait_launcher: bool) -> Result<u64> {
    // Subscribe before spawning, even if the core is still starting. Failure
    // to place an application must not suppress the launch or steal focus.
    let socket = absolute("NIRI_SOCKET").ok_or_else(|| Error::new("niri", "Нет соединения с Niri"));
    let stream =
        socket.and_then(|path| niri::request(&path, json!("EventStream")).map(|s| (path, s)));
    let mut child = command.process_group(0).stdout(Stdio::null()).spawn()?;
    if wait_launcher {
        check_launch(child.wait()?)?;
    }
    let (path, events) = stream?;
    let id = wait_for_window(events, child.id());
    let _ = child.try_wait();
    let id = id?;
    niri::request(
        &path,
        json!({"Action":{"MoveWindowToWorkspace":{
            "window_id": id, "reference":{"Name":workspace}, "focus": false
        }}}),
    )?;
    Ok(id)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn focus_prefers_active_then_recent_without_partial_matches() {
        let mut windows = json!([
            {"id":1,"app_id":"kitty","is_focused":true},
            {"id":2,"app_id":"Kitty","focus_timestamp":{"secs":3,"nanos":9}},
            {"id":3,"app_id":"kitty","focus_timestamp":{"secs":3,"nanos":5}},
            {"id":4,"app_id":"kitty-other","focus_timestamp":{"secs":10,"nanos":0}}
        ]);
        assert_eq!(recent_window(&windows, "kitty").as_deref(), Some("1"));
        windows[0]["is_focused"] = json!(false);
        assert_eq!(recent_window(&windows, "kitty").as_deref(), Some("2"));
        assert_eq!(recent_window(&windows, "kit"), None);
    }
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
