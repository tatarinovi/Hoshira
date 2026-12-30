//! Local installation logic only. No service management over the public socket.
use crate::{
    compositor,
    config::{self, Error, Result, absolute},
    ipc,
};
use serde_json::{Value, json};
use std::{
    env, fs,
    os::unix::{fs::FileTypeExt, process::CommandExt},
    path::{Path, PathBuf},
    process::Command,
    thread,
    time::Duration,
};

fn invalid(message: &str) -> Error {
    Error::new("incompatible_release", message)
}

fn directory() -> Result<PathBuf> {
    Ok(env::current_exe()?.parent().unwrap().to_owned())
}

fn api(source: &str) -> Result<u32> {
    let mut values = source.lines().filter_map(|line| {
        line.trim()
            .strip_prefix("readonly property int requiredApi: ")
    });
    let number = values.next().and_then(|s| s.parse().ok());
    number
        .filter(|_| values.next().is_none())
        .ok_or_else(|| invalid("Не удалось определить API интерфейса"))
}

pub fn installed_ui_api() -> Option<u32> {
    ipc::REVISION?;
    let source = fs::read_to_string(directory().ok()?.join("ui/services/CoreLink.qml")).ok()?;
    api(&source).ok()
}

fn check(root: &Path) -> Result<&'static str> {
    let commit = ipc::REVISION.ok_or_else(|| invalid("Нужна сборка из tools/install-session"))?;
    if fs::read_to_string(root.join("revision"))?.trim() != commit
        || api(&fs::read_to_string(root.join("ui/services/CoreLink.qml"))?)? != ipc::UI_API
    {
        return Err(invalid("Ядро и интерфейс относятся к разным сборкам"));
    }
    if !Command::new("sha256sum")
        .current_dir(root)
        .args(["--check", "--strict", "--status", "SHA256SUMS"])
        .status()?
        .success()
    {
        return Err(invalid("Нарушена целостность выпуска Hoshira"));
    }
    if !Command::new(root.join("quickshell"))
        .arg("--private-check-compat")
        .output()?
        .status
        .success()
    {
        return Err(invalid("Версии Qt и Quickshell несовместимы"));
    }
    config::preflight()?;
    Ok(commit)
}

fn display() -> Result<String> {
    let display = env::var("WAYLAND_DISPLAY").unwrap_or_default();
    let runtime = absolute("XDG_RUNTIME_DIR").ok_or_else(|| invalid("Не задан XDG_RUNTIME_DIR"))?;
    if display.is_empty()
        || !fs::metadata(runtime.join(&display))?
            .file_type()
            .is_socket()
    {
        return Err(invalid("Нет сокета Wayland"));
    }
    Ok(display)
}

fn probe() -> Result<()> {
    display()?;
    if compositor::name() == "none" {
        return Err(invalid("Сеанс Niri, Biri или Umbriel не обнаружен"));
    }
    let deadline = std::time::Instant::now() + Duration::from_secs(5);
    loop {
        if compositor::probe().is_ok() {
            return Ok(());
        }
        if std::time::Instant::now() >= deadline {
            return Err(invalid("Нет ответа IPC текущего композитора"));
        }
        thread::sleep(Duration::from_millis(100));
    }
}

fn quoted(value: &str) -> Result<String> {
    if value.contains(['\r', '\n']) {
        return Err(invalid("Некорректный путь сеанса"));
    }
    Ok(format!(
        "\"{}\"",
        value.replace('\\', "\\\\").replace('"', "\\\"")
    ))
}

// Scope the environment to these two units. Never import a whole login into systemd.
pub fn prepare(restart: bool) -> Result<()> {
    if ipc::REVISION.is_none() {
        return Ok(());
    }
    let root = directory()?;
    check(&root)?;
    probe()?;
    let wayland = display()?;
    if let Ok(reply) = ipc::call(json!({"v":1,"op":"doctor"})) {
        let core = &reply["core"];
        if core["wayland"] != wayland
            || core["compositor"] != compositor::name()
            || (!restart && !matches_core(&root, core))
        {
            return Err(invalid("Уже работает другой сеанс или выпуск Hoshira"));
        }
    }
    let runtime = absolute("XDG_RUNTIME_DIR").unwrap();
    let mut file = String::new();
    for key in [
        "WAYLAND_DISPLAY",
        "DISPLAY",
        "XDG_CURRENT_DESKTOP",
        "XDG_SESSION_DESKTOP",
        "XDG_SESSION_TYPE",
        "XDG_CONFIG_HOME",
        "XDG_DATA_HOME",
        "XDG_STATE_HOME",
        "XDG_CACHE_HOME",
        "NIRI_SOCKET",
        "NIRI_CONFIG",
        "UMBRIEL_SOCKET",
        "UMBRIEL_CONFIG",
    ] {
        let value = match key {
            "NIRI_SOCKET" | "NIRI_CONFIG" if compositor::umbriel() => String::new(),
            "UMBRIEL_SOCKET" | "UMBRIEL_CONFIG" if !compositor::umbriel() => String::new(),
            "UMBRIEL_SOCKET" => compositor::umbriel_socket()?.to_string_lossy().into_owned(),
            _ => env::var(key).unwrap_or_default(),
        };
        file.push_str(&format!("{key}={}\n", quoted(&value)?));
    }
    let lock = fs::File::options()
        .create(true)
        .write(true)
        .truncate(false)
        .open(runtime.join("hoshira-session.lock"))?;
    lock.try_lock().map_err(|e| Error::new("busy", e))?;
    config::replace(&runtime.join("hoshira-session.env"), file.as_bytes())
}

fn matches_core(root: &Path, core: &Value) -> bool {
    let Some(pid) = core["pid"].as_u64() else {
        return false;
    };
    core["ui_api"] == ipc::UI_API
        && core["revision"] == json!(ipc::REVISION)
        && core["compositor"] == compositor::name()
        && core["wayland"] == json!(env::var("WAYLAND_DISPLAY").ok())
        && fs::read_link(format!("/proc/{pid}/exe")).is_ok_and(|p| p == root.join("hoshira"))
}

fn await_core(root: &Path) -> Result<Value> {
    for _ in 0..100 {
        if let Ok(reply) = ipc::call(json!({"v":1,"op":"doctor"})) {
            let core = &reply["core"];
            if !matches_core(root, core) {
                return Err(invalid("Запущено другое ядро Hoshira"));
            }
            if core["desktop_connected"] == true {
                return Ok(core.clone());
            }
        }
        thread::sleep(Duration::from_millis(100));
    }
    Err(invalid("Ядро не подтвердило подключение к рабочему столу"))
}

pub fn run(action: &str) -> Result<Value> {
    let root = directory()?;
    let commit = check(&root)?;
    let mut result = json!({"v":1,"ok":true,"revision":commit,"ui_api":ipc::UI_API});
    match action {
        "check" => (),
        "core" => {
            probe()?;
            ipc::run()?;
        }
        "ui" => {
            await_core(&root)?;
            let mut qs = Command::new(root.join("quickshell"));
            if root.join("hoshira-motion").is_file() {
                qs.env("HOSHIRA_MOTION_HELPER", root.join("hoshira-motion"));
            }
            return Err(qs
                .current_dir(&root)
                .args(["--no-duplicate", "-p"])
                .arg(root.join("ui"))
                .exec()
                .into());
        }
        "health" => {
            let core = await_core(&root)?;
            result["pid"] = core["pid"].clone();
            let deadline = std::time::Instant::now() + Duration::from_secs(14);
            while std::time::Instant::now() < deadline {
                let status = Command::new("timeout")
                    .arg("1")
                    .arg(root.join("quickshell"))
                    .args(["ipc", "-p"])
                    .arg(root.join("ui"))
                    .args(["call", "hoshiraSession", "ready"])
                    .output()?;
                if status.status.success()
                    && String::from_utf8_lossy(&status.stdout).lines().last() == Some(commit)
                {
                    return Ok(result);
                }
                thread::sleep(Duration::from_millis(125));
            }
            return Err(invalid("Интерфейс не подтвердил подключение к новому ядру"));
        }
        _ => return Err(Error::new("usage", "Неизвестная проверка выпуска")),
    }
    Ok(result)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn api_must_be_unique_and_integer() {
        let qml = include_str!("../ui/services/CoreLink.qml");
        assert_eq!(api(qml).unwrap(), ipc::UI_API);
        assert!(api(&format!("{qml}\n{qml}")).is_err());
        assert!(api("readonly property int requiredApi: x").is_err());
    }
    #[test]
    fn environment_does_not_allow_additional_assignments() {
        assert!(quoted("a\nKEY=bad").is_err());
        assert_eq!(quoted("two words").unwrap(), "\"two words\"");
    }
}
