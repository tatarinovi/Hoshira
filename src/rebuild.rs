//! Rebuild only the checkout linked by tools/install-session. Never build the caller's cwd.
use crate::{
    config::{Error, Result, absolute},
    ipc, session,
};
use serde_json::{Value, json};
use std::{
    fs::{self, File},
    os::unix::fs::{MetadataExt, OpenOptionsExt, PermissionsExt},
    path::Path,
    process::Command,
    thread,
    time::Duration,
};

fn restart(binary: &Path) -> Result<(u64, bool)> {
    let installed = fs::metadata(binary)?;
    let reply = session::manage("restart", Some("core"))?;
    let transferred = reply["transferred"] == true;
    for _ in 0..50 {
        if let Ok(reply) = ipc::call(json!({"v":1,"op":"doctor"}))
            && let Some(pid) = reply["core"]["pid"].as_u64()
            && let Ok(active) = fs::metadata(format!("/proc/{pid}/exe"))
            && (active.dev(), active.ino()) == (installed.dev(), installed.ino())
        {
            return Ok((pid, transferred));
        }
        thread::sleep(Duration::from_millis(100));
    }
    Err(Error::new(
        "unavailable",
        "Запущенное ядро не подтвердило обновление",
    ))
}

pub fn run() -> Result<Value> {
    let local = absolute("HOME")
        .ok_or_else(|| Error::new("session", "Не задан домашний каталог"))?
        .join(".local");
    let ui = local.join("lib/hoshira/ui");
    let bin = local.join("bin/hoshira");
    if !ui.is_symlink() || !bin.is_file() || bin.is_symlink() {
        return Err(Error::new(
            "session",
            "Нужна пользовательская установка через tools/install-session",
        ));
    }
    let project = ui
        .canonicalize()?
        .parent()
        .unwrap_or(Path::new(""))
        .to_owned();
    if !project.is_absolute()
        || !project.join("src/main.rs").is_file()
        || !project.join("Cargo.lock").is_file()
    {
        return Err(Error::new("session", "Не найден исходный проект Hoshira"));
    }
    let lock = File::open(local.join("lib/hoshira"))?;
    lock.try_lock().map_err(|e| Error::new("busy", e))?;
    let target = project.join("target");
    let build = Command::new("cargo")
        .current_dir(&project)
        .args([
            "build",
            "--release",
            "--locked",
            "--bin",
            "hoshira",
            "--target-dir",
        ])
        .arg(&target)
        .output()?;
    if !build.status.success() {
        return Err(Error::new(
            "build",
            String::from_utf8_lossy(&build.stderr).trim(),
        ));
    }
    let candidate = target.join("release/hoshira");
    publish(&bin, &candidate)
}

pub(crate) fn publish(bin: &Path, candidate: &Path) -> Result<Value> {
    let stage = bin.with_file_name(format!(".hoshira-new-{}", std::process::id()));
    let backup = bin.with_file_name(format!(".hoshira-old-{}", std::process::id()));
    let mut file = File::options()
        .create_new(true)
        .write(true)
        .mode(0o700)
        .open(&stage)?;
    let publish = || -> Result<()> {
        std::io::copy(&mut File::open(candidate)?, &mut file)?;
        file.set_permissions(fs::Permissions::from_mode(0o755))?;
        file.sync_all()?;
        drop(file);
        fs::hard_link(bin, &backup)?;
        if let Err(e) = fs::rename(&stage, bin) {
            let _ = fs::remove_file(&backup);
            return Err(e.into());
        }
        Ok(())
    };
    if let Err(e) = publish() {
        let _ = fs::remove_file(stage);
        return Err(e);
    }
    match restart(bin) {
        Ok((pid, transferred)) => {
            fs::remove_file(backup)?;
            Ok(
                json!({"v":1,"ok":true,"action":"rebuild","pid":pid,"binary":bin,"transferred":transferred}),
            )
        }
        Err(e) => {
            fs::rename(&backup, bin).map_err(|error| {
                Error::new(
                    "rollback",
                    format!("Резервная копия {} — {error}", backup.display()),
                )
            })?;
            restart(bin).map_err(|error| {
                Error::new(
                    "rollback",
                    format!(
                        "{}; прежний файл восстановлен, ошибка запуска — {}",
                        e.message, error.message
                    ),
                )
            })?;
            Err(Error::new(
                "rebuild",
                format!("{}. Восстановлена предыдущая сборка", e.message),
            ))
        }
    }
}
