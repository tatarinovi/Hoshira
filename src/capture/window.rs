//! Umbriel 1.1 uses the ext-foreign-toplevel-list identifier as its native IPC id.
//! Only bind a toplevel source. A rejected frame must never turn into an output grab.
use super::{Result, failure};
use crate::{
    i18n as tr,
    wayland::{self, packet, string, word},
};
use std::{
    io::Write,
    os::{
        fd::AsRawFd,
        unix::{fs::FileExt, net::UnixStream},
    },
    time::{Duration, Instant},
};

const REGISTRY: u32 = 2;
const LIST: u32 = 4;
const SOURCES: u32 = 5;
const COPY: u32 = 6;
const SHM: u32 = 7;
const SOURCE: u32 = 9;
const SESSION: u32 = 10;
const POOL: u32 = 11;
const BUFFER: u32 = 12;
const FRAME: u32 = 13;

pub(super) struct Image {
    pub width: u32,
    pub height: u32,
    pub format: u32,
    pub pixels: Vec<u8>,
}

fn active() -> Result<String> {
    let w = crate::umbriel::query("focused-window")?;
    w["id"]
        .as_str()
        .filter(|id| {
            !id.is_empty()
                && w["active"] == true
                && w["visible"] == true
                && w["minimized"] == false
                && w["tab_hidden"] == false
        })
        .map(str::to_owned)
        .ok_or_else(|| failure(tr::CAPTURE_SOURCE_UNVERIFIED))
}

// Geometry is global and logical. Keep the native handles private to the
// frozen editor process. The picker only returns an index into this snapshot.
#[derive(serde::Serialize)]
pub(super) struct Hit {
    #[serde(skip)]
    pub id: String,
    #[serde(skip)]
    pub output: String,
    pub x: f64,
    pub y: f64,
    w: f64,
    h: f64,
}

pub(super) fn hits(output: &str) -> Option<Vec<Hit>> {
    if !crate::compositor::umbriel() {
        return None;
    }
    let outputs = crate::umbriel::query("outputs").ok()?;
    let screen = outputs.as_array()?.iter().find(|o| o["name"] == output)?;
    let left = screen["position"]["x"].as_f64()?;
    let top = screen["position"]["y"].as_f64()?;
    let width = screen["logical_size"]["width"].as_f64()?;
    let height = screen["logical_size"]["height"].as_f64()?;
    let windows = crate::umbriel::query("windows").ok()?;
    let mut rows: Vec<_> = windows
        .as_array()?
        .iter()
        .filter(|w| {
            w["output"] == output
                && w["visible"] == true
                && w["minimized"] == false
                && w["tab_hidden"] == false
        })
        .collect();
    // Umbriel orders each layer front to back, including unfocused floaters.
    rows.sort_by_key(|w| (w["fullscreen"] != true, w["floating"] != true));
    let mut result = Vec::new();
    for row in rows {
        let x = row["x"].as_f64()? - left;
        let y = row["y"].as_f64()? - top;
        let right = (x + row["w"].as_f64()?).min(width);
        let bottom = (y + row["h"].as_f64()?).min(height);
        let x = x.max(0.0);
        let y = y.max(0.0);
        if right > x && bottom > y {
            result.push(Hit {
                output: output.to_owned(),
                id: row["id"].as_str()?.to_owned(),
                x,
                y,
                w: right - x,
                h: bottom - y,
            });
        }
    }
    Some(result)
}

pub(super) fn grab(pointer: &str, expected: Option<&str>) -> Result<Image> {
    let target = active()?;
    if expected.is_some_and(|id| id != target) {
        return Err(failure(tr::CAPTURE_SOURCE_CHANGED));
    }
    capture(pointer, &target, None)
}

pub(super) fn picked(output: &str, id: &str) -> Result<Image> {
    capture("false", id, Some(output))
}

fn verify(output: Option<&str>, target: &str) -> Result<()> {
    let valid = match output {
        Some(name) => hits(name).is_some_and(|rows| rows.iter().any(|w| w.id == target)),
        None => active()? == target,
    };
    if !valid {
        return Err(failure(tr::CAPTURE_SOURCE_CHANGED));
    }
    Ok(())
}

fn capture(pointer: &str, target: &str, output: Option<&str>) -> Result<Image> {
    if output.is_some() {
        verify(output, target)?;
    }
    let mut conn = wayland::connect()?;
    let deadline = Instant::now() + Duration::from_secs(4);
    conn.set_write_timeout(Some(Duration::from_secs(2)))?;
    let read = |c: &mut UnixStream| {
        let remaining = deadline.saturating_duration_since(Instant::now());
        if remaining.is_zero() {
            return Err(failure(tr::CAPTURE_UMBRIEL_DENIED));
        }
        c.set_read_timeout(Some(remaining))?;
        wayland::event(c).map_err(|_| failure(tr::CAPTURE_UMBRIEL_DENIED))
    };
    conn.write_all(&packet(1, 1, &[REGISTRY], None, &[]))?;
    conn.write_all(&packet(1, 0, &[3], None, &[]))?;
    let mut globals = Vec::new();
    loop {
        let (id, op, data) = read(&mut conn)?;
        if id == 3 {
            break;
        }
        if id != REGISTRY || op != 0 {
            continue;
        }
        let name = string(
            data.get(4..)
                .ok_or_else(|| failure(tr::CAPTURE_WAYLAND_ERROR))?,
        )?;
        let object = match name {
            "ext_foreign_toplevel_list_v1" => LIST,
            "ext_foreign_toplevel_image_capture_source_manager_v1" => SOURCES,
            "ext_image_copy_capture_manager_v1" => COPY,
            "wl_shm" => SHM,
            _ => continue,
        };
        globals.push((object, word(&data)?, name.to_owned()));
    }
    globals.sort();
    if !globals.iter().map(|g| g.0).eq(LIST..=SHM) {
        return Err(super::window_error());
    }
    for (object, global, name) in globals {
        conn.write_all(&packet(REGISTRY, 0, &[global], Some(&name), &[1, object]))?;
    }
    conn.write_all(&packet(1, 0, &[8], None, &[]))?;
    let mut handle = None;
    loop {
        let (id, op, data) = read(&mut conn)?;
        if id == 8 {
            break;
        }
        if id >= 0xff000000 && op == 4 && string(&data)? == target {
            handle = Some(id);
        }
        if handle == Some(id) && op == 0 {
            return Err(failure(tr::CAPTURE_SOURCE_CHANGED));
        }
    }
    let handle = handle.ok_or_else(|| failure(tr::CAPTURE_SOURCE_CHANGED))?;
    conn.write_all(&packet(SOURCES, 0, &[SOURCE, handle], None, &[]))?;
    conn.write_all(&packet(
        COPY,
        0,
        &[SESSION, SOURCE, u32::from(pointer == "true")],
        None,
        &[],
    ))?;
    let next = |conn: &mut UnixStream| {
        let (id, op, data) = read(conn)?;
        if (id == handle && op == 0) || (id == SESSION && op == 5) {
            return Err(failure(tr::CAPTURE_WINDOW_DENIED));
        }
        Ok((id, op, data))
    };
    let mut size = None;
    let mut fmt = None;
    loop {
        let (id, op, data) = next(&mut conn)?;
        if id != SESSION {
            continue;
        }
        match op {
            0 if data.len() == 8 => size = Some((word(&data)?, word(&data[4..])?)),
            1 => {
                let f = word(&data)?;
                if matches!(f, 0 | 1 | 0x34324241 | 0x34324258) {
                    fmt = Some(f);
                }
            }
            4 => break,
            _ => (),
        }
    }
    let (width, height) = size.ok_or_else(|| failure(tr::CAPTURE_WINDOW_DENIED))?;
    let format = fmt.ok_or_else(|| failure(tr::CAPTURE_WINDOW_DENIED))?;
    let bytes = width
        .checked_mul(height)
        .and_then(|v| v.checked_mul(4))
        .filter(|v| *v > 0 && *v <= 256 * 1024 * 1024)
        .ok_or_else(|| failure(tr::CAPTURE_FRAME_TOO_LARGE))?;
    let file = wayland::memory_file(c"hoshira-window")?;
    file.set_len(u64::from(bytes))?;
    wayland::send(
        &mut conn,
        &packet(SHM, 0, &[POOL, bytes], None, &[]),
        file.as_raw_fd(),
    )?;
    conn.write_all(&packet(
        POOL,
        0,
        &[BUFFER, 0, width, height, width * 4, format],
        None,
        &[],
    ))?;
    conn.write_all(&packet(SESSION, 0, &[FRAME], None, &[]))?;
    conn.write_all(&packet(FRAME, 1, &[BUFFER], None, &[]))?;
    conn.write_all(&packet(FRAME, 2, &[0, 0, width, height], None, &[]))?;
    conn.write_all(&packet(FRAME, 3, &[], None, &[]))?;
    loop {
        let (id, op, data) = next(&mut conn)?;
        match (id, op) {
            (FRAME, 3) => break,
            (FRAME, 0) if word(&data)? == 0 => (),
            (FRAME, 0 | 4) => return Err(failure(tr::CAPTURE_WINDOW_DENIED)),
            (SESSION, 0) | (SESSION, 4) => return Err(failure(tr::CAPTURE_SOURCE_CHANGED)),
            _ => (),
        }
    }
    verify(output, target)?;
    let mut pixels = vec![0; bytes as usize];
    file.read_exact_at(&mut pixels, 0)?;
    Ok(Image {
        width,
        height,
        format,
        pixels,
    })
}
