//! Local, opt-in export of a finished recording. Never give ffmpeg the output path.
use super::video::{probe, tool_error};
use crate::config::{Error, Result};
use crate::preferences::RecordingFormat;
use serde_json::{Value, json};
use std::{
    fs::{self, File, OpenOptions},
    io::ErrorKind,
    os::unix::fs::OpenOptionsExt,
    path::{Path, PathBuf},
    process::{Command, Stdio},
    time::{SystemTime, UNIX_EPOCH},
};

// One exclusive temporary file in the source directory. Hard-link only after verification.
struct Partial(PathBuf);
impl Drop for Partial {
    fn drop(&mut self) {
        let _ = fs::remove_file(&self.0);
    }
}

fn publish(tmp: &Path, source: &Path, mb: u64) -> Result<PathBuf> {
    let stem = source
        .file_stem()
        .and_then(|s| s.to_str())
        .unwrap_or("Hoshira");
    for n in 1..=999 {
        let suffix = if n == 1 {
            String::new()
        } else {
            format!("-{n}")
        };
        let target = source.with_file_name(format!("{stem}-{mb}MB{suffix}.mp4"));
        match fs::hard_link(tmp, &target) {
            Ok(()) => return Ok(target),
            Err(e) if e.kind() == ErrorKind::AlreadyExists => continue,
            Err(e) => return Err(e.into()),
        }
    }
    Err(Error::new("conflict", "Нет свободного имени для копии."))
}

fn encode(source: &Path, format: RecordingFormat, output: &File, rate: u64) -> Result<()> {
    let height = if rate < 500 {
        480
    } else if rate < 1500 {
        720
    } else {
        1080
    };
    let scale =
        format!("scale=w=trunc(iw*min(1\\,{height}/ih)/2)*2:h=trunc(min(ih\\,{height})/2)*2");
    let kbps = format!("{rate}k");
    let status = Command::new("ffmpeg")
        .args([
            "-nostdin",
            "-v",
            "error",
            "-protocol_whitelist",
            "file",
            "-f",
            format.demuxer(),
            "-threads",
            "2",
            "-i",
        ])
        .arg(source)
        .args([
            "-map",
            "0:v:0",
            "-map",
            "0:a:0?",
            "-map_metadata",
            "-1",
            "-map_chapters",
            "-1",
            "-filter_threads",
            "1",
            "-vf",
            &scale,
            "-c:v",
            "libx264",
            "-threads",
            "2",
            "-preset",
            "veryfast",
            "-pix_fmt",
            "yuv420p",
            "-b:v",
            &kbps,
            "-maxrate",
            &kbps,
            "-bufsize",
            &kbps,
            "-c:a",
            "aac",
            "-b:a",
            "96k",
            "-f",
            "mp4",
            "fd:",
        ])
        .stdout(Stdio::from(output.try_clone()?))
        .stderr(Stdio::null())
        .status()
        .map_err(|e| tool_error("ffmpeg", e))?;
    if !status.success() {
        return Err(Error::new(
            "encode_failed",
            "Проверьте место на диске и поддержку libx264, AAC и fd в FFmpeg.",
        ));
    }
    output.sync_all()?;
    Ok(())
}

pub(super) fn run(path: &str, limit: &str) -> Result<Value> {
    let mb = limit
        .parse::<u64>()
        .ok()
        .filter(|n| (1..=2000).contains(n))
        .ok_or_else(|| Error::new("invalid_value", "Выберите лимит от 1 до 2000 МБ."))?;
    let limit = mb * 1_000_000;
    let source = Path::new(path);
    let invalid = || {
        Error::new(
            "invalid_value",
            "Укажите полный путь к записи MKV, MP4 или WebM.",
        )
    };
    let format = match source.extension().and_then(|ext| ext.to_str()) {
        Some("mkv") => RecordingFormat::Mkv,
        Some("mp4") => RecordingFormat::Mp4,
        Some("webm") => RecordingFormat::Webm,
        _ => return Err(invalid()),
    };
    if !source.is_absolute() || !source.symlink_metadata()?.is_file() {
        return Err(invalid());
    }
    let clip = probe(source, format)?;
    let size = source.metadata()?.len();
    if size <= limit {
        return Ok(json!({"v":1,"ok":true,"event":"fits","path":path,"bytes":size}));
    }
    // Decimal MB. Reserve space for MP4 overhead, audio and bitrate fluctuations.
    let audio = if clip.has_audio() { 96 } else { 0 };
    let mut rate = ((limit as f64 * 0.92 * 8.0 / clip.duration / 1000.) as u64)
        .saturating_sub(audio)
        .min(8000);
    for _ in 0..2 {
        if rate < 120 {
            break;
        }
        let id = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_nanos();
        let temp = source.with_file_name(format!(".hoshira-{}-{id}.part", std::process::id()));
        let output = OpenOptions::new()
            .create_new(true)
            .write(true)
            .mode(0o600)
            .open(&temp)?;
        let tmp = Partial(temp);
        encode(source, format, &output, rate)?;
        let bytes = output.metadata()?.len();
        if bytes > limit {
            rate = rate * limit / bytes * 9 / 10;
            continue;
        }
        let copy = probe(&tmp.0, RecordingFormat::Mp4)?;
        if !copy.matches(RecordingFormat::Mp4, clip.has_audio())
            || (copy.duration - clip.duration).abs() > 0.5
        {
            return Err(Error::new(
                "invalid_video",
                "Копия не прошла проверку. Оригинал сохранён.",
            ));
        }
        let path = publish(&tmp.0, source, mb)?;
        return Ok(json!({"v":1,"ok":true,"event":"compressed","path":path,"bytes":bytes}));
    }
    Err(Error::new(
        "limit_too_small",
        "Увеличьте лимит вложения для этой записи.",
    ))
}
