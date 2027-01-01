//! A desktop snapshot is a set of short-lived, independently verified captures.
//! Keep all layout coordinates logical until the final rasterization.
use super::{Encoding, Region, Result, Value, encode, failure, source, window};
use crate::i18n as tr;
use std::{
    fs::{File, OpenOptions},
    os::unix::fs::OpenOptionsExt,
    path::Path,
    process::{Command, Stdio},
    thread,
};

#[derive(Debug, PartialEq, serde::Serialize)]
pub(super) struct Output {
    name: String,
    x: i64,
    y: i64,
    w: i64,
    h: i64,
    #[serde(skip)]
    scale: f64,
}

fn changed() -> crate::config::Error {
    failure(tr::CAPTURE_OUTPUT_CHANGED)
}

fn output(name: &str, pos: &Value, size: &Value, scale: &Value) -> Result<Output> {
    Ok(Output {
        name: name.to_owned(),
        x: pos["x"].as_i64().ok_or_else(changed)?,
        y: pos["y"].as_i64().ok_or_else(changed)?,
        w: size["width"].as_i64().ok_or_else(changed)?,
        h: size["height"].as_i64().ok_or_else(changed)?,
        scale: scale.as_f64().ok_or_else(changed)?,
    })
}

pub(super) fn layout(target: &str) -> Result<Vec<Output>> {
    let mut screens = Vec::new();
    if crate::compositor::umbriel() {
        let rows = crate::umbriel::query("outputs")?;
        for row in rows.as_array().ok_or_else(changed)? {
            if row["enabled"] == true && row["powered"] == true {
                screens.push(output(
                    row["name"].as_str().ok_or_else(changed)?,
                    &row["position"],
                    &row["logical_size"],
                    &row["scale"],
                )?);
            }
        }
    } else {
        let rows = crate::niri::query("Outputs")?;
        for (name, row) in rows.as_object().ok_or_else(changed)? {
            let logical = &row["logical"];
            if !logical.is_null() && !row["current_mode"].is_null() {
                screens.push(output(name, logical, logical, &logical["scale"])?);
            }
        }
    }
    if !screens.iter().any(|s| s.name == target) {
        return Err(changed());
    }
    normalize(&mut screens)?;
    Ok(screens)
}

fn normalize(screens: &mut [Output]) -> Result<()> {
    let left = screens.iter().map(|s| s.x).min().ok_or_else(changed)?;
    let top = screens.iter().map(|s| s.y).min().ok_or_else(changed)?;
    let mut width = 0;
    let mut height = 0;
    let mut scale = 0.0_f64;
    for s in &mut *screens {
        if s.w < 1 || s.h < 1 || !s.scale.is_finite() || s.scale <= 0. {
            return Err(changed());
        }
        s.x = s.x.checked_sub(left).ok_or_else(changed)?;
        s.y = s.y.checked_sub(top).ok_or_else(changed)?;
        width = width.max(s.x.checked_add(s.w).ok_or_else(changed)?);
        height = height.max(s.y.checked_add(s.h).ok_or_else(changed)?);
        scale = scale.max(s.scale);
    }
    let w = (width as f64 * scale).round();
    let h = (height as f64 * scale).round();
    if w > 16384. || h > 16384. || w * h > 67108864. || screens.len() > 16 {
        return Err(failure(tr::CAPTURE_FRAME_TOO_LARGE));
    }
    screens.sort_by(|a, b| (a.x, a.y, &a.name).cmp(&(b.x, b.y, &b.name)));
    Ok(())
}

fn new_file(path: &Path) -> Result<File> {
    Ok(OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(path)?)
}

fn snapshot(target: &str, pointer: &str, path: &Path) -> Result<Vec<window::Hit>> {
    let frame = Region::screen(target)?;
    let hits = window::hits(target).unwrap_or_default();
    let source = source(target, pointer, Some(&frame), true)?;
    encode(
        source,
        new_file(path)?,
        path,
        Some(&frame),
        Encoding::EditorFrame,
    )?;
    Ok(hits)
}

pub(super) fn capture(
    target: &str,
    pointer: &str,
    screens: &[Output],
    path: &Path,
) -> Result<Vec<window::Hit>> {
    if screens.len() < 2 {
        return snapshot(target, pointer, path);
    }
    let dir = path.parent().ok_or_else(changed)?;
    let hits = thread::scope(|scope| {
        let workers: Vec<_> = screens
            .iter()
            .enumerate()
            .map(|(i, s)| {
                scope.spawn(move || {
                    let mut windows = snapshot(&s.name, pointer, &dir.join(format!("{i}.png")))?;
                    for hit in &mut windows {
                        hit.x += s.x as f64;
                        hit.y += s.y as f64;
                    }
                    Ok(windows)
                })
            })
            .collect();
        let mut all = Vec::new();
        for worker in workers {
            let rows: Result<Vec<window::Hit>> = worker.join().map_err(|_| changed())?;
            all.extend(rows?);
        }
        Ok::<_, crate::config::Error>(all)
    })?;
    if layout(target)? != screens {
        return Err(changed());
    }
    compose(screens, dir, new_file(path)?)?;
    Ok(hits)
}

fn compose(screens: &[Output], dir: &Path, frame: File) -> Result<()> {
    let mut cmd = Command::new("timeout");
    cmd.current_dir(dir).args([
        "-k",
        "2",
        "10",
        "ffmpeg",
        "-nostdin",
        "-v",
        "error",
        "-filter_complex_threads",
        "2",
    ]);
    let scale = screens.iter().map(|s| s.scale).fold(0., f64::max);
    // Round absolute edges, so fractional scales leave neither cracks nor overlap.
    let px = |v: i64| (v as f64 * scale).round() as i64;
    let mut filters = String::new();
    let mut layers = String::new();
    let mut positions = Vec::new();
    for (i, s) in screens.iter().enumerate() {
        cmd.args(["-threads", "1", "-i", &format!("{i}.png")]);
        let x = px(s.x);
        let y = px(s.y);
        let w = px(s.x + s.w) - x;
        let h = px(s.y + s.h) - y;
        filters.push_str(&format!(
            "[{i}:v]scale={w}:{h}:flags=bicubic,format=rgb24[v{i}];"
        ));
        layers.push_str(&format!("[v{i}]"));
        positions.push(format!("{x}_{y}"));
    }
    let graph = format!(
        "{filters}{layers}xstack=inputs={}:layout={}:fill=black",
        screens.len(),
        positions.join("|")
    );
    let status = cmd
        .args([
            "-filter_complex",
            &graph,
            "-frames:v",
            "1",
            "-c:v",
            "png",
            "-compression_level",
            "0",
            "-threads",
            "1",
            "-f",
            "image2pipe",
            "pipe:1",
        ])
        .stdin(Stdio::null())
        .stdout(frame)
        .status()?;
    if !status.success() {
        return Err(failure(tr::CAPTURE_PNG_FAILED));
    }
    for i in 0..screens.len() {
        std::fs::remove_file(dir.join(format!("{i}.png")))?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn negative_origin_gaps_and_limits() {
        let screen = |x, y, scale| Output {
            name: "fixture".into(),
            x,
            y,
            w: 1280,
            h: 720,
            scale,
        };
        let mut group = [screen(0, -120, 1.), screen(-1280, 0, 1.5)];
        normalize(&mut group).unwrap();
        assert_eq!((group[0].x, group[0].y), (0, 120));
        assert_eq!((group[1].x, group[1].y), (1280, 0));
        assert!(normalize(&mut [screen(0, 0, 1.), screen(20000, 0, 1.)]).is_err());
        assert!(normalize(&mut [screen(i64::MIN, 0, 1.), screen(10, 0, 1.)]).is_err());
    }
}
