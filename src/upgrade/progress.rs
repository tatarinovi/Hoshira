//! Ignore arbitrary PKGBUILD output. Only send bounded, structured status on stderr.
use serde_json::{Value, json};
use std::io::{self, Read, Write};

fn event(phase: &str) -> Value {
    json!({"event":"progress","phase":phase})
}

pub(super) fn emit(value: &Value) {
    // A closed UI must not terminate a running transaction.
    let _ = writeln!(io::stderr().lock(), "{value}");
}

pub(super) fn auth() {
    emit(&event("auth"));
}

fn package(word: &str) -> Option<&str> {
    let name = word.trim_end_matches("...");
    (!name.is_empty()
        && name.len() <= 200
        && name
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || b"_+@.:-".contains(&c)))
    .then_some(name)
}

fn counter(s: &str) -> Option<(u32, u32)> {
    let (a, b) = s.split_once('/')?;
    let current = a.trim().parse().ok()?;
    let total = b.trim().parse().ok()?;
    (total > 0 && current <= total).then_some((current, total))
}

fn parse(raw: &[u8]) -> Option<Value> {
    // Pacman rewrites progress rows in place using CSI colour and cursor codes.
    let mut chars = std::str::from_utf8(raw).ok()?.chars().peekable();
    let mut clean = String::new();
    while let Some(c) = chars.next() {
        if c == '\x1b' && chars.next_if_eq(&'[').is_some() {
            chars.find(|c| ('@'..='~').contains(c));
        } else if !c.is_control() {
            clean.push(c);
        }
    }
    let line = clean.trim().trim_start_matches("::").trim();
    let (counts, body) = line
        .strip_prefix('(')
        .and_then(|s| s.split_once(')'))
        .map_or((None, line), |(n, rest)| (counter(n), rest.trim()));
    let mut words = body.split_whitespace();
    let first = words.next()?;
    let percent = body
        .split_whitespace()
        .last()
        .and_then(|s| s.strip_suffix('%'))
        .and_then(|s| s.parse::<u8>().ok())
        .filter(|&n| n <= 100);
    let (phase, name) = if line.starts_with("Synchronizing package databases") {
        ("sync", None)
    } else if line.starts_with("Retrieving packages") || line.starts_with("Downloading PKGBUILDs") {
        ("download", None)
    } else if line.starts_with("Running post-transaction hooks") {
        ("hooks", None)
    } else if let Some(rest) = line.strip_prefix("==> Making package: ") {
        ("build", rest.split_whitespace().next())
    } else if matches!(
        first,
        "upgrading" | "installing" | "reinstalling" | "downgrading" | "removing"
    ) {
        ("install", words.next())
    } else if matches!(first, "checking" | "loading" | "resolving" | "looking")
        || line.starts_with("Processing package changes")
        || line.starts_with("Starting full system upgrade")
    {
        ("prepare", None)
    } else if first == "Total" && percent.is_some() {
        let mut info = event("download");
        info["percent"] = json!(percent);
        return Some(info);
    } else if body.ends_with(" downloading...")
        || (percent.is_some() && body.contains("/s") && body.contains('['))
    {
        ("download", Some(first))
    } else if counts.is_some() {
        ("hooks", None)
    } else {
        return None;
    };
    let mut info = event(phase);
    if let Some(name) = name.and_then(package) {
        info["package"] = json!(name);
    }
    if let Some((current, total)) = counts {
        info["current"] = json!(current);
        info["total"] = json!(total);
    } else if let Some(percent) = percent {
        info["percent"] = json!(percent);
    }
    Some(info)
}

pub(super) fn drain(mut reader: impl Read) {
    let mut buffer = [0; 8192];
    let mut row = Vec::new();
    let mut last = Value::Null;
    loop {
        let n = match reader.read(&mut buffer) {
            Err(e) if e.kind() == io::ErrorKind::Interrupted => continue,
            Ok(0) | Err(_) => break,
            Ok(n) => n,
        };
        for &c in &buffer[..n] {
            if matches!(c, b'\r' | b'\n') {
                if let Some(info) = parse(&row)
                    && info != last
                {
                    emit(&info);
                    last = info;
                }
                row.clear();
            } else if row.len() < 2048 {
                row.push(c);
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn parse_pacman_and_makepkg() {
        assert_eq!(
            parse(b"\x1b[1m( 2/18) upgrading linux [####] 100%\x1b[0m"),
            Some(
                json!({"event":"progress","phase":"install","current":2,"total":18,"package":"linux"})
            )
        );
        assert_eq!(
            parse(b"==> Making package: foo-bin 1.2-3 (date)").unwrap()["package"],
            "foo-bin"
        );
        assert_eq!(
            parse(b" Total (8/9) 50 MiB 33 MiB/s 00:01 [##] 53%").unwrap()["percent"],
            53
        );
        assert_eq!(
            parse(b"(3/4) Updating module dependencies...").unwrap()["phase"],
            "hooks"
        );
        assert_eq!(
            parse(b":: Synchronizing package databases...").unwrap()["phase"],
            "sync"
        );
        assert!(parse(b"private output").is_none());
        assert!(
            parse(b"upgrading /home/private")
                .unwrap()
                .get("package")
                .is_none()
        );
        assert!(counter("3/2").is_none());
    }
}
