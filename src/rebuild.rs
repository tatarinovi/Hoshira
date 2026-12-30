//! Only publish a complete Git snapshot through the installed transaction manager.
use crate::{
    config::{Error, Result, absolute},
    updates,
};
use serde_json::{Value, json};
use std::{
    fs,
    path::{Path, PathBuf},
    process::Command,
};

pub(crate) struct Candidate {
    previous: PathBuf,
    directory: PathBuf,
}

fn current() -> Result<PathBuf> {
    absolute("HOME")
        .and_then(|home| home.join(".local/lib/hoshira/current").canonicalize().ok())
        .filter(|path| path.join("install-session").is_file())
        .ok_or_else(|| {
            Error::new(
                "session",
                "Сначала выполните миграцию через tools/install-session",
            )
        })
}

pub(crate) fn build(revision: &str) -> Result<Candidate> {
    let previous = current()?;
    let output = Command::new(previous.join("install-session"))
        .arg("--stage")
        .arg(previous.join("quickshell"))
        .arg(revision)
        .output()?;
    if !output.status.success() {
        return Err(Error::new(
            "build",
            String::from_utf8_lossy(&output.stderr).trim(),
        ));
    }
    let directory = PathBuf::from(String::from_utf8_lossy(&output.stdout).trim());
    if directory.parent() != previous.parent()
        || fs::read_to_string(directory.join("revision"))?.trim() != revision
    {
        return Err(Error::new("build", "Не подтверждён коммит выпуска"));
    }
    Ok(Candidate {
        previous,
        directory,
    })
}

impl Candidate {
    pub(crate) fn publish(self) -> Result<Value> {
        if current()? != self.previous {
            return Err(Error::new(
                "conflict",
                "Установка изменилась во время сборки",
            ));
        }
        let output = Command::new(self.previous.join("install-session"))
            .arg("--apply")
            .arg(&self.directory)
            .env("HOSHIRA_EXPECTED_RELEASE", &self.previous)
            .output()?;
        if !output.status.success() {
            return Err(Error::new(
                "rebuild",
                String::from_utf8_lossy(&output.stderr).trim(),
            ));
        }
        let mut reply = json!({"v":1,"ok":true,"action":"rebuild","binary":self.directory.join("hoshira"),
            "revision":fs::read_to_string(self.directory.join("revision"))?.trim()});
        for line in output.stdout.split(|c| *c == b'\n') {
            if let Ok(value) = serde_json::from_slice::<Value>(line) {
                for key in ["transferred", "pid"] {
                    if let Some(item) = value.get(key) {
                        reply[key] = item.clone();
                    }
                }
            }
        }
        Ok(reply)
    }
}

fn head(project: &Path) -> Result<String> {
    let output = Command::new("git")
        .current_dir(project)
        .args(["rev-parse", "--verify", "HEAD"])
        .output()?;
    if !output.status.success() {
        return Err(Error::new("build", "Не найден коммит Hoshira"));
    }
    Ok(String::from_utf8_lossy(&output.stdout).trim().to_owned())
}

pub fn run() -> Result<Value> {
    let project = updates::project()?;
    let revision = head(&project)?;
    let candidate = build(&revision)?;
    if head(&project)? != revision || project != updates::project()? {
        return Err(Error::new(
            "conflict",
            "Исходный коммит сменился во время сборки",
        ));
    }
    candidate.publish()
}
