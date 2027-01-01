//! Edits belong to the user's root file. Included files are read-only.
mod document;
mod liquid;
use crate::config::{Error, Result, absolute};
use crate::i18n as tr;
use crate::preset::write_atomic;
use document::{Change, Snapshot};
use serde_json::Value;
use std::{
    env,
    fs::{self, File, OpenOptions},
    io::{self, BufRead, Read, Write},
    os::unix::{
        fs::{DirBuilderExt, OpenOptionsExt},
        process::CommandExt,
    },
    path::{Path, PathBuf},
    process::Command,
};

fn invalid(message: impl ToString) -> Error {
    Error::new("umbriel_config", message)
}
fn conflict() -> Error {
    Error::new("conflict", tr::UMBRIEL_CONFIG_CHANGED)
}
fn root() -> Result<PathBuf> {
    absolute("XDG_CONFIG_HOME")
        .or_else(|| absolute("HOME").map(|p| p.join(".config")))
        .map(|p| p.join("umbriel"))
        .ok_or_else(|| invalid(tr::UMBRIEL_MISSING_DIRECTORY))
}
fn validate(path: Option<&Path>) -> Result<PathBuf> {
    let mut cmd = Command::new("umbriel");
    cmd.args(["config", "validate", "--json"]);
    if let Some(path) = path {
        cmd.arg("-c").arg(path);
    }
    let output = cmd
        .output()
        .map_err(|_| invalid(tr::UMBRIEL_VALIDATION_FAILED))?;
    let report: Value =
        serde_json::from_slice(&output.stdout).map_err(|_| invalid(tr::UMBRIEL_MISSING_RESULT))?;
    if !output.status.success() || report["valid"] != true {
        let reason = report["diagnostics"][0]["message"]
            .as_str()
            .unwrap_or(tr::UMBRIEL_CHECK_VALUES);
        return Err(Error::new(
            "validation",
            format!(
                tr::template!(umbriel_rejected),
                reason.chars().take(400).collect::<String>()
            ),
        ));
    }
    Ok(report["path"].as_str().unwrap_or_default().into())
}
fn check_candidate(root: &Path, data: &str) -> Result<()> {
    // Same directory for relative includes and effect paths.
    let temp = root.join(format!(".hoshira-check-{}.toml", std::process::id()));
    let mut f = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(&temp)?;
    let result = f
        .write_all(data.as_bytes())
        .map_err(Error::from)
        .and_then(|_| validate(Some(&temp)));
    fs::remove_file(temp)?;
    result.map(|_| ())
}
fn apply(root: &Path, revision: &str) -> Result<Value> {
    let mut input = String::new();
    io::stdin().lock().take(2_000_001).read_line(&mut input)?;
    let changes: Vec<Change> =
        serde_json::from_str(&input).map_err(|_| invalid(tr::UMBRIEL_INVALID_PATCH))?;
    if input.len() > 2_000_000 || changes.is_empty() || changes.len() > 2048 {
        return Err(invalid(tr::UMBRIEL_PATCH_SIZE));
    }
    fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(root)?;
    let lock = File::open(root)?;
    lock.try_lock().map_err(|_| invalid(tr::UMBRIEL_BUSY))?;
    let path = root.join("config.toml");
    let snapshot = Snapshot::read(&path)?;
    if snapshot.revision != revision {
        return Err(conflict());
    }
    let next = snapshot.edit(&changes)?;
    if next == snapshot.text {
        return Ok(snapshot.reply(false, false));
    }
    check_candidate(root, &next)?;
    let updated = Snapshot::parse(&path, &next, true)?;
    if Snapshot::read(&path)?.revision != revision {
        return Err(conflict());
    }
    if snapshot.exists {
        write_atomic(&root.join("config.toml.hoshira-backup"), &snapshot.text)?;
    }
    write_atomic(&path, &next)?;
    if changes.iter().any(Change::preview) {
        // If the UI exits, the independent guard sees EOF and restores the file.
        let keep = crate::displays::confirm();
        if fs::read_to_string(&path)? != next {
            return Err(conflict());
        }
        if !matches!(keep, Ok(true)) {
            if snapshot.exists {
                write_atomic(&path, &snapshot.text)?;
            } else {
                fs::remove_file(&path)?;
            }
            keep?;
            return Ok(Snapshot::read(&path)?.reply(false, true));
        }
    }
    Ok(updated.reply(true, false))
}
pub fn run(args: &[&str]) -> Result<Value> {
    if !crate::compositor::umbriel() {
        return Err(Error::new("unsupported", tr::UMBRIEL_SESSION_REQUIRED));
    }
    let root = root()?;
    match args {
        ["liquid-glass"] => liquid::setup(&root, None),
        ["liquid-set", raw] => liquid::setup(&root, Some(raw)),
        ["liquid-status"] => liquid::status(),
        ["get"] => Ok(Snapshot::read(&root.join("config.toml"))?.reply(false, false)),
        ["apply", rev] => {
            let status = Command::new(env::current_exe()?)
                .args(["--json", "umbriel", "guard", rev])
                .process_group(0)
                .status()?;
            std::process::exit(status.code().unwrap_or(1))
        }
        ["guard", rev] => apply(&root, rev),
        _ => Err(Error::new(
            "usage",
            "hoshira umbriel get | apply REV | liquid-glass | liquid-status | liquid-set JSON",
        )),
    }
}
