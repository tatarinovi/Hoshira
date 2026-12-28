//! Interactive CLI by default. The GUI explicitly authorizes a separate noninteractive path.
use crate::{
    config::{Error, Result},
    rebuild, session, updates,
};
use serde_json::{Value, json};
use std::{
    fs::{self, File},
    io::{self, IsTerminal},
    path::{Path, PathBuf},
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
fn shell(gui: bool, json_output: bool) -> Result<Value> {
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
    if !gui {
        eprintln!("Собираю {next} в отдельном каталоге…");
    }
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
    let mut cargo = Command::new("cargo");
    if gui {
        // Reloading the UI can close both pipes while this user service still builds.
        cargo
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null());
    }
    if !gui && json_output {
        cargo.stdout(io::stderr());
    }
    let status = cargo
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

fn graphical(target: &str) -> Result<Value> {
    let mut command = match target {
        "sorae" => return shell(true, true),
        "system" => {
            let mut cmd = Command::new("pkexec");
            cmd.args([
                "--disable-internal-agent",
                "/usr/bin/pacman",
                "-Syu",
                "--noconfirm",
            ]);
            cmd
        }
        "all" => {
            // Only the package manager needs root. Never elevate paru or makepkg.
            // --noconfirm suppresses PKGBUILD review, so require explicit opt-in.
            let mut cmd = Command::new("paru");
            cmd.args([
                "-Syu",
                "--combinedupgrade",
                "--batchinstall",
                "--nosudoloop",
                "--sudo",
                "/usr/bin/pkexec",
                "--sudoflags=--disable-internal-agent",
                "--pacman",
                "/usr/bin/pacman",
                "--noconfirm",
            ]);
            cmd
        }
        _ => return Err(Error::new("usage", "Неизвестная цель обновления")),
    };
    let status = command
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map_err(|_| {
            Error::new(
                "unavailable",
                if target == "all" {
                    "Для фоновой установки AUR требуется paru. Проверьте его установку."
                } else {
                    "Не удалось запустить pkexec. Проверьте установку polkit."
                },
            )
        })?;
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
        [target @ ("sorae" | "system"), "--gui"] => return graphical(target),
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
                "upgrade sorae|system|all [--gui [--allow-aur-builds]]",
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
        "sorae" => return shell(false, json_output),
        "system" => interactive("sudo").args(["pacman", "-Syu"]).status()?,
        "all" => match interactive("paru").arg("-Syu").status() {
            Err(e) if e.kind() == io::ErrorKind::NotFound => interactive("yay")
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
