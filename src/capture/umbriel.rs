//! zwlr_screencopy_manager_v1 v1. Один выход и один переиспользуемый wl_buffer.
use super::{Region, Result, failure};
use crate::i18n as tr;
use crate::wayland::{self, packet, string, word};
use std::{
    fs::File,
    io::Write,
    os::{
        fd::AsRawFd,
        unix::{fs::FileExt, net::UnixStream},
    },
    time::{Duration, Instant},
};

const DISPLAY: u32 = 1;
const REGISTRY: u32 = 2;
const SHM: u32 = 4;
const MANAGER: u32 = 5;
const FIRST_OUTPUT: u32 = 6;

fn event(conn: &mut UnixStream) -> Result<(u32, u32, Vec<u8>)> {
    wayland::event(conn).map_err(|err| match err.code {
        "wayland_protocol" => failure(tr::CAPTURE_WAYLAND_ERROR),
        _ => err,
    })
}

fn bind(conn: &mut UnixStream, target: &str) -> Result<(u32, u32)> {
    conn.write_all(&packet(DISPLAY, 1, &[REGISTRY], None, &[]))?;
    conn.write_all(&packet(DISPLAY, 0, &[3], None, &[]))?;
    let mut next = FIRST_OUTPUT;
    let mut bindings = Vec::new();
    loop {
        let (id, op, data) = event(conn)?;
        if id == 3 {
            break;
        }
        if id != REGISTRY || op != 0 {
            continue;
        }
        let global = word(&data)?;
        let name = string(&data[4..])?;
        let (object, version) = match name {
            "wl_shm" => (SHM, 1),
            "zwlr_screencopy_manager_v1" => (MANAGER, 1),
            "wl_output" if word(&data[data.len() - 4..])? >= 4 => {
                next += 1;
                (next - 1, 4)
            }
            _ => continue,
        };
        bindings.push((object, version, global, name.to_owned()));
    }
    bindings.sort();
    if bindings.first().map(|b| b.0) != Some(SHM) || bindings.get(1).map(|b| b.0) != Some(MANAGER) {
        return Err(failure(tr::CAPTURE_UMBRIEL_DENIED));
    }
    for (object, version, global, name) in bindings {
        conn.write_all(&packet(
            REGISTRY,
            0,
            &[global],
            Some(&name),
            &[version, object],
        ))?;
    }
    conn.write_all(&packet(DISPLAY, 0, &[next], None, &[]))?;
    loop {
        let (id, op, data) = event(conn)?;
        if id == next {
            return Err(failure(tr::CAPTURE_OUTPUT_MISSING));
        }
        if (FIRST_OUTPUT..next).contains(&id) && op == 4 && string(&data)? == target {
            return Ok((id, next + 1));
        }
    }
}

pub(super) struct Stream {
    conn: UnixStream,
    output: u32,
    pointer: u32,
    pool: u32,
    next_frame: u32,
    file: File,
    pixels: Vec<u8>,
    width: u32,
    height: u32,
    format: Option<u32>,
}
impl Stream {
    pub fn open(target: &str, pointer: &str, region: &Region) -> Result<Self> {
        let mut conn = wayland::connect()?;
        conn.set_read_timeout(Some(Duration::from_secs(3)))?;
        conn.set_write_timeout(Some(Duration::from_secs(3)))?;
        let (output, pool) = bind(&mut conn, target)?;
        let [w, h] = region.size;
        let bytes = w * h * 4;
        if bytes > 256 * 1024 * 1024 {
            return Err(failure(tr::CAPTURE_FRAME_TOO_LARGE));
        }
        let file = wayland::memory_file(c"hoshira-frame")?;
        file.set_len(bytes)?;
        wayland::send(
            &mut conn,
            &packet(SHM, 0, &[pool, bytes as u32], None, &[]),
            file.as_raw_fd(),
        )?;
        let mut stream = Self {
            conn,
            output,
            pointer: u32::from(pointer == "true"),
            pool,
            next_frame: pool + 1,
            file,
            pixels: vec![0; bytes as usize],
            width: w as u32,
            height: h as u32,
            format: None,
        };
        stream.grab()?;
        Ok(stream)
    }
    fn grab(&mut self) -> Result<()> {
        let frame = self.next_frame;
        let buffer = self.pool + 2;
        self.next_frame = (frame + 1).max(buffer + 1);
        let conn = &mut self.conn;
        conn.write_all(&packet(
            MANAGER,
            0,
            &[frame, self.pointer, self.output],
            None,
            &[],
        ))?;
        let mut attached = false;
        loop {
            let (id, op, data) = event(conn)?;
            if id != frame {
                continue;
            }
            match op {
                0 if data.len() == 16 && !attached => {
                    let fmt = word(&data)?;
                    let (w, h) = (self.width, self.height);
                    if !matches!(fmt, 0 | 1 | 0x34324241 | 0x34324258)
                        || word(&data[4..])? != w
                        || word(&data[8..])? != h
                        || word(&data[12..])? != 4 * w
                        || self.format.is_some_and(|f| f != fmt)
                    {
                        return Err(failure(format!(
                            tr::template!(capture_frame_format_changed),
                            fmt = fmt
                        )));
                    }
                    if self.format.is_none() {
                        conn.write_all(&packet(
                            self.pool,
                            0,
                            &[buffer, 0, w, h, 4 * w, fmt],
                            None,
                            &[],
                        ))?;
                        self.format = Some(fmt);
                    }
                    conn.write_all(&packet(frame, 0, &[buffer], None, &[]))?;
                    attached = true;
                }
                1 if word(&data)? == 0 => (),
                2 if attached => {
                    conn.write_all(&packet(frame, 1, &[], None, &[]))?;
                    self.file.read_exact_at(&mut self.pixels, 0)?;
                    return Ok(());
                }
                _ => return Err(failure(tr::CAPTURE_FRAME_FAILED)),
            }
        }
    }
    pub fn configure(&self, cmd: &mut std::process::Command) {
        configure(cmd, self.width, self.height, self.format)
    }
    pub fn feed(mut self, mut pipe: impl Write, fps: Option<u8>) -> Result<()> {
        let mut next = Instant::now();
        loop {
            pipe.write_all(&self.pixels)?;
            let Some(fps) = fps else { return Ok(()) };
            next += Duration::from_secs_f64(1. / fps as f64);
            std::thread::sleep(next.saturating_duration_since(Instant::now()));
            next = next.max(Instant::now());
            self.grab()?;
        }
    }
}
pub(super) fn configure(
    cmd: &mut std::process::Command,
    width: u32,
    height: u32,
    format: Option<u32>,
) {
    let format = if matches!(format, Some(0 | 1)) {
        "bgrx"
    } else {
        "rgbx"
    };
    cmd.args([
        "fdsrc",
        "do-timestamp=true",
        "is-live=true",
        "!",
        "rawvideoparse",
        "framerate=0/1",
        &format!("width={}", width),
        &format!("height={}", height),
        &format!("format={format}"),
    ]);
}
