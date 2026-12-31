//! Interactive CLI by default. The GUI explicitly authorizes a separate noninteractive path.
mod progress;
use crate::i18n as tr;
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
            format!(tr::template!(upgrade_git_failed), args[0]),
        ));
    }
    Ok(String::from_utf8_lossy(&output.stdout).trim().to_owned())
}
fn clean_main(dir: &Path) -> Result<String> {
    if git(dir, &["branch", "--show-current"])? != "main"
        || !git(dir, &["status", "--porcelain", "--untracked-files=normal"])?.is_empty()
    {
        return Err(Error::new("dirty", tr::UPGRADE_DIRTY_TREE));
    }
    let remote = git(dir, &["remote", "get-url", "origin"])?;
    if !matches!(
        remote.trim_end_matches(".git"),
        "https://github.com/tatarinovi/Hoshira" | "git@github.com:tatarinovi/Hoshira"
    ) {
        return Err(Error::new("remote", tr::UPGRADE_INVALID_ORIGIN));
    }
    git(dir, &["rev-parse", "HEAD"])
}
fn shell(gui: bool) -> Result<Value> {
    let repo = updates::project()?;
    let previous = clean_main(&repo)?;
    if !gui {
        eprintln!("{}", tr::UPGRADE_CHECKING);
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
        return Err(Error::new("diverged", tr::UPGRADE_DIVERGED));
    }
    if !gui {
        eprintln!(tr::template!(upgrade_building), next = next);
    }
    let candidate = rebuild::build(&next)?;
    if clean_main(&repo)? != previous || repo != updates::project()? {
        return Err(Error::new("conflict", tr::UPGRADE_INSTALLATION_CHANGED));
    }
    git(&repo, &["merge", "--ff-only", &next])?;
    let result = candidate.publish().map_err(|e| {
        Error::new(
            "upgrade",
            format!(
                tr::template!(upgrade_rebuild_failed),
                e.message,
                next = next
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
        _ => return Err(Error::new("usage", tr::UPGRADE_UNKNOWN_TARGET)),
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
        .map_err(|_| Error::new("unavailable", tr::UPGRADE_SCRIPT_REQUIRED))?;
    progress::drain(child.stdout.take().unwrap());
    let status = child.wait()?;
    if !status.success() {
        return Err(match (target, status.code()) {
            ("system", Some(126)) => Error::new("cancelled", tr::UPGRADE_CANCELLED),
            ("system", Some(127)) => Error::new("authorization", tr::UPGRADE_POLKIT_FAILED),
            _ => Error::new("packages", tr::UPGRADE_INCOMPLETE),
        });
    }
    Ok(json!({"v":1,"ok":true,"action":"upgrade","target":target}))
}

pub fn run(args: &[&str], json_output: bool) -> Result<Value> {
    let target = match args {
        [target @ ("hoshira" | "system"), "--gui"] => return graphical(target),
        ["all", "--gui", "--allow-aur-builds"] => return graphical("all"),
        ["all", "--gui"] => {
            return Err(Error::new("consent", tr::UPGRADE_CONFIRM_AUR));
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
        return Err(Error::new("terminal", tr::UPGRADE_TERMINAL_REQUIRED));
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
                .map_err(|_| Error::new("helper", tr::UPGRADE_HELPER_MISSING))?,
            other => other?,
        },
        _ => return Err(Error::new("usage", "upgrade hoshira|system|all")),
    };
    if !status.success() {
        return Err(Error::new("packages", tr::UPGRADE_FAILED));
    }
    Ok(json!({"v":1,"ok":true,"action":"upgrade","target":target}))
}
