use super::{Error, Result, Value, failure};
use std::process::Command;

#[derive(Default)]
pub(super) struct Audio(Vec<u64>);

fn pulse(args: &[&str]) -> Result<String> {
    let out = Command::new("pactl").args(args).output()?;
    if !out.status.success() {
        return Err(failure("Нет подключения к PulseAudio или PipeWire Pulse"));
    }
    Ok(String::from_utf8_lossy(&out.stdout).trim().to_owned())
}
impl Audio {
    pub(super) fn parse(options: &[&str]) -> Result<Self> {
        let (mic, system) = match options {
            [] | ["silent"] => return Ok(Self::default()),
            ["mic"] => (true, false),
            ["system"] => (false, true),
            ["both"] => (true, true),
            _ => {
                return Err(Error::new(
                    "invalid_value",
                    "Аудиорежим должен быть silent, mic, system или both",
                ));
            }
        };
        let list: Vec<Value> = serde_json::from_str(&pulse(&["--format=json", "list", "sources"])?)
            .map_err(failure)?;
        let mut ids = Vec::new();
        let mut add = |name: String, monitor: bool| -> Result<()> {
            let id = list
                .iter()
                .find(|row| row["name"] == name && name.ends_with(".monitor") == monitor)
                .and_then(|row| row["index"].as_u64())
                .ok_or_else(|| {
                    failure(if monitor {
                        "Нет источника звука системы"
                    } else {
                        "Не найден микрофон по умолчанию"
                    })
                })?;
            ids.push(id);
            Ok(())
        };
        if mic {
            add(pulse(&["get-default-source"])?, false)?;
        }
        if system {
            add(format!("{}.monitor", pulse(&["get-default-sink"])?), true)?;
        }
        Ok(Self(ids))
    }
    pub(super) fn enabled(&self) -> bool {
        !self.0.is_empty()
    }

    pub(super) fn attach(&self, cmd: &mut Command, encoder: &str) {
        if !self.enabled() {
            return;
        }
        cmd.args([
            "audiomixer",
            "name=mix",
            "!",
            "audioconvert",
            "!",
            "audio/x-raw,rate=48000,channels=2",
            "!",
            encoder,
            "bitrate=128000",
            "!",
            "queue",
            "!",
            "mux.",
        ]);
        for id in &self.0 {
            cmd.args([
                "pulsesrc",
                &format!("device={id}"),
                "provide-clock=false",
                "!",
                "queue",
                "!",
                "audioconvert",
                "!",
                "audioresample",
                "!",
                "audio/x-raw,rate=48000,channels=2",
                "!",
                "mix.",
            ]);
        }
    }
}
