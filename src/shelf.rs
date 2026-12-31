//! One explicitly selected local file. Never pass its name to a media demuxer.
use crate::{
    config::{Error, Result},
    encoding::base64,
};
use serde_json::{Value, json};
use std::{
    fs::File,
    io::Read,
    os::unix::fs::OpenOptionsExt,
    path::Path,
    process::{Command, Stdio},
};

const TEXT_LIMIT: u64 = 65536;

fn file_error(error: std::io::Error) -> Error {
    match error.kind() {
        std::io::ErrorKind::NotFound => Error::new(
            "invalid_file",
            "Файл не найден. Возможно, его переместили или удалили.",
        ),
        std::io::ErrorKind::PermissionDenied => {
            Error::new("io", "Нет доступа к файлу. Проверьте права на чтение.")
        }
        _ => error.into(),
    }
}

pub fn preview(path: &str) -> Result<Value> {
    let path = Path::new(path);
    if !path.is_absolute() || !path.metadata().map_err(file_error)?.is_file() {
        return Err(Error::new(
            "invalid_file",
            "Выберите обычный локальный файл",
        ));
    }
    let file = File::options()
        .read(true)
        .custom_flags(0o4000)
        .open(path)
        .map_err(file_error)?; // O_NONBLOCK for FIFOs
    let meta = file.metadata()?;
    if !meta.is_file() {
        return Err(Error::new("invalid_file", "Файл недоступен"));
    }
    let ext = path
        .extension()
        .and_then(|v| v.to_str())
        .unwrap_or("")
        .to_ascii_lowercase();
    let (format, decoder) = match ext.as_str() {
        "jpeg" | "jpg" => ("image2pipe", Some("mjpeg")),
        "png" => ("image2pipe", Some("png")),
        "webp" => ("image2pipe", Some("webp")),
        "mov" | "mp4" | "m4v" => ("mov", None),
        "mkv" | "webm" => ("matroska", None),
        _ => return text(file),
    };
    let (kind, limit) = if decoder.is_some() {
        ("image", 32)
    } else {
        ("video", 2048)
    };
    if meta.len() > limit * 1024 * 1024 {
        return Err(Error::new(
            "too_large",
            format!("Лимит предпросмотра — {limit} МиБ"),
        ));
    }
    let mut cmd = Command::new("timeout");
    cmd.args([
        "-k",
        "1",
        "4",
        "ffmpeg",
        "-nostdin",
        "-v",
        "error",
        "-threads",
        "1",
        "-filter_threads",
        "1",
        "-max_pixels",
        "40000000",
        "-protocol_whitelist",
        "fd",
        "-f",
        format,
    ]);
    if let Some(codec) = decoder {
        cmd.args(["-c:v", codec]);
    }
    let output = cmd
        .args([
            "-i",
            "fd:",
            "-map",
            "0:v:0",
            "-frames:v",
            "1",
            "-vf",
            "scale=w='min(1024,iw)':h='min(640,ih)':force_original_aspect_ratio=decrease,setsar=1",
            "-threads",
            "1",
            "-f",
            "image2pipe",
            "-c:v",
            "mjpeg",
            "-q:v",
            "4",
            "pipe:1",
        ])
        .stdin(file)
        .stderr(Stdio::null())
        .output()?;
    if !output.status.success() || !output.stdout.starts_with(&[255, 216]) {
        return Err(Error::new(
            "preview_failed",
            "Не удалось получить кадр через FFmpeg",
        ));
    }
    Ok(
        json!({"v":1,"ok":true,"kind":kind,"source":format!("data:image/jpeg;base64,{}",base64(&output.stdout))}),
    )
}

fn text(file: File) -> Result<Value> {
    let mut bytes = Vec::new();
    file.take(TEXT_LIMIT + 1).read_to_end(&mut bytes)?;
    if bytes.len() as u64 > TEXT_LIMIT {
        return Err(Error::new(
            "too_large",
            "Для текста лимит предпросмотра — 64 КиБ",
        ));
    }
    let content = std::str::from_utf8(&bytes)
        .ok()
        .filter(|s| !s.chars().any(|c| c.is_control() && !c.is_whitespace()))
        .ok_or_else(|| Error::new("unsupported", "Формат не поддерживается"))?;
    Ok(json!({"v":1,"ok":true,"kind":"text","text":content}))
}
