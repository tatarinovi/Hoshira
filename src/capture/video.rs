//! One confirmed recording profile per stream, shared by the encoder and file checks.
use super::{Audio, Error, Result, failure};
use crate::preferences::{RecordingFormat, RecordingOptions};
use serde_json::{Value, json};
use std::{io::ErrorKind, path::Path, process::Command};

pub(super) fn options() -> Result<RecordingOptions> {
    // Standalone CLI and cores without recording preferences retain the original MKV/30 behaviour.
    let reply = match crate::ipc::call(json!({"v":1,"op":"get"})) {
        Ok(reply) if reply["ok"] == true => reply,
        Err(e) if matches!(e.code, "unavailable" | "environment") => {
            return Ok(RecordingOptions::default());
        }
        _ => return Err(failure("Не удалось получить настройки записи у ядра")),
    };
    match reply["config"]["preferences"].get("recording") {
        Some(value) => serde_json::from_value(value.clone()).map_err(failure),
        None => Ok(RecordingOptions::default()),
    }
}

impl RecordingFormat {
    pub(super) fn extension(self) -> &'static str {
        match self {
            Self::Mkv => "mkv",
            Self::Mp4 => "mp4",
            Self::Webm => "webm",
        }
    }

    pub(super) fn demuxer(self) -> &'static str {
        match self {
            Self::Mkv | Self::Webm => "matroska",
            Self::Mp4 => "mov",
        }
    }

    fn muxer(self) -> &'static str {
        match self {
            Self::Mkv => "matroskamux",
            Self::Mp4 => "mp4mux",
            Self::Webm => "webmmux",
        }
    }

    fn audio_encoder(self) -> &'static str {
        match self {
            Self::Mkv | Self::Webm => "opusenc",
            Self::Mp4 => "avenc_aac",
        }
    }

    pub(super) fn recording_error(self, audio: &Audio) -> Error {
        let video = if self == Self::Webm {
            "vp8enc"
        } else {
            "x264enc"
        };
        let sound = if audio.enabled() {
            format!(", {}", self.audio_encoder())
        } else {
            String::new()
        };
        failure(format!(
            "Ошибка записи. Проверьте PipeWire, GStreamer (pipewiresrc, {video}, {}{sound}) и место на диске.",
            self.muxer()
        ))
    }
}

pub(super) fn pipeline(cmd: &mut Command, options: RecordingOptions, audio: &Audio) {
    let fps = options.fps;
    cmd.args([
        "!", "videoconvertscale", "!", "videorate", "!",
        &format!("video/x-raw,framerate={fps}/1,format=I420,width=(int)[2,16384,2],height=(int)[2,16384,2]"),
        "!",
    ]);
    // A keyframe at least every two seconds, independent of the chosen FPS.
    let interval = 2 * u16::from(fps);
    match options.format {
        RecordingFormat::Mkv | RecordingFormat::Mp4 => cmd.args([
            "x264enc",
            "speed-preset=ultrafast",
            "tune=zerolatency",
            "bitrate=8000",
            &format!("key-int-max={interval}"),
        ]),
        RecordingFormat::Webm => cmd.args([
            "vp8enc",
            "deadline=1",
            "cpu-used=8",
            "threads=4",
            "target-bitrate=8000000",
            &format!("keyframe-max-dist={interval}"),
        ]),
    };
    cmd.args([
        "!",
        "queue",
        "!",
        options.format.muxer(),
        "name=mux",
        "!",
        "fdsink",
        "fd=1",
    ]);
    audio.attach(cmd, options.format.audio_encoder());
}

pub(super) struct Clip {
    pub duration: f64,
    video: String,
    audio: Option<String>,
}

impl Clip {
    pub(super) fn has_audio(&self) -> bool {
        self.audio.is_some()
    }

    pub(super) fn matches(&self, format: RecordingFormat, with_audio: bool) -> bool {
        let (video, audio) = match format {
            RecordingFormat::Mkv => ("h264", "opus"),
            RecordingFormat::Mp4 => ("h264", "aac"),
            RecordingFormat::Webm => ("vp8", "opus"),
        };
        self.video == video && self.audio.as_deref() == with_audio.then_some(audio)
    }
}

pub(super) fn tool_error(name: &str, error: std::io::Error) -> Error {
    if error.kind() == ErrorKind::NotFound {
        return Error::new(
            "unavailable",
            format!("Не найден {name}. Установите FFmpeg."),
        );
    }
    error.into()
}

pub(super) fn probe(path: &Path, format: RecordingFormat) -> Result<Clip> {
    let result = Command::new("ffprobe")
        .args([
            "-v",
            "error",
            "-protocol_whitelist",
            "file",
            "-f",
            format.demuxer(),
            "-show_entries",
            "format=duration:stream=codec_type,codec_name",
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
    let codec = |kind: &str| {
        streams
            .iter()
            .find(|s| s["codec_type"] == kind)
            .map(|s| {
                s["codec_name"]
                    .as_str()
                    .map(str::to_owned)
                    .ok_or_else(invalid)
            })
            .transpose()
    };
    Ok(Clip {
        duration,
        video: codec("video")?.ok_or_else(invalid)?,
        audio: codec("audio")?,
    })
}
