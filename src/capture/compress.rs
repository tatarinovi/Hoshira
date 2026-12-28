//! Local, opt-in export of a finished recording. Never give ffmpeg the output path.
use crate::config::{Error, Result};
use serde_json::{Value, json};
use std::{
    fs::{self, File, OpenOptions},
    io::ErrorKind,
    os::unix::fs::OpenOptionsExt,
    path::{Path, PathBuf},
    process::{Command, Stdio},
    time::{SystemTime, UNIX_EPOCH},
};

struct Clip {
    duration: f64,
    audio: bool,
}

fn tool_error(name: &str, error: std::io::Error) -> Error {
    if error.kind() == ErrorKind::NotFound {
        return Error::new(
            "unavailable",
            format!("Не найден {name}. Установите FFmpeg."),
        );
    }
    error.into()
}

fn probe(path: &Path, format: &str) -> Result<Clip> {
    let result = Command::new("ffprobe")
        .args([
            "-v",
            "error",
            "-protocol_whitelist",
            "file",
            "-f",
            format,
            "-show_entries",
            "format=duration:stream=codec_type",
            "-of",
            "json",
        ])
        .arg(path)
        .output()
        .map_err(|e| tool_error("ffprobe", e))?;
    let invalid = || {
        Error::new(
            "invalid_video",
            "Не удалось проверить запись и её длительность.",
        )
    };
    if !result.status.success() {
        return Err(invalid());
    }
    let info: Value = serde_json::from_slice(&result.stdout).map_err(|_| invalid())?;
    let streams = info["streams"].as_array().ok_or_else(invalid)?;
    let duration = info["format"]["duration"]
        .as_str()
        .and_then(|s| s.parse::<f64>().ok())
        .filter(|n| n.is_finite() && *n > 0.)
        .ok_or_else(invalid)?;
    if !streams.iter().any(|s| s["codec_type"] == "video") {
        return Err(invalid());
    }
    Ok(Clip {
        duration,
        audio: streams.iter().any(|s| s["codec_type"] == "audio"),
    })
}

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
        .unwrap_or("Sorae");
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

fn encode(source: &Path, output: &File, rate: u64) -> Result<()> {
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
            "matroska",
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
    if !source.is_absolute()
        || source.extension().is_none_or(|ext| ext != "mkv")
        || !source.symlink_metadata()?.is_file()
    {
        return Err(Error::new(
            "invalid_value",
            "Укажите полный путь к записи MKV.",
        ));
    }
    let clip = probe(source, "matroska")?;
    let size = source.metadata()?.len();
    if size <= limit {
        return Ok(json!({"v":1,"ok":true,"event":"fits","path":path,"bytes":size}));
    }
    // Decimal MB. Reserve space for MP4 overhead, audio and bitrate fluctuations.
    let audio = if clip.audio { 96 } else { 0 };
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
        let temp = source.with_file_name(format!(".sorae-{}-{id}.part", std::process::id()));
        let output = OpenOptions::new()
            .create_new(true)
            .write(true)
            .mode(0o600)
            .open(&temp)?;
        let tmp = Partial(temp);
        encode(source, &output, rate)?;
        let bytes = output.metadata()?.len();
        if bytes > limit {
            rate = rate * limit / bytes * 9 / 10;
            continue;
        }
        let copy = probe(&tmp.0, "mov")?;
        if copy.audio != clip.audio || (copy.duration - clip.duration).abs() > 0.5 {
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
