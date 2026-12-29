//! Shared v1 wire subset of ext_data_control and zwlr_data_control.
//! IDs 1–7 are fixed, sources use monotonically increasing IDs from 8.
//! Only the first seat's regular selection is recorded.
mod paste;
use super::{
    socket::{self, Poll},
    *,
};
use std::{
    collections::{HashMap, VecDeque},
    env,
    fs::File,
    io::Read,
    os::{
        fd::{AsRawFd, OwnedFd},
        unix::net::UnixStream,
    },
    path::PathBuf,
    time::{Duration, Instant},
};
const DISPLAY: u32 = 1;
const REGISTRY: u32 = 2;
const DISCOVER: u32 = 3;
const SEAT: u32 = 4;
const MANAGER: u32 = 5;
const DEVICE: u32 = 6;
const INITIAL: u32 = 7;
const OWNER_ACK: u32 = 9; // 8 is the sole source in image mode.
const TIMEOUT: Duration = Duration::from_secs(3);

fn invalid() -> Error {
    Error::new("clipboard_protocol", "Некорректное сообщение Wayland")
}
fn word(bytes: &[u8]) -> Result<u32> {
    Ok(u32::from_ne_bytes(
        bytes.get(..4).ok_or_else(invalid)?.try_into().unwrap(),
    ))
}
fn string(bytes: &[u8]) -> Result<&str> {
    let len = word(bytes)? as usize;
    let data = bytes
        .get(4..4 + len)
        .and_then(|b| b.strip_suffix(&[0]))
        .ok_or_else(invalid)?;
    std::str::from_utf8(data).map_err(|_| invalid())
}
fn packet(id: u32, op: u32, first: &[u32], text: Option<&str>, last: &[u32]) -> Vec<u8> {
    let mut bytes = Vec::new();
    for x in [id, op].iter().chain(first) {
        bytes.extend(x.to_ne_bytes());
    }
    if let Some(s) = text {
        bytes.extend(((s.len() + 1) as u32).to_ne_bytes());
        bytes.extend(s.as_bytes());
        bytes.resize((bytes.len() + 1).next_multiple_of(4), 0);
    }
    for x in last {
        bytes.extend(x.to_ne_bytes());
    }
    let code = (bytes.len() as u32) << 16 | op;
    bytes[4..8].copy_from_slice(&code.to_ne_bytes());
    bytes
}
struct Input {
    socket: UnixStream,
    kind: &'static str,
    bytes: Vec<u8>,
    deadline: Instant,
}
struct Output {
    file: File,
    bytes: Arc<Vec<u8>>,
    offset: usize,
    deadline: Instant,
}
#[derive(Default)]
struct State {
    globals: HashMap<String, u32>,
    offers: HashMap<u32, Vec<String>>,
    sources: HashMap<u32, Data>,
    descriptors: VecDeque<OwnedFd>,
    history: History,
    paste_image: bool,
    image: Option<Data>,
    source: u32,
    keyboard_manager: u32,
    pending_paste: Option<paste::Pending>,
    ready: bool,
    input: Option<Input>,
    outputs: Vec<Output>,
}
impl State {
    fn own(&mut self, conn: &mut UnixStream, data: Data) -> Result<()> {
        self.cancel_paste()?;
        self.source += 1;
        let sid = self.source;
        conn.write_all(&packet(MANAGER, 0, &[sid], None, &[]))?;
        // Only replayed entries need loop protection. A new screenshot is a
        // normal PNG selection, even though its owner also runs Hoshira.
        for mime in data
            .formats()
            .into_iter()
            .chain(self.image.is_none().then_some(PRIVATE))
        {
            conn.write_all(&packet(sid, 0, &[], Some(mime), &[]))?;
        }
        self.sources.insert(sid, data);
        conn.write_all(&packet(DEVICE, 0, &[sid], None, &[]))?;

        Ok(())
    }
    fn bind(&mut self, conn: &mut UnixStream) -> Result<()> {
        for (interfaces, id) in [
            (&["wl_seat"][..], SEAT),
            (
                &[
                    "ext_data_control_manager_v1",
                    "zwlr_data_control_manager_v1",
                ][..],
                MANAGER,
            ),
        ] {
            let name = interfaces
                .iter()
                .find(|n| self.globals.contains_key(**n))
                .ok_or_else(|| {
                    Error::new(
                        "clipboard_unsupported",
                        "Композитор не предоставляет data-control или устройство ввода",
                    )
                })?;
            conn.write_all(&packet(
                REGISTRY,
                0,
                &[self.globals[*name]],
                Some(name),
                &[1, id],
            ))?;
        }
        conn.write_all(&packet(MANAGER, 1, &[DEVICE, SEAT], None, &[]))?;
        conn.write_all(&packet(DISPLAY, 0, &[INITIAL], None, &[]))?;
        Ok(())
    }
    fn event(&mut self, conn: &mut UnixStream, id: u32, op: u32, args: &[u8]) -> Result<()> {
        if op == 0
            && self
                .pending_paste
                .as_mut()
                .is_some_and(|p| p.acknowledge(id))
        {
            return Ok(());
        }
        match (id, op) {
            (DISPLAY, 0) => return Err(invalid()),
            (REGISTRY, 0) if !self.ready => {
                let name = string(args.get(4..).ok_or_else(invalid)?)?;
                self.globals.entry(name.to_string()).or_insert(word(args)?);
            }
            (DISCOVER, 0) => self.bind(conn)?,
            (INITIAL, 0) => {
                if self.paste_image {
                    self.ready = true;
                } else if let Some(data) = self.image.clone() {
                    self.own(conn, data)?;
                    // Sync after set_selection to acknowledge ownership only after
                    // the compositor has processed the request.
                    conn.write_all(&packet(DISPLAY, 0, &[OWNER_ACK], None, &[]))?;
                } else {
                    self.ready = true;
                    self.history.publish("", false, None)?;
                }
            }
            (OWNER_ACK, 0) if self.image.is_some() => {
                self.ready = true;
                writeln!(
                    io::stdout().lock(),
                    "{}",
                    json!({"ok":true,"event":"copied"})
                )?;
            }
            // A one-shot PNG owner never inspects offers or requests a payload.
            (DEVICE, 0) if self.image.is_some() => {
                conn.write_all(&packet(word(args)?, 1, &[], None, &[]))?;
            }
            (DEVICE, 1 | 3) if self.image.is_some() => {}
            (DEVICE, 0) => {
                self.offers.insert(word(args)?, Vec::new());
            }
            (DEVICE, 1 | 3) => {
                let offer = word(args)?;
                if offer == 0 {
                    if op == 1 {
                        self.cancel_paste()?;
                    }
                    return Ok(());
                }
                let types = self.offers.remove(&offer).ok_or_else(invalid)?;
                // Our own echo precedes sync. A later selection supersedes it
                // even if it carries another Hoshira instance's private marker.
                if op == 1 && self.pending_paste.is_some_and(|p| !p.is_echo(&types)) {
                    self.cancel_paste()?;
                }
                let kind = if self.paste_image {
                    // Explicit paste can also read a replayed image.
                    KINDS[..2]
                        .iter()
                        .copied()
                        .find(|k| types.iter().any(|t| t == k))
                } else if self.ready && !self.history.paused {
                    choose(&types)
                } else {
                    None
                };
                if op == 1
                    && let Some(kind) = kind
                {
                    let (reader, writer) = UnixStream::pair()?;
                    reader.set_nonblocking(true)?;
                    socket::send(
                        conn,
                        &packet(offer, 0, &[], Some(kind), &[]),
                        writer.as_raw_fd(),
                    )?;
                    self.input = Some(Input {
                        socket: reader,
                        kind,
                        bytes: Vec::new(),
                        deadline: Instant::now() + TIMEOUT,
                    });
                }
                conn.write_all(&packet(offer, 1, &[], None, &[]))?;
            }
            (DEVICE, 2) => {
                return Err(Error::new(
                    "clipboard_unavailable",
                    "Устройство ввода отключено",
                ));
            }
            (_, 0) if self.offers.contains_key(&id) => {
                let types = self.offers.get_mut(&id).unwrap();
                // Never accept a selection whose hint list had to be truncated.
                let mime = string(args)?;
                if mime.len() > 256 && types.len() <= 128 {
                    types.push(PRIVATE.into());
                } else if types.len() < 128 {
                    types.push(mime.to_owned());
                } else if types.len() == 128 {
                    types.push(PRIVATE.into());
                }
            }
            (_, 0) if self.sources.contains_key(&id) => {
                let fd = self.descriptors.pop_front().ok_or_else(invalid)?;
                let data = &self.sources[&id];
                if data.formats().contains(&string(args)?)
                    && self.outputs.len() < 4
                    && socket::nonblocking(&fd).is_ok()
                {
                    self.outputs.push(Output {
                        file: fd.into(),
                        bytes: data.bytes.clone(),
                        offset: 0,
                        deadline: Instant::now() + TIMEOUT,
                    });
                }
            }
            (_, 1) if self.sources.remove(&id).is_some() => {
                if self.pending_paste.is_some_and(|p| p.source == id) {
                    self.cancel_paste()?;
                }
                conn.write_all(&packet(id, 1, &[], None, &[]))?
            }
            _ => {}
        }
        Ok(())
    }
    fn command(&mut self, conn: &mut UnixStream, cmd: Command) -> Result<bool> {
        let mut message = "";
        let mut copied = false;
        match cmd {
            Command::Stop => return Ok(false),
            Command::Pause { value } => {
                self.input = None;
                self.history.paused = value;
            }
            Command::Clear => {
                self.input = None;
                self.history.items.clear();
            }
            Command::Remove { id } => self.history.items.retain(|v| v.id != id),
            Command::Pin { id } => {
                if let Some(row) = self.history.items.iter_mut().find(|v| v.id == id) {
                    row.pinned = !row.pinned;
                }
            }
            Command::Inspect { id } | Command::Transform { id } => {
                let action = self
                    .history
                    .items
                    .iter()
                    .find(|v| v.id == id)
                    .and_then(actions::inspect);
                if matches!(cmd, Command::Inspect { .. }) {
                    writeln!(
                        io::stdout().lock(),
                        "{}",
                        json!({"ok":true,"action_id":id,"action":action})
                    )?;
                    return Ok(true);
                }
                if let Some(item) = action.filter(|a| a.kind != "folder") {
                    self.own(
                        conn,
                        Data {
                            kind: TEXT,
                            bytes: Arc::new(item.value.into_bytes()),
                        },
                    )?;
                    copied = true;
                } else {
                    message = "Запись больше недоступна";
                }
            }
            Command::Preview { id } => {
                let source = self
                    .history
                    .items
                    .iter_mut()
                    .find(|row| row.id == id)
                    .and_then(Entry::preview_url);
                writeln!(
                    io::stdout().lock(),
                    "{}",
                    json!({"ok":true,"preview_id":id,"source":source})
                )?;
                return Ok(true);
            }
            Command::Paste { source, window } => {
                self.paste(conn, source, &window)?;
                return Ok(true);
            }
            Command::Copy { id } => {
                if let Some(i) = self.history.items.iter().position(|v| v.id == id) {
                    self.own(conn, self.history.items[i].data.clone())?;
                    self.pending_paste = Some(paste::Pending::new(self.source));
                    // Our private Wayland offer is ignored by the history listener.
                    let mut row = self.history.items.remove(i);
                    row.time = Entry::timestamp();
                    self.history.items.insert(0, row);
                    copied = true;
                } else {
                    message = "Запись уже удалена";
                }
            }
        }
        self.history.publish(
            message,
            copied,
            self.pending_paste.filter(|_| copied).map(|p| p.source),
        )?;
        Ok(true)
    }
    fn transfers(&mut self, events: &[Poll]) -> Result<()> {
        let now = Instant::now();
        for i in (0..self.outputs.len()).rev() {
            let out = &mut self.outputs[i];
            if out.deadline > now {
                if !events[i + 3].ready() {
                    continue;
                }
                match out.file.write(&out.bytes[out.offset..]) {
                    Ok(n) if n > 0 => {
                        out.offset += n;
                        if out.offset < out.bytes.len() {
                            continue;
                        }
                    }
                    Err(err) if err.kind() == io::ErrorKind::WouldBlock => continue,
                    _ => {}
                }
            }
            self.outputs.swap_remove(i);
        }
        if let Some(mut input) = self.input.take() {
            if now >= input.deadline {
                return Ok(());
            }
            if !events[2].ready() {
                self.input = Some(input);
                return Ok(());
            }
            let mut chunk = [0; 65536];
            match input.socket.read(&mut chunk) {
                Ok(0) => {
                    if self.history.add(input.kind, input.bytes) {
                        self.history.publish("", false, None)?;
                    } else {
                        self.history.publish(
                            "Неподдерживаемые данные или журнал заполнен",
                            false,
                            None,
                        )?;
                    }
                }
                Ok(n) if input.bytes.len() + n <= limit(input.kind) => {
                    input.bytes.extend_from_slice(&chunk[..n]);
                    self.input = Some(input);
                }
                Ok(_) => self
                    .history
                    .publish("Слишком большой объект пропущен", false, None)?,
                Err(err) if err.kind() == io::ErrorKind::WouldBlock => self.input = Some(input),
                Err(_) => {}
            }
        }
        Ok(())
    }
}
pub(super) fn watch(image: Option<Data>) -> Result<()> {
    run(image, false).map(|_| ())
}

pub(super) fn paste_image() -> Result<Option<(&'static str, Vec<u8>)>> {
    run(None, true)
}

fn run(image: Option<Data>, paste_image: bool) -> Result<Option<(&'static str, Vec<u8>)>> {
    let display = env::var_os("WAYLAND_DISPLAY")
        .map(PathBuf::from)
        .ok_or_else(|| Error::new("no_wayland", "Нет сеанса Wayland"))?;
    let path = if display.is_absolute() {
        display
    } else {
        crate::config::absolute("XDG_RUNTIME_DIR")
            .ok_or_else(invalid)?
            .join(display)
    };
    let mut conn = UnixStream::connect(path)?;
    conn.set_write_timeout(Some(TIMEOUT))?;
    conn.write_all(&packet(DISPLAY, 1, &[REGISTRY], None, &[]))?;
    conn.write_all(&packet(DISPLAY, 0, &[DISCOVER], None, &[]))?;
    let mut state = State {
        source: INITIAL,
        image,
        paste_image,
        ..Default::default()
    };
    let paste_deadline = paste_image.then(|| Instant::now() + TIMEOUT);
    let mut control = Vec::new();
    let mut pending = Vec::new();
    let mut bytes = [0; 8192];
    let mut stdin = io::stdin().lock();
    loop {
        let mut events = vec![
            Poll::new(conn.as_raw_fd(), false),
            Poll::new(if paste_image { -1 } else { stdin.as_raw_fd() }, false),
            Poll::new(
                state.input.as_ref().map_or(-1, |i| i.socket.as_raw_fd()),
                false,
            ),
        ];
        events.extend(
            state
                .outputs
                .iter()
                .map(|o| Poll::new(o.file.as_raw_fd(), true)),
        );
        let timeout = state
            .outputs
            .iter()
            .map(|o| o.deadline)
            .chain(state.input.iter().map(|i| i.deadline))
            .chain(paste_deadline)
            .chain(state.pending_paste.map(|p| p.deadline))
            .min()
            .map_or(-1, |deadline| {
                deadline
                    .saturating_duration_since(Instant::now())
                    .as_millis() as i32
                    + 1
            });
        socket::wait(&mut events, timeout)?;
        if paste_deadline.is_some_and(|deadline| Instant::now() >= deadline) {
            return Err(Error::new("clipboard_timeout", "Нет ответа от Wayland"));
        }
        if state
            .pending_paste
            .is_some_and(|p| Instant::now() >= p.deadline)
        {
            state.cancel_paste()?;
        }
        if !paste_image {
            state.transfers(&events)?;
        }
        if events[1].ready() {
            let n = stdin.read(&mut bytes)?;
            if n == 0 {
                break;
            }
            if state.image.is_some() {
                // In image mode stdin only controls owner lifetime.
                continue;
            }
            control.extend_from_slice(&bytes[..n]);
            while let Some(end) = control.iter().position(|&b| b == b'\n') {
                let cmd = serde_json::from_slice(&control[..end])
                    .map_err(|_| Error::new("invalid_command", "Неизвестная команда буфера"))?;
                control.drain(..=end);
                if !state.command(&mut conn, cmd)? {
                    return Ok(None);
                }
            }
            if control.len() > 1024 {
                return Err(invalid());
            }
        }
        if events[0].ready() {
            let n = socket::receive(&conn, &mut bytes, &mut state.descriptors)?;
            if n == 0 {
                return Err(Error::new("no_wayland", "Связь с Wayland потеряна"));
            }
            pending.extend_from_slice(&bytes[..n]);
            while pending.len() >= 8 {
                let id = word(&pending)?;
                let value = word(&pending[4..])?;
                let size = (value >> 16) as usize;
                if size < 8 || size % 4 != 0 {
                    return Err(invalid());
                }
                if pending.len() < size {
                    break;
                }
                state.event(&mut conn, id, value & 0xffff, &pending[8..size])?;
                if paste_image && state.ready {
                    // The initial sync has delivered all current offers. Ignore
                    // later selection changes and read only this one payload.
                    let Some(mut input) = state.input else {
                        return Ok(None);
                    };
                    input.socket.set_nonblocking(false)?;
                    let mut buf = [0; 65536];
                    loop {
                        let time = input.deadline.saturating_duration_since(Instant::now());
                        if time.is_zero() {
                            return Err(Error::new(
                                "clipboard_timeout",
                                "Нет ответа от владельца буфера",
                            ));
                        }
                        input.socket.set_read_timeout(Some(time))?;
                        let n = input.socket.read(&mut buf)?;
                        if n == 0 {
                            return Ok(Some((input.kind, input.bytes)));
                        }
                        if input.bytes.len() + n > limit(input.kind) {
                            return Err(Error::new("invalid_value", "Изображение больше 8 МиБ"));
                        }
                        input.bytes.extend_from_slice(&buf[..n]);
                    }
                }
                if state.image.is_some() && state.source > INITIAL && state.sources.is_empty() {
                    if !state.ready {
                        return Err(Error::new(
                            "clipboard_unavailable",
                            "Буфер уже занят другим приложением",
                        ));
                    }
                    return Ok(None);
                }
                pending.drain(..size);
            }
            if pending.is_empty() && control.is_empty() {
                state.finish_paste(&mut conn)?;
            }
        }
    }
    Ok(None)
}
