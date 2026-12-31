//! An opt-in per-UI clipboard manager. No clipboard payload enters the core socket.
mod actions;
mod wayland;
use crate::config::{Error, Result};
use crate::i18n as tr;
use serde::Deserialize;
use serde_json::{Value, json};
use std::io::{self, Write};
use std::sync::Arc;
use std::time::{SystemTime, UNIX_EPOCH};

const MAX_BYTES: usize = 16 * 1024 * 1024;
const MAX_ENTRIES: usize = 50;
const PRIVATE: &str = "application/x-hoshira-selection";
const TEXT: &str = "text/plain;charset=utf-8";
const KINDS: [&str; 7] = [
    "image/png",
    "image/jpeg",
    "text/uri-list",
    TEXT,
    "text/plain;charset=UTF-8",
    "text/plain",
    "UTF8_STRING",
];

fn choose(types: &[String]) -> Option<&'static str> {
    if types.iter().any(|name| {
        let lower = name.to_ascii_lowercase();
        name == PRIVATE
            || ["password", "sensitive", "secret", "keepass", "x-kde-ignore"]
                .iter()
                .any(|s| lower.contains(s))
    }) {
        return None;
    }
    KINDS
        .into_iter()
        .find(|kind| types.iter().any(|item| item == kind))
}
fn limit(mime: &str) -> usize {
    if mime.starts_with("image/") {
        8 * 1024 * 1024
    } else {
        64 * 1024
    }
}

#[derive(Clone)]
struct Data {
    kind: &'static str,
    bytes: Arc<Vec<u8>>,
}
impl Data {
    fn formats(&self) -> Vec<&'static str> {
        if self.kind.starts_with("text/plain") || self.kind == "UTF8_STRING" {
            vec![TEXT, "text/plain", "UTF8_STRING"]
        } else {
            vec![self.kind]
        }
    }
}
struct Entry {
    preview: Option<std::fs::File>,
    id: u64,
    pinned: bool,
    time: u64,
    data: Data,
}
impl Entry {
    fn timestamp() -> u64 {
        SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs()
    }

    // An unlinked tmpfs object lets Qt decode directly, without leaking data URLs
    // through image loader diagnostics. It can be dropped independently
    // of the original when the last panel closes.
    fn preview_url(&mut self) -> Option<String> {
        use std::os::{fd::AsRawFd, unix::fs::OpenOptionsExt};
        if self.preview.is_none() {
            match self.data.kind {
                "image/png" if self.data.bytes.starts_with(b"\x89PNG\r\n\x1a\n") => (),
                "image/jpeg" if self.data.bytes.starts_with(b"\xff\xd8\xff") => (),
                _ => return None,
            }
            const O_TMPFILE: i32 = 0o20200000;
            let mut file = std::fs::File::options()
                .read(true)
                .write(true)
                .mode(0o600)
                .custom_flags(O_TMPFILE)
                .open("/dev/shm")
                .ok()?;
            file.write_all(&self.data.bytes).ok()?;
            self.preview = Some(file);
        }
        let fd = self.preview.as_ref()?.as_raw_fd();
        Some(format!("file:///proc/{}/fd/{fd}", std::process::id()))
    }
}

#[derive(Default)]
struct History {
    items: Vec<Entry>,
    serial: u64,
    paused: bool,
}
impl History {
    fn add(&mut self, kind: &'static str, bytes: Vec<u8>) -> bool {
        if self.paused || bytes.is_empty() || bytes.len() > limit(kind) {
            return false;
        }
        if !kind.starts_with("image/")
            && (bytes.contains(&0) || std::str::from_utf8(&bytes).is_err())
        {
            return false;
        }
        let kind = if kind.starts_with("text/plain") || kind == "UTF8_STRING" {
            TEXT
        } else {
            kind
        };
        let pinned = self
            .items
            .iter()
            .position(|v| v.data.kind == kind && *v.data.bytes == bytes)
            .is_some_and(|i| self.items.remove(i).pinned);
        // A failed insertion must not evict ordinary entries if pins alone
        // leave insufficient room for the incoming item.
        let protected = self
            .items
            .iter()
            .filter(|v| v.pinned)
            .map(|v| v.data.bytes.len())
            .sum::<usize>();
        if protected + bytes.len() > MAX_BYTES {
            return false;
        }
        while self.items.len() >= MAX_ENTRIES
            || self.items.iter().map(|e| e.data.bytes.len()).sum::<usize>() + bytes.len()
                > MAX_BYTES
        {
            let Some(i) = self.items.iter().rposition(|v| !v.pinned) else {
                return false;
            };
            self.items.remove(i);
        }
        self.serial += 1;
        self.items.insert(
            0,
            Entry {
                preview: None,
                id: self.serial,
                pinned,
                time: Entry::timestamp(),
                data: Data {
                    kind,
                    bytes: bytes.into(),
                },
            },
        );
        true
    }
    fn publish(&self, message: &str, copied: bool, paste_source: Option<u32>) -> Result<()> {
        let rows: Vec<_> = self.items.iter().map(|v| {
            let preview = if v.data.kind.starts_with("image/") {
                String::new()
            } else {
                std::str::from_utf8(&v.data.bytes).unwrap_or_default().chars().take(240).collect()
            };
            json!({"id":v.id,"pinned":v.pinned,"time":v.time,"mime":v.data.kind,"bytes":v.data.bytes.len(),"preview":preview})
        }).collect();
        writeln!(
            io::stdout().lock(),
            "{}",
            json!({"ok":true,"rows":rows,"paused":self.paused,"message":message,"copied":copied,"paste_source":paste_source})
        )?;
        Ok(())
    }
}
#[derive(Deserialize)]
#[serde(tag = "op", rename_all = "snake_case", deny_unknown_fields)]
enum Command {
    Pause { value: bool },
    Clear,
    Pin { id: u64 },
    Remove { id: u64 },
    Copy { id: u64 },
    Paste { source: u32, window: String },
    Preview { id: u64 },
    ReleasePreviews,
    Inspect { id: u64 },
    Transform { id: u64 },
    Stop,
}
/// Only requested on explicit paste. Never enable or update the journal.
pub(crate) fn paste_image() -> Result<Option<(&'static str, Vec<u8>)>> {
    wayland::paste_image()
}

pub fn run() -> Result<Value> {
    wayland::watch(None)?;
    Ok(json!({"ok":true,"stopped":true}))
}

/// Keep a bounded, immutable PNG snapshot available even if its file is moved.
/// This mode does not request the current selection or enable the journal.
pub fn image(path: &str) -> Result<Value> {
    use std::{fs::File, io::Read, os::unix::fs::OpenOptionsExt};
    const MAX_PNG: u64 = 128 * 1024 * 1024;
    let file = File::options().read(true).custom_flags(0o4000).open(path)?; // Linux O_NONBLOCK for FIFOs
    let meta = file.metadata()?;
    if !meta.is_file() || meta.len() > MAX_PNG {
        return Err(Error::new("invalid_value", tr::CLIPBOARD_PNG_REQUIRED));
    }
    let mut bytes = Vec::with_capacity(meta.len() as usize + 1);
    file.take(MAX_PNG + 1).read_to_end(&mut bytes)?;
    if bytes.len() as u64 > MAX_PNG
        || bytes.len() < 57
        || !bytes.starts_with(b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR")
        || !bytes.ends_with(b"\0\0\0\0IEND\xae\x42\x60\x82")
    {
        return Err(Error::new("invalid_value", tr::CLIPBOARD_INCOMPLETE_PNG));
    }
    wayland::watch(Some(Data {
        kind: "image/png",
        bytes: bytes.into(),
    }))?;
    Ok(json!({"ok":true,"stopped":true}))
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn large_images_do_not_discard_history_when_pins_prevent_insertion() {
        let mut h = History::default();
        for (i, len) in [(1, 8 * 1024 * 1024), (2, 1024)] {
            assert!(h.add("image/png", vec![i; len]));
            h.items[0].pinned = true;
        }
        assert!(h.add(TEXT, b"still here".to_vec()));
        assert!(!h.add("image/jpeg", vec![0; 8 * 1024 * 1024]));
        assert_eq!(h.items.len(), 3);
        assert_eq!(&*h.items[0].data.bytes, b"still here");
    }

    #[test]
    fn privacy_and_limits() {
        assert_eq!(
            choose(&[TEXT.into(), "application/x-kde-passwordManagerHint".into()]),
            None
        );
        assert_eq!(choose(&[TEXT.into(), PRIVATE.into()]), None);
        assert_eq!(
            choose(&[TEXT.into(), "image/png".into()]),
            Some("image/png")
        );
        let mut h = History::default();
        assert!(!h.add(TEXT, vec![1; limit(TEXT) + 1]));
        assert!(!h.add(TEXT, vec![255]));
        assert!(h.add(TEXT, b"pin".to_vec()));
        h.items[0].pinned = true;
        for i in 0..60 {
            h.add(TEXT, i.to_string().into_bytes());
        }
        assert_eq!(h.items.len(), MAX_ENTRIES);
        assert!(h.items.last().unwrap().pinned);
        h.add("UTF8_STRING", b"pin".to_vec());
        assert_eq!(h.items.len(), MAX_ENTRIES);
        assert!(h.items[0].pinned);
        h.paused = true;
        assert!(!h.add(TEXT, b"ignored".to_vec()));
    }
}
