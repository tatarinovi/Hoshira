//! zwlr_gamma_control_v1. Настройки монитора живут только до закрытия соединения.
use crate::{
    config::{Error, Result},
    wayland::{self, Poll, packet, string, word},
};
use std::{
    io::{Seek, Write},
    os::{fd::AsRawFd, unix::net::UnixStream},
    time::{Duration, Instant},
};

const DISPLAY: u32 = 1;
const REGISTRY: u32 = 2;
const MANAGER: &str = "zwlr_gamma_control_manager_v1";
const TIMEOUT: Duration = Duration::from_secs(1);

fn unavailable(reason: &str) -> Error {
    Error::new("night_light_unavailable", reason)
}

struct Output {
    global: u32,
    object: u32,
    can_release: bool,
    control: Option<u32>,
    size: usize,
    applied: Option<[f64; 3]>,
}

pub(super) struct Gamma {
    conn: UnixStream,
    manager: Option<(u32, u32)>,
    outputs: Vec<Output>,
    next: u32,
    free: Vec<u32>,
}

impl Gamma {
    pub(super) fn new() -> Result<Self> {
        wayland::connect()
            .and_then(Self::open)
            .map_err(connection_error)
    }

    fn open(mut conn: UnixStream) -> Result<Self> {
        conn.set_read_timeout(Some(TIMEOUT))?;
        conn.set_write_timeout(Some(TIMEOUT))?;
        conn.write_all(&packet(DISPLAY, 1, &[REGISTRY], None, &[]))?;
        let mut gamma = Self {
            conn,
            manager: None,
            outputs: Vec::new(),
            next: 3,
            free: Vec::new(),
        };
        gamma.sync()?;
        gamma.manager()?;
        Ok(gamma)
    }

    fn manager(&self) -> Result<u32> {
        self.manager.map(|(_, id)| id).ok_or_else(|| {
            unavailable("Композитор не предоставляет управление гаммой (wlr-gamma-control)")
        })
    }

    fn id(&mut self) -> u32 {
        self.free.pop().unwrap_or_else(|| {
            self.next += 1;
            self.next - 1
        })
    }

    fn sync(&mut self) -> Result<()> {
        let callback = self.id();
        self.conn
            .write_all(&packet(DISPLAY, 0, &[callback], None, &[]))?;
        let deadline = Instant::now() + TIMEOUT;
        while self.event()? != callback {
            if Instant::now() >= deadline {
                return Err(unavailable("Композитор не ответил вовремя"));
            }
        }
        Ok(())
    }

    fn event(&mut self) -> Result<u32> {
        let (id, op, args) = wayland::event(&mut self.conn)?;
        match (id, op) {
            (DISPLAY, 1) => self.free.push(word(&args)?),
            (REGISTRY, 0) => {
                let global = word(&args)?;
                let name = string(&args[4..])?;
                if name == MANAGER || name == "wl_output" {
                    let object = self.id();
                    let version = if name == MANAGER {
                        self.manager = Some((global, object));
                        1
                    } else {
                        let version = word(&args[args.len() - 4..])?.min(3);
                        self.outputs.push(Output {
                            global,
                            object,
                            can_release: version >= 3,
                            control: None,
                            size: 0,
                            applied: None,
                        });
                        version
                    };
                    self.conn.write_all(&packet(
                        REGISTRY,
                        0,
                        &[global],
                        Some(name),
                        &[version, object],
                    ))?;
                }
            }
            (REGISTRY, 1) => {
                let global = word(&args)?;
                if self.manager.is_some_and(|(name, _)| name == global) {
                    self.manager = None;
                }
                if let Some(i) = self.outputs.iter().position(|o| o.global == global) {
                    let output = self.outputs.swap_remove(i);
                    if let Some(control) = output.control {
                        self.conn.write_all(&packet(control, 1, &[], None, &[]))?;
                    }
                    if output.can_release {
                        self.conn
                            .write_all(&packet(output.object, 0, &[], None, &[]))?;
                    }
                }
            }
            _ => {
                if let Some(out) = self.outputs.iter_mut().find(|o| o.control == Some(id)) {
                    // failed может предшествовать global_remove. Проверяем оставшиеся выходы после sync.
                    out.size = if op == 0 { word(&args)? as usize } else { 0 };
                }
            }
        }
        Ok(id)
    }

    pub(super) fn apply(&mut self, rgb: [f64; 3]) -> Result<()> {
        self.update(rgb).map_err(connection_error)
    }

    fn update(&mut self, rgb: [f64; 3]) -> Result<()> {
        // При стабильной температуре только проверяем очередь событий для hotplug.
        let mut polls = [Poll::new(self.conn.as_raw_fd(), false)];
        let deadline = Instant::now() + TIMEOUT;
        loop {
            wayland::wait(&mut polls, 0)?;
            if !polls[0].ready() {
                break;
            }
            self.event()?;
            if Instant::now() >= deadline {
                return Err(unavailable("Не удалось прочитать события Wayland"));
            }
        }
        if self
            .outputs
            .iter()
            .any(|o| o.control.is_some() && o.size == 0)
        {
            self.sync()?;
        }
        loop {
            let manager = self.manager()?;
            if self.outputs.is_empty() {
                return Err(unavailable("Нет подключённых мониторов"));
            }
            let mut changed = false;
            for i in 0..self.outputs.len() {
                if self.outputs[i].control.is_none() {
                    let control = self.id();
                    let output = &mut self.outputs[i];
                    output.control = Some(control);
                    self.conn.write_all(&packet(
                        manager,
                        0,
                        &[control, output.object],
                        None,
                        &[],
                    ))?;
                    changed = true;
                }
            }
            if changed {
                self.sync()?;
                continue;
            }
            if self.outputs.iter().any(|o| !(2..=65536).contains(&o.size)) {
                return Err(unavailable(
                    "Монитор не поддерживает управление гаммой или его уже использует другая программа",
                ));
            }
            for out in &mut self.outputs {
                if out.applied == Some(rgb) {
                    continue;
                }
                let mut file = wayland::memory_file(c"hoshira-gamma")?;
                file.write_all(&ramps(out.size, rgb))?;
                file.rewind()?;
                let request = packet(out.control.unwrap(), 0, &[], None, &[]);
                wayland::send(&mut self.conn, &request, file.as_raw_fd())?;
                out.applied = Some(rgb);
                changed = true;
            }
            if !changed {
                return Ok(());
            }
            self.sync()?;
        }
    }
}

impl Drop for Gamma {
    fn drop(&mut self) {
        for control in self.outputs.iter().filter_map(|o| o.control) {
            let _ = self.conn.write_all(&packet(control, 1, &[], None, &[]));
        }
    }
}

fn connection_error(err: Error) -> Error {
    if err.code == "io" {
        unavailable("Не удалось изменить гамму через Wayland")
    } else {
        err
    }
}

fn ramps(size: usize, rgb: [f64; 3]) -> Vec<u8> {
    let mut bytes = Vec::with_capacity(size * 6);
    for factor in rgb {
        let step = factor * u16::MAX as f64 / (size - 1) as f64;
        for index in 0..size {
            bytes.extend(((index as f64 * step).round() as u16).to_ne_bytes());
        }
    }
    bytes
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{collections::VecDeque, fs::File, io::Read, thread};

    fn read(conn: &mut UnixStream, id: u32, op: u32) -> Vec<u8> {
        let mut header = [0; 8];
        conn.read_exact(&mut header).unwrap();
        assert_eq!(word(&header).unwrap(), id);
        let code = word(&header[4..]).unwrap();
        assert_eq!(code & 0xffff, op);
        let mut body = vec![0; (code >> 16) as usize - 8];
        conn.read_exact(&mut body).unwrap();
        body
    }

    fn reply(conn: &mut UnixStream) {
        let callback = word(&read(conn, DISPLAY, 0)).unwrap();
        let mut answer = packet(callback, 0, &[0], None, &[]);
        answer.extend(packet(DISPLAY, 1, &[callback], None, &[]));
        conn.write_all(&answer).unwrap();
    }

    fn advertise(conn: &mut UnixStream, supported: bool) {
        read(conn, DISPLAY, 1);
        conn.write_all(&packet(REGISTRY, 0, &[9], Some("wl_output"), &[4]))
            .unwrap();
        if supported {
            conn.write_all(&packet(REGISTRY, 0, &[10], Some(MANAGER), &[1]))
                .unwrap();
        }
        reply(conn);
    }

    fn binding(conn: &mut UnixStream) -> u32 {
        let args = read(conn, REGISTRY, 0);
        word(&args[args.len() - 4..]).unwrap()
    }

    fn control(conn: &mut UnixStream, manager: u32, output: u32, failed: bool) -> u32 {
        let args = read(conn, manager, 0);
        assert_eq!(word(&args[4..]).unwrap(), output);
        let id = word(&args).unwrap();
        let event = if failed {
            packet(id, 1, &[], None, &[])
        } else {
            packet(id, 0, &[3], None, &[])
        };
        conn.write_all(&event).unwrap();
        reply(conn);
        id
    }

    fn check_table(conn: &mut UnixStream, id: u32) {
        let mut fds = VecDeque::new();
        let mut bytes = [0; 8];
        let n = wayland::receive(conn, &mut bytes, &mut fds).unwrap();
        conn.read_exact(&mut bytes[n..]).unwrap();
        assert_eq!(&bytes[..], packet(id, 0, &[], None, &[]));
        let mut table = Vec::new();
        File::from(fds.pop_front().unwrap())
            .read_to_end(&mut table)
            .unwrap();
        assert_eq!(
            table,
            [0u16, 32768, 65535, 0, 16384, 32768, 0, 8192, 16384]
                .map(u16::to_ne_bytes)
                .concat()
        );
        reply(conn);
    }

    #[test]
    fn applies_once_per_output_and_releases_controls() {
        let (client, mut server) = UnixStream::pair().unwrap();
        let mut changes = server.try_clone().unwrap();
        let worker = thread::spawn(move || {
            advertise(&mut server, true);
            let first = binding(&mut server);
            let manager = binding(&mut server);
            let old = control(&mut server, manager, first, false);
            check_table(&mut server, old);
            let second = binding(&mut server);
            let new = control(&mut server, manager, second, false);
            check_table(&mut server, new);
            read(&mut server, old, 1);
            read(&mut server, first, 0);
            read(&mut server, new, 1);
        });
        let mut gamma = Gamma::open(client).unwrap();
        let rgb = [1.0, 0.5, 0.25];
        gamma.apply(rgb).unwrap();
        gamma.apply(rgb).unwrap();
        changes
            .write_all(&packet(REGISTRY, 0, &[11], Some("wl_output"), &[3]))
            .unwrap();
        gamma.apply(rgb).unwrap();
        changes
            .write_all(&packet(REGISTRY, 1, &[9], None, &[]))
            .unwrap();
        gamma.apply(rgb).unwrap();
        drop(gamma);
        worker.join().unwrap();
    }

    #[test]
    fn reports_unsupported_or_busy_output() {
        for supported in [false, true] {
            let (client, mut server) = UnixStream::pair().unwrap();
            let worker = thread::spawn(move || {
                advertise(&mut server, supported);
                let first = binding(&mut server);
                if supported {
                    let manager = binding(&mut server);
                    let id = control(&mut server, manager, first, true);
                    read(&mut server, id, 1);
                }
            });
            let result = Gamma::open(client).and_then(|mut g| g.apply([1.; 3]));
            assert_eq!(result.unwrap_err().code, "night_light_unavailable");
            worker.join().unwrap();
        }
    }
}
