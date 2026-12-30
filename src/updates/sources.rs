use super::{Error, Item, Path, Result, Source, State};
use serde::Deserialize;
use std::{
    collections::BTreeMap,
    io::Write,
    process::{Command, Output, Stdio},
};

const API: &str = "https://api.github.com/repos/tatarinovi/Hoshira/commits?sha=main&per_page=40";
const AUR: &str = "https://aur.archlinux.org/rpc/v5/info";

fn malformed() -> Error {
    Error::new("invalid_response", "Неожиданный ответ источника обновлений")
}
fn missing(tool: &str) -> Error {
    Error::new("unavailable", format!("Не удалось запустить {tool}"))
}
fn text(out: &Output) -> Result<&str> {
    std::str::from_utf8(&out.stdout)
        .map(str::trim)
        .map_err(|_| malformed())
}

fn http<T: serde::de::DeserializeOwned>(url: &str, query: Option<&str>) -> Result<T> {
    let mut cmd = Command::new("curl");
    cmd.args([
        "-q",
        "--silent",
        "--proto",
        "=https",
        "--connect-timeout",
        "6",
        "--max-time",
        "16",
        "--max-filesize",
        "2097152",
        "--user-agent",
        "Hoshira/0.1",
        "--write-out",
        "\n%{response_code}",
    ]);
    if query.is_some() {
        cmd.args(["--get", "--data-binary", "@-"])
            .stdin(Stdio::piped());
    }
    let mut child = cmd
        .arg(url)
        .stdout(Stdio::piped())
        .spawn()
        .map_err(|_| missing("curl"))?;
    let sent = query.map(|q| child.stdin.take().unwrap().write_all(q.as_bytes()));
    let out = child.wait_with_output()?;
    if !out.status.success() || sent.is_some_and(|s| s.is_err()) {
        return Err(Error::new(
            "network",
            "Не удалось связаться с сервером обновлений",
        ));
    }
    let (body, status) = text(&out)?.rsplit_once('\n').ok_or_else(malformed)?;
    match status {
        "200" => serde_json::from_str(body).map_err(|_| malformed()),
        "429" | "403" => Err(Error::new(
            "rate_limited",
            "Достигнут лимит запросов или доступ запрещён. Повторите через час.",
        )),
        "404" => Err(Error::new(
            "not_found",
            "Источник недоступен или закрыт для публичного доступа",
        )),
        _ => Err(Error::new("http", "Сервер не выполнил запрос")),
    }
}

fn hash(sha: &str) -> bool {
    sha.len() == 40 && sha.bytes().all(|b| b.is_ascii_hexdigit())
}

// A local Cargo build may run without an installed UI. Resolve its checkout
// at runtime so distributed binaries never embed a developer's project path.
fn development_project() -> Option<std::path::PathBuf> {
    let exe = std::env::current_exe().ok()?;
    let target = exe.parent()?.parent()?;
    let repo = target.parent()?;
    (target.file_name()? == "target"
        && repo.join(".git").exists()
        && repo.join("Cargo.lock").is_file()
        && repo.join("src/main.rs").is_file())
    .then(|| repo.to_owned())
}

pub(super) fn hoshira() -> Result<Source> {
    let repo = super::project().or_else(|err| development_project().ok_or(err))?;
    let git = |args: &[&str]| {
        Command::new("git")
            .current_dir(&repo)
            .env_remove("GIT_DIR")
            .env_remove("GIT_WORK_TREE")
            .env("GIT_NO_LAZY_FETCH", "1")
            .env("GIT_OPTIONAL_LOCKS", "0")
            .env("GIT_NO_REPLACE_OBJECTS", "1")
            .env("GIT_TERMINAL_PROMPT", "0")
            .args(args)
            .output()
            .map_err(|_| missing("git"))
    };
    let head = git(&["rev-parse", "--verify", "HEAD"])?;
    let current = crate::ipc::REVISION.unwrap_or(text(&head)?).to_owned();
    if !head.status.success() || !hash(&current) {
        return Err(Error::new(
            "checkout",
            "Не удалось прочитать HEAD локальной копии Hoshira",
        ));
    }
    #[derive(Deserialize)]
    struct Commit {
        sha: String,
    }
    let commits: Vec<Commit> = http(API, None)?;
    let latest = commits
        .first()
        .filter(|c| hash(&c.sha))
        .ok_or_else(malformed)?
        .sha
        .clone();
    // Never upload the checkout SHA. A missing object in the local DB is not
    // evidence of a divergent branch. GitHub's short page may not reach HEAD.
    let state = if current == latest {
        State::Current
    } else if commits.iter().any(|c| c.sha == current)
        || git(&["merge-base", "--is-ancestor", &current, &latest])?
            .status
            .success()
    {
        State::Available
    } else if git(&["merge-base", "--is-ancestor", &latest, &current])?
        .status
        .success()
    {
        State::LocalAhead
    } else if git(&["merge-base", &latest, &current])?.status.success()
        && text(&git(&["rev-parse", "--is-shallow-repository"])?)? == "false"
    {
        State::Diverged
    } else {
        State::Different
    };
    let items = if matches!(state, State::Available) {
        vec![Item {
            name: "Hoshira".into(),
            current: current.clone(),
            latest: latest.clone(),
        }]
    } else {
        vec![]
    };
    Ok(Source {
        state,
        items,
        current,
        latest,
        ..Source::default()
    })
}

pub(super) fn pacman(dir: &Path) -> Result<Source> {
    let db = dir.join("pacman");
    // Some checkupdates releases expand CHECKUPDATES_DB unquoted during cleanup.
    if db.is_symlink()
        || db.join("sync").is_symlink()
        || db
            .to_string_lossy()
            .contains([' ', '\t', '\n', '*', '?', '['])
    {
        return Err(Error::new(
            "cache",
            "Нужен отдельный каталог кэша pacman без пробелов и ссылок",
        ));
    }
    let out = Command::new("timeout")
        .args(["--kill-after=3", "90", "checkupdates", "--nocolor"])
        .env("CHECKUPDATES_DB", db)
        .env("LC_ALL", "C")
        .output()
        .map_err(|_| missing("timeout"))?;
    match out.status.code() {
        Some(2) if out.stdout.is_empty() => return Ok(Source::packages(vec![])),
        Some(0) => (),
        Some(126 | 127) => return Err(missing("checkupdates из pacman-contrib")),
        Some(124 | 137) => {
            return Err(Error::new(
                "timeout",
                "Истекло время ожидания зеркал pacman",
            ));
        }
        _ => {
            return Err(Error::new(
                "pacman",
                "Не удалось проверить репозитории. Проверьте зеркала и fakeroot.",
            ));
        }
    }
    let mut items = Vec::new();
    for line in text(&out)?.lines() {
        let mut fields = line.split_whitespace();
        let (Some(name), Some(current), Some("->"), Some(latest), None) = (
            fields.next(),
            fields.next(),
            fields.next(),
            fields.next(),
            fields.next(),
        ) else {
            return Err(malformed());
        };
        items.push(Item {
            name: name.into(),
            current: current.into(),
            latest: latest.into(),
        });
    }
    Ok(Source::packages(items))
}

#[derive(Deserialize)]
struct Reply {
    #[serde(rename = "type")]
    kind: String,
    results: Vec<Package>,
}
#[derive(Deserialize)]
#[serde(rename_all = "PascalCase")]
struct Package {
    name: String,
    version: String,
}

pub(super) fn aur() -> Result<Source> {
    let out = Command::new("pacman")
        .args(["-Qm", "--color", "never"])
        .env("LC_ALL", "C")
        .output()
        .map_err(|_| missing("pacman"))?;
    if out.status.code() == Some(1) && out.stdout.is_empty() && out.stderr.is_empty() {
        return Ok(Source::packages(vec![]));
    }
    if !out.status.success() {
        return Err(Error::new(
            "pacman",
            "Не удалось прочитать список сторонних пакетов",
        ));
    }
    let mut installed = BTreeMap::new();
    let mut batches = vec![String::new()];
    for line in text(&out)?.lines() {
        let mut fields = line.split_whitespace();
        let (Some(name), Some(version), None) = (fields.next(), fields.next(), fields.next())
        else {
            return Err(malformed());
        };
        if name.len() > 255
            || !name
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b"@._+-".contains(&b))
        {
            return Err(malformed());
        }
        installed.insert(name, version);
        let arg = format!("arg%5B%5D={}", name.replace('+', "%2B").replace('@', "%40"));
        if batches.last().unwrap().len() + arg.len() + 1 > 3800 {
            batches.push(String::new());
        }
        let query = batches.last_mut().unwrap();
        if !query.is_empty() {
            query.push('&');
        }
        query.push_str(&arg);
    }
    let mut items = Vec::new();
    for query in batches.iter().filter(|q| !q.is_empty()) {
        let reply: Reply = http(AUR, Some(query))?;
        if reply.kind != "multiinfo" {
            return Err(malformed());
        }
        for Package {
            name,
            version: latest,
        } in reply.results
        {
            let Some(current) = installed.remove(name.as_str()) else {
                return Err(malformed());
            };
            if latest == current {
                continue;
            }
            if latest.is_empty()
                || latest.len() > 512
                || latest.chars().any(|c| c.is_control() || c.is_whitespace())
            {
                return Err(malformed());
            }
            let cmp = Command::new("vercmp")
                .args([current, &latest])
                .output()
                .map_err(|_| missing("vercmp"))?;
            if !cmp.status.success() {
                return Err(malformed());
            }
            if text(&cmp)?.parse::<i32>().map_err(|_| malformed())? < 0 {
                items.push(Item {
                    name,
                    current: current.into(),
                    latest,
                });
            }
        }
    }
    items.sort_by(|a, b| a.name.cmp(&b.name));
    Ok(Source::packages(items))
}
