// The CLI holds the snapshot in memory across a managed restart.
// The socket name exists only during the handover in the private runtime dir.
use super::{REPLY_LIMIT, call, notices::ARCHIVE_BYTES, receive, send, socket_path};
use crate::config::{Error, Result};
use serde::Deserialize;
use serde_json::{Value, json};
use std::{
    fs,
    io::{self, BufReader, Write},
    os::unix::{
        fs::FileTypeExt,
        net::{UnixListener, UnixStream},
    },
    path::{Path, PathBuf},
    thread,
    time::{Duration, Instant},
};

#[derive(Default, Deserialize)]
pub(super) struct Snapshot {
    #[serde(flatten)]
    pub inbox: Option<super::notices::Inbox>,
    pub performance: Value,
}

pub struct Transfer {
    path: PathBuf,
    listener: UnixListener,
    state: Value,
    _lock: fs::File,
}

impl Drop for Transfer {
    fn drop(&mut self) {
        let _ = fs::remove_file(&self.path);
    }
}

impl Transfer {
    pub fn prepare() -> Result<Option<Self>> {
        let socket = socket_path()?;
        if !socket.exists() {
            return Ok(None);
        }
        let lock = fs::File::options()
            .create(true)
            .truncate(false)
            .write(true)
            .open(socket.with_extension("handover.lock"))?;
        lock.try_lock().map_err(|e| Error::new("busy", e))?;
        let mut state = match call(json!({"v":1,"op":"notifications"})) {
            Err(e) if e.code == "unavailable" => return Ok(None),
            other => other?,
        };
        // Use existing v1 operations so upgrades from the previous release work too.
        state["performance"] = call(json!({"v":1,"op":"performance"}))?["performance"].take();
        let path = socket.with_extension("handover");
        if fs::symlink_metadata(&path).is_ok_and(|m| m.file_type().is_socket()) {
            fs::remove_file(&path)?;
        }
        let listener = UnixListener::bind(&path)?;
        listener.set_nonblocking(true)?;
        Ok(Some(Self {
            path,
            listener,
            state,
            _lock: lock,
        }))
    }

    pub fn deliver(self) -> Result<bool> {
        let deadline = Instant::now() + Duration::from_secs(3);
        loop {
            match self.listener.accept() {
                Ok((stream, _)) => {
                    stream.set_write_timeout(Some(Duration::from_secs(2)))?;
                    send_snapshot(&stream, &self.state)?;
                    return Ok(true);
                }
                Err(e) if e.kind() == io::ErrorKind::WouldBlock => {
                    if Instant::now() >= deadline {
                        return Ok(false);
                    }
                    thread::sleep(Duration::from_millis(20));
                }
                Err(e) => return Err(e.into()),
            }
        }
    }
}

// Preserve the unchanged v1 frame for small archives. For large ones, keep the
// ordinary frame guard and transfer only notification rows in a bounded sequence.
fn send_snapshot(mut stream: &UnixStream, state: &Value) -> Result<()> {
    let data = serde_json::to_vec(state).unwrap();
    if data.len() < REPLY_LIMIT as usize {
        stream.write_all(&data)?;
        stream.write_all(b"\n")?;
        return Ok(());
    }
    drop(data);
    let mut header = json!({"v":1, "performance":state["performance"], "unread_count": state["unread_count"],
        "notification_storage_error": state["notification_storage_error"]==true});
    for field in ["notifications", "snoozed"] {
        header[format!("{field}_rows")] = json!(state[field].as_array().map_or(0, Vec::len));
    }
    send(stream, &header)?;
    let mut output = io::BufWriter::new(stream);
    for field in ["notifications", "snoozed"] {
        if let Some(rows) = state[field].as_array() {
            for row in rows {
                writeln!(output, "{row}")?;
            }
        }
    }
    output.flush()?;
    Ok(())
}

fn read_snapshot(reader: &mut impl io::BufRead) -> Result<Snapshot> {
    let mut data = receive(reader, REPLY_LIMIT)?.unwrap_or_default();
    if data.get("notifications_rows").is_some() {
        // All rows together must fit in a private archive. Never allocate from a wire count.
        let mut bounded = std::io::Read::take(reader, ARCHIVE_BYTES + 1024);
        for field in ["notifications", "snoozed"] {
            let count = data[format!("{field}_rows")]
                .as_u64()
                .ok_or_else(|| Error::new("invalid_history", "Invalid row count"))?;
            let mut rows = Vec::new();
            for _ in 0..count {
                let row = receive(&mut bounded, super::LIMIT * 2)?
                    .filter(|n| n["key"].is_string() && n["received_ms"].is_u64())
                    .ok_or_else(|| Error::new("invalid_history", "Invalid notification row"))?;
                rows.push(row);
            }
            data[field] = Value::Array(rows);
        }
    }
    serde_json::from_value(data).map_err(|e| Error::new("invalid_history", e))
}

pub(super) fn take(socket: &Path) -> Snapshot {
    let read = || -> Result<Snapshot> {
        let stream = UnixStream::connect(socket.with_extension("handover"))?;
        stream.set_read_timeout(Some(Duration::from_secs(5)))?;
        read_snapshot(&mut BufReader::new(stream))
    };
    read().unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reject_invalid_notification_handover() {
        let header = br#"{"v":1,"notifications_rows":1,"snoozed_rows":0,"performance":null}
"#;
        for bad in [
            Vec::new(),
            b"null\n".to_vec(),
            vec![b'a'; (super::super::LIMIT * 2) as usize],
        ] {
            let bytes = [header.as_slice(), &bad].concat();
            assert!(read_snapshot(&mut bytes.as_slice()).is_err());
        }
    }

    #[test]
    fn large_notification_handover() {
        let (reader, writer) = UnixStream::pair().unwrap();
        let text = "x".repeat(60_000);
        let make = |i: u32| json!({"key":i.to_string(),"app":"Mail","summary":"title","body":text,"received_ms":1234});
        let entries: Vec<Value> = (0u32..145).map(make).collect();
        let state = json!({"performance":{"sample":1},"notifications":entries,
            "snoozed":[make(145)], "notification_storage_error":true, "unread_count":123});
        let send = thread::spawn(move || send_snapshot(&writer, &state).unwrap());
        let snapshot = read_snapshot(&mut BufReader::new(reader)).unwrap();
        send.join().unwrap();
        assert_eq!(snapshot.performance["sample"], 1);
        let mut result = json!({});
        snapshot.inbox.unwrap().describe(&mut result);
        assert_eq!(result["notifications"].as_array().unwrap().len(), 145);
        assert_eq!(result["snoozed"][0]["key"], "145");
        assert_eq!(result["unread_count"], 123);
        assert_eq!(result["notification_storage_error"], true);
    }
}
