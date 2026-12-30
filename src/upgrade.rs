//! Interactive CLI by default. The GUI explicitly authorizes a separate noninteractive path.
mod progress;
use crate::{
    config::{Error, Result},
    rebuild, updates,
};
use serde_json::{Value, json};
use std::{
    io::{self, IsTerminal},
    path::Path,
    process::{Command, Stdio},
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
        "https://github.com/tatarinovi/Hoshira" | "git@github.com:tatarinovi/Hoshira"
    ) {
        return Err(Error::new(
            "remote",
            "Автообновление доступно только для официального origin Hoshira.",
        ));
    }
    git(dir, &["rev-parse", "HEAD"])
}
fn shell(gui: bool) -> Result<Value> {
    let repo = updates::project()?;
    let previous = clean_main(&repo)?;
    if !gui {
        eprintln!("Проверяю main…");
    }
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
    if previous == next && crate::ipc::REVISION.is_none_or(|rev| rev == next) {
        return Ok(json!({"v":1,"ok":true,"changed":false}));
    }
    if git(&repo, &["merge-base", &previous, &next])? != previous {
        return Err(Error::new(
            "diverged",
            "Локальные коммиты сохранены. Согласуйте историю main вручную.",
        ));
    }
    if !gui {
        eprintln!("Собираю ядро и интерфейс из {next}…");
    }
    let candidate = rebuild::build(&next)?;
    if clean_main(&repo)? != previous || repo != updates::project()? {
        return Err(Error::new(
            "conflict",
            "Установка изменилась во время сборки.",
        ));
    }
    git(&repo, &["merge", "--ff-only", &next])?;
    let result = candidate.publish().map_err(|e| {
        Error::new(
            "upgrade",
            format!(
                "Исходники обновлены до {next}. {}. После исправления выполните hoshira rebuild.",
                e.message
            ),
        )
    })?;
    Ok(json!({"v":1,"ok":true,"changed":true,"commit":next,"core":result}))
}

fn graphical(target: &str) -> Result<Value> {
    // Fixed command strings only. A private PTY enables pacman progress without
    // a visible terminal, log file, or an interactive password fallback.
    let command = match target {
        "hoshira" => return shell(true),
        "system" => "exec pkexec --disable-internal-agent /usr/bin/pacman -Syu --noconfirm",
        // Paru's combined mode runs -Sy and -Su separately. Let pacman do
        // both in one authorization. The AUR build still runs as the user.
        "all" => concat!(
            "exec paru -Syu --nocombinedupgrade --batchinstall --nosudoloop ",
            "--sudo /usr/bin/pkexec --sudoflags=--disable-internal-agent ",
            "--pacman /usr/bin/pacman --noconfirm"
        ),
        _ => return Err(Error::new("usage", "Неизвестная цель обновления")),
    };
    progress::auth();
    let mut child = Command::new("script")
        .env("SHELL", "/bin/sh")
        .env("LC_ALL", "C")
        .env("TERM", "xterm")
        .args([
            "-qefc",
            &format!("stty cols 120 rows 40; {command}"),
            "/dev/null",
        ])
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .map_err(|_| {
            Error::new(
                "unavailable",
                "Для отображения прогресса нужен script из util-linux.",
            )
        })?;
    progress::drain(child.stdout.take().unwrap());
    let status = child.wait()?;
    if !status.success() {
        return Err(match (target, status.code()) {
            ("system", Some(126)) => Error::new("cancelled", "Подтверждение прав отменено."),
            ("system", Some(127)) => Error::new(
                "authorization",
                "Не удалось получить права. Проверьте агент polkit.",
            ),
            _ => Error::new(
                "packages",
                "Обновление не завершено. Повторите проверку и при необходимости обновите пакеты вручную.",
            ),
        });
    }
    Ok(json!({"v":1,"ok":true,"action":"upgrade","target":target}))
}

pub fn run(args: &[&str], json_output: bool) -> Result<Value> {
    let target = match args {
        [target @ ("hoshira" | "system"), "--gui"] => return graphical(target),
        ["all", "--gui", "--allow-aur-builds"] => return graphical("all"),
        ["all", "--gui"] => {
            return Err(Error::new(
                "consent",
                "Подтвердите сборку AUR без просмотра PKGBUILD.",
            ));
        }
        [target] => *target,
        _ => {
            return Err(Error::new(
                "usage",
                "upgrade hoshira|system|all [--gui [--allow-aur-builds]]",
            ));
        }
    };
    if !io::stdin().is_terminal() || !io::stdout().is_terminal() {
        return Err(Error::new(
            "terminal",
            "Запустите обновление в интерактивном терминале.",
        ));
    }
    let interactive = |name: &str| {
        let mut cmd = Command::new(name);
        if json_output {
            cmd.stdout(io::stderr());
        }
        cmd
    };
    let status = match target {
        "hoshira" => return shell(false),
        "system" => interactive("sudo").args(["pacman", "-Syu"]).status()?,
        "all" => match interactive("paru").arg("-Syu").status() {
            Err(e) if e.kind() == io::ErrorKind::NotFound => interactive("yay")
                .arg("-Syu")
                .status()
                .map_err(|_| Error::new("helper", "Не найден paru или yay."))?,
            other => other?,
        },
        _ => return Err(Error::new("usage", "upgrade hoshira|system|all")),
    };
    if !status.success() {
        return Err(Error::new(
            "packages",
            "Обновление прервано или завершилось ошибкой.",
        ));
    }
    Ok(json!({"v":1,"ok":true,"action":"upgrade","target":target}))
}
