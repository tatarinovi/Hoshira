// The CLI holds the snapshot in memory across a managed restart.
// The socket name exists only during the handover in the private runtime dir.
use super::{call, receive, send, socket_path};
use crate::config::{Error, Result};
use serde::Deserialize;
use serde_json::{Value, json};
use std::{
    fs,
    io::{self, BufReader},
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
    pub notifications: Vec<Value>,
    pub unread_count: usize,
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
                    send(&stream, &self.state)?;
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

pub(super) fn take(socket: &Path) -> Snapshot {
    let read = || -> Result<Snapshot> {
        let stream = UnixStream::connect(socket.with_extension("handover"))?;
        stream.set_read_timeout(Some(Duration::from_secs(5)))?;
        let data = receive(&mut BufReader::new(stream), 8 * 1024 * 1024)?.unwrap_or_default();
        let mut saved: Snapshot = serde_json::from_value(data).unwrap_or_default();
        saved
            .notifications
            .retain(|n| n["key"].is_string() && n["received_ms"].is_u64());
        saved.notifications.truncate(50);
        saved.unread_count = saved.unread_count.min(saved.notifications.len());
        Ok(saved)
    };
    read().unwrap_or_default()
}
