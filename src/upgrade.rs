//! Explicit foreground actions. Only interactive terminals may run them.
use crate::{
    config::{Error, Result},
    rebuild, session, updates,
};
use serde_json::{Value, json};
use std::{
    fs::{self, File},
    io::{self, IsTerminal},
    path::{Path, PathBuf},
    process::Command,
};

fn git(dir: &Path, args: &[&str]) -> Result<String> {
    let output = Command::new("git").current_dir(dir).args(args).output()?;
    if !output.status.success() {
        return Err(Error::new(
            "git",
            format!(
                "Git не выполнил {}. Проверьте доступ и историю main.",
                args[0]
            ),
        ));
    }
    Ok(String::from_utf8_lossy(&output.stdout).trim().to_owned())
}
fn clean_main(dir: &Path) -> Result<String> {
    if git(dir, &["branch", "--show-current"])? != "main"
        || !git(dir, &["status", "--porcelain", "--untracked-files=normal"])?.is_empty()
    {
        return Err(Error::new(
            "dirty",
            "Нужна чистая ветка main. Сохраните изменения и повторите.",
        ));
    }
    let remote = git(dir, &["remote", "get-url", "origin"])?;
    if !matches!(
        remote.trim_end_matches(".git"),
        "https://github.com/tatarinovi/Sorae" | "git@github.com:tatarinovi/Sorae"
    ) {
        return Err(Error::new(
            "remote",
            "Автообновление доступно только для официального origin Sorae.",
        ));
    }
    git(dir, &["rev-parse", "HEAD"])
}
struct Stage(PathBuf);
impl Drop for Stage {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}
fn shell() -> Result<Value> {
    let repo = updates::project()?;
    let previous = clean_main(&repo)?;
    eprintln!("Проверяю main…");
    git(
        &repo,
        &[
            "fetch",
            "--no-tags",
            "origin",
            "refs/heads/main:refs/remotes/origin/main",
        ],
    )?;
    let next = git(&repo, &["rev-parse", "refs/remotes/origin/main"])?;
    if previous == next {
        return Ok(json!({"v":1,"ok":true,"changed":false}));
    }
    if git(&repo, &["merge-base", &previous, &next])? != previous {
        return Err(Error::new(
            "diverged",
            "Локальные коммиты сохранены. Согласуйте историю main вручную.",
        ));
    }
    let scratch = repo
        .join("target")
        .join(format!("upgrade-{}", std::process::id()));
    fs::create_dir_all(repo.join("target"))?;
    fs::create_dir(&scratch)?;
    let stage = Stage(scratch);
    let src = stage.0.join("src");
    eprintln!("Собираю {next} в отдельном каталоге…");
    git(
        &stage.0,
        &[
            "clone",
            "--local",
            "--no-checkout",
            "--",
            repo.to_str()
                .ok_or_else(|| Error::new("path", "Путь должен быть UTF-8"))?,
            "src",
        ],
    )?;
    git(&src, &["checkout", "--detach", &next])?;
    let target = stage.0.join("build");
    let status = Command::new("cargo")
        .current_dir(&src)
        .args([
            "build",
            "--release",
            "--locked",
            "--bin",
            "sorae",
            "--target-dir",
        ])
        .arg(&target)
        .status()?;
    if !status.success() {
        return Err(Error::new(
            "build",
            "Ошибка сборки. Рабочая копия не изменилась.",
        ));
    }
    let local = crate::config::absolute("HOME")
        .ok_or_else(|| Error::new("session", "Не задан HOME"))?
        .join(".local");
    let bin = local.join("bin/sorae");
    let lock = File::open(local.join("lib/sorae"))?;
    lock.try_lock().map_err(|e| Error::new("busy", e))?;
    if !bin.is_file()
        || bin.is_symlink()
        || clean_main(&repo)? != previous
        || repo != updates::project()?
    {
        return Err(Error::new(
            "conflict",
            "Установка изменилась во время сборки.",
        ));
    }
    git(&repo, &["merge", "--ff-only", &next])?;
    let result = rebuild::publish(&bin, &target.join("release/sorae")).map_err(|e| {
        Error::new(
            "upgrade",
            format!(
                "Исходники обновлены до {next}. {}. После исправления выполните sorae rebuild.",
                e.message
            ),
        )
    })?;
    session::manage("reload", Some("ui"))?;
    Ok(json!({"v":1,"ok":true,"changed":true,"commit":next,"core":result}))
}

pub fn run(target: &str) -> Result<Value> {
    if !io::stdin().is_terminal() || !io::stdout().is_terminal() {
        return Err(Error::new(
            "terminal",
            "Запустите обновление в интерактивном терминале.",
        ));
    }
    let status = match target {
        "sorae" => return shell(),
        "system" => Command::new("sudo").args(["pacman", "-Syu"]).status()?,
        "all" => match Command::new("paru").arg("-Syu").status() {
            Err(e) if e.kind() == io::ErrorKind::NotFound => Command::new("yay")
                .arg("-Syu")
                .status()
                .map_err(|_| Error::new("helper", "Не найден paru или yay."))?,
            other => other?,
        },
        _ => return Err(Error::new("usage", "upgrade sorae|system|all")),
    };
    if !status.success() {
        return Err(Error::new(
            "packages",
            "Обновление прервано или завершилось ошибкой.",
        ));
    }
    Ok(json!({"v":1,"ok":true,"action":"upgrade","target":target}))
}
