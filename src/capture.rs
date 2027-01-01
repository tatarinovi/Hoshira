//! One-shot screenshot and screencast commands. No long-lived state in the core.
mod audio;
mod canvas;
mod compress;
mod freeze;
mod region;
mod umbriel;
mod video;
mod window;
use crate::config::{Error, Result, absolute};
use crate::i18n as tr;
use crate::preferences::RecordingOptions;
use audio::Audio;
use region::Region;
use serde_json::{Value, json};
use std::{
    fs::{File, OpenOptions},
    io::{BufRead, Write},
    os::unix::fs::OpenOptionsExt,
    path::{Path, PathBuf},
    process::{Command, Stdio},
    sync::mpsc,
    thread,
    time::{Duration, Instant, SystemTime, UNIX_EPOCH},
};

fn screenshot(target: &str, pointer: &str) -> Result<Value> {
    if crate::compositor::umbriel() {
        match target {
            "area" => {
                return crate::session::open_ui("desktop", "screenshot").map(|mut r| {
                    r["event"] = json!("requested");
                    r
                });
            }
            "screen" => {
                let outputs = crate::umbriel::query("outputs")?;
                let name = outputs
                    .as_array()
                    .and_then(|rows| rows.iter().find(|o| o["focused"] == true))
                    .and_then(|o| o["name"].as_str())
                    .ok_or_else(|| failure(tr::CAPTURE_NO_ACTIVE_OUTPUT))?;
                return capture(name, pointer, None, true, Audio::default());
            }
            "window" => return window_shot(pointer, None),
            _ => return Err(Error::new("invalid_value", tr::CAPTURE_UNKNOWN_MODE)),
        }
    }
    let action = match target {
        "screen" => "screenshot-screen",
        "window" => "screenshot-window",
        "area" => "screenshot",
        _ => return Err(Error::new("invalid_value", tr::CAPTURE_UNKNOWN_MODE)),
    };
    let socket = absolute("NIRI_SOCKET")
        .ok_or_else(|| Error::new("unavailable", tr::CAPTURE_NIRI_DISCONNECTED))?;
    if !socket.exists() {
        return Err(Error::new("unavailable", tr::CAPTURE_NIRI_DISCONNECTED));
    }
    let out = Command::new("niri")
        .args(["msg", "action", action, "--show-pointer", pointer])
        .output()?;
    if !out.status.success() {
        return Err(Error::new(
            "capture_failed",
            String::from_utf8_lossy(&out.stderr).trim(),
        ));
    }
    Ok(json!({"ok":true,"v":1,"event":"requested","target":target}))
}

const CAST: &str = "org.gnome.Mutter.ScreenCast";
const SESSION: &str = "org.gnome.Mutter.ScreenCast.Session";
const ROOT: &str = "/org/gnome/Mutter/ScreenCast";

fn failure(reason: impl ToString) -> Error {
    Error::new("capture_failed", reason)
}

fn bus(args: &[&str]) -> Result<Value> {
    let output = Command::new("busctl")
        .args(["--user", "--timeout=4s", "--json=short", "call"])
        .args(args)
        .output()?;
    if !output.status.success() {
        return Err(failure(String::from_utf8_lossy(&output.stderr).trim()));
    }
    if output.stdout.is_empty() {
        return Ok(Value::Null);
    }
    let reply: Value = serde_json::from_slice(&output.stdout).map_err(failure)?;
    Ok(reply["data"][0].clone())
}

fn object(reply: Value, kind: &str) -> Result<(String, u64)> {
    let path = reply.as_str().unwrap_or_default();
    let number = path
        .strip_prefix(&format!("{ROOT}/{kind}/u"))
        .and_then(|id| id.parse().ok())
        .ok_or_else(|| failure(tr::CAPTURE_SCREENCAST_INVALID_RESPONSE))?;
    Ok((path.to_owned(), number))
}

struct StillFrame {
    path: PathBuf,
    _lock: File,
}

impl Drop for StillFrame {
    fn drop(&mut self) {
        let _ = std::fs::remove_file(&self.path);
    }
}

fn marker(socket: &Path, session: u64, stream: u64) -> PathBuf {
    socket.with_extension(format!("hoshira-shot-{session}-{stream}"))
}

// The lock also expires on SIGKILL. Missing or unreadable markers never hide a cast.
pub(crate) fn is_still_frame(socket: &Path, session: u64, stream: u64) -> bool {
    File::open(marker(socket, session, stream)).is_ok_and(|file| {
        matches!(
            file.try_lock_shared(),
            Err(std::fs::TryLockError::WouldBlock)
        )
    })
}

// ScreenCast belongs to the compositor itself. Never connect to a different
// session (for example the host's D-Bus when running inside a nested Niri).
struct Cast {
    still: Option<StillFrame>,
    owner: String,
    path: String,
    id: u64,
}

impl Drop for Cast {
    fn drop(&mut self) {
        let _ = bus(&[&self.owner, &self.path, SESSION, "Stop"]);
    }
}

impl Cast {
    fn create(socket: &Path) -> Result<Self> {
        let dbus = |method: &str, name: &str| {
            bus(&[
                "org.freedesktop.DBus",
                "/org/freedesktop/DBus",
                "org.freedesktop.DBus",
                method,
                "s",
                name,
            ])
        };
        let name =
            dbus("GetNameOwner", CAST).map_err(|_| failure(tr::CAPTURE_SCREENCAST_UNAVAILABLE))?;
        let owner = name
            .as_str()
            .ok_or_else(|| failure(tr::CAPTURE_SCREENCAST_NO_OWNER))?;
        let pid = dbus("GetConnectionUnixProcessID", owner)?;
        let pid = pid
            .as_u64()
            .ok_or_else(|| failure(tr::CAPTURE_SCREENCAST_NO_PROCESS))?;
        if !socket.to_string_lossy().ends_with(&format!(".{pid}.sock")) {
            return Err(failure(tr::CAPTURE_SCREENCAST_SESSION_MISMATCH));
        }
        let (path, id) = object(
            bus(&[owner, ROOT, CAST, "CreateSession", "a{sv}", "0"])?,
            "Session",
        )?;
        Ok(Self {
            still: None,
            owner: owner.into(),
            path,
            id,
        })
    }

    fn start(&mut self, target: &str, pointer: &str, still: Option<&Path>) -> Result<u64> {
        let cursor = if pointer == "true" { "1" } else { "0" };
        let mut args = vec![&*self.owner, &*self.path, SESSION];
        let id;
        if target == "@window" {
            let focus = Command::new("niri")
                .args(["msg", "--json", "focused-window"])
                .output()?;
            let window: Value = serde_json::from_slice(&focus.stdout).map_err(failure)?;
            id = window["id"]
                .as_u64()
                .ok_or_else(|| failure(tr::CAPTURE_SELECT_WINDOW))?
                .to_string();
            args.extend(["RecordWindow", "a{sv}", "3", "window-id", "t", &id]);
        } else {
            args.extend(["RecordMonitor", "sa{sv}", target, "2"]);
        }
        args.extend(["cursor-mode", "u", cursor, "is-recording", "b", "true"]);
        let (_, stream) = object(bus(&args)?, "Stream")?;
        // Register before Start so even the first active event has an exact match.
        if let Some(socket) = still {
            let path = marker(socket, self.id, stream);
            if let Ok(file) = OpenOptions::new()
                .create_new(true)
                .write(true)
                .mode(0o600)
                .open(&path)
                && file.try_lock().is_ok()
            {
                self.still = Some(StillFrame { path, _lock: file });
            }
        }
        bus(&[&self.owner, &self.path, SESSION, "Start"])?;
        Ok(stream)
    }
}

fn node_from_event(event: &Value, session: u64, stream: u64) -> Option<u32> {
    let added = event.pointer("/CastStartedOrChanged/cast");
    let existing = event
        .pointer("/CastsChanged/casts")
        .and_then(Value::as_array);
    added
        .into_iter()
        .chain(existing.into_iter().flatten())
        .find(|cast| {
            cast["session_id"] == session
                && cast["stream_id"] == stream
                && cast["kind"] == "PipeWire"
        })
        .and_then(|cast| cast["pw_node_id"].as_u64()?.try_into().ok())
}

fn node(socket: &Path, session: u64, stream: u64) -> Result<u32> {
    let mut events = crate::niri::request(socket, json!("EventStream"))?;
    let limit = Instant::now() + Duration::from_secs(6);
    let mut line = String::new();
    while Instant::now() < limit {
        events.get_ref().set_read_timeout(Some(
            limit
                .saturating_duration_since(Instant::now())
                .max(Duration::from_millis(1)),
        ))?;
        line.clear();
        if !matches!(events.read_line(&mut line), Ok(1..)) {
            break;
        }
        if let Ok(event) = serde_json::from_str(&line)
            && let Some(id) = node_from_event(&event, session, stream)
        {
            return Ok(id);
        }
    }
    Err(failure(tr::CAPTURE_MISSING_STREAM))
}

fn destination(encoding: &Encoding) -> Result<PathBuf> {
    let (kind, fallback, folder, extension) = match encoding {
        Encoding::Video(options, _) => ("VIDEOS", "Videos", "Hoshira", options.format.extension()),
        Encoding::Png | Encoding::EditorFrame => ("PICTURES", "Pictures", "Screenshots", "png"),
    };
    let dir = Command::new("xdg-user-dir")
        .arg(kind)
        .output()
        .ok()
        .filter(|o| o.status.success())
        .and_then(|o| String::from_utf8(o.stdout).ok())
        .map(|s| PathBuf::from(s.trim_end_matches('\n')))
        .filter(|p| {
            p.is_absolute()
                && (matches!(encoding, Encoding::Video(..)) || absolute("HOME").as_ref() != Some(p))
        })
        .or_else(|| absolute("HOME").map(|p| p.join(fallback)))
        .ok_or_else(|| failure(tr::CAPTURE_FOLDER_MISSING))?
        .join(folder);
    std::fs::create_dir_all(&dir)?;
    let timestamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(failure)?
        .as_millis();
    Ok(dir.join(format!("Hoshira-{timestamp}.{extension}")))
}

enum Encoding {
    EditorFrame,
    Png,
    Video(RecordingOptions, Audio),
}

fn window_error() -> Error {
    Error::new("unsupported", tr::CAPTURE_UMBRIEL_SELECT_OUTPUT)
}

enum Source {
    PipeWire(String, Cast),
    Wayland(umbriel::Stream),
    Window(window::Image),
}
fn source(target: &str, pointer: &str, crop: Option<&Region>, picture: bool) -> Result<Source> {
    if crate::compositor::umbriel() {
        return Ok(Source::Wayland(umbriel::Stream::open(
            target,
            pointer,
            crop.ok_or_else(|| failure(tr::CAPTURE_OUTPUT_SIZE_MISSING))?,
        )?));
    }
    let socket = absolute("NIRI_SOCKET").ok_or_else(|| failure(tr::CAPTURE_NIRI_DISCONNECTED))?;
    let mut cast = Cast::create(&socket)?;
    let stream = cast.start(target, pointer, picture.then_some(&socket))?;
    let node = node(&socket, cast.id, stream)?;
    let source = if let Some(region) = crop {
        format!(
            "target-object={}",
            region.serial(target, cast.id, stream, node)?
        )
    } else {
        format!("path={node}")
    };
    Ok(Source::PipeWire(source, cast))
}

// Pass the file directly as stdout so that no user-controlled path can become
// GStreamer pipeline syntax. The parent requests EOS with a line or an EOF.
fn encode(
    source: Source,
    file: File,
    path: &Path,
    crop: Option<&Region>,
    encoding: Encoding,
) -> Result<()> {
    let picture = !matches!(encoding, Encoding::Video(..));
    let mut command = Command::new("setpriv");
    command.arg("--pdeathsig=INT");
    if picture {
        command.args(["timeout", "-k", "2", "10"]);
    }
    command.args(["gst-launch-1.0", "-q", "-e"]);
    let mut window_pixels = None;
    let (_cast, stream) = match source {
        Source::Window(image) => {
            umbriel::configure(&mut command, image.width, image.height, Some(image.format));
            command.stdin(Stdio::piped());
            command.args(["!", "videoconvert"]);
            window_pixels = Some(image.pixels);
            (None, None)
        }
        Source::PipeWire(source, cast) => {
            command.args([
                "pipewiresrc",
                &source,
                "do-timestamp=true",
                if picture {
                    "num-buffers=1"
                } else {
                    "keepalive-time=100"
                },
            ]);
            command.stdin(Stdio::null());
            (Some(cast), None)
        }
        Source::Wayland(stream) => {
            stream.configure(&mut command);
            command.stdin(Stdio::piped());
            (None, Some(stream))
        }
    };
    if let Some(region) = crop {
        region.apply(&mut command);
    }
    let Encoding::Video(options, audio) = encoding else {
        command.args(["!", "pngenc", "snapshot=true"]);
        // The private editor frame lives in XDG_RUNTIME_DIR. Save CPU here,
        // keep normal compression for exported PNGs.
        if matches!(encoding, Encoding::EditorFrame) {
            command.arg("compression-level=0");
        }
        let mut child = command
            .args(["!", "fdsink", "fd=1", "sync=false"])
            .stdout(file)
            .spawn()?;
        let sent = if let Some(pixels) = window_pixels {
            child
                .stdin
                .take()
                .unwrap()
                .write_all(&pixels)
                .map_err(failure)
        } else if let Some(s) = stream {
            s.feed(child.stdin.take().unwrap(), None)
        } else {
            Ok(())
        };
        let status = child.wait()?;
        sent?;
        if !status.success() || !path.metadata().is_ok_and(|f| f.len() > 32) {
            return Err(failure(tr::CAPTURE_PNG_FAILED));
        }
        return Ok(());
    };
    video::pipeline(&mut command, options, &audio);
    let mut child = command
        .stdout(file)
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|_| failure(tr::CAPTURE_GSTREAMER_FAILED))?;
    let (tx, rx) = mpsc::channel();
    let finish = tx.clone();

    if let Some(stream) = stream {
        let input = child.stdin.take().unwrap();
        let stop = tx.clone();
        thread::spawn(move || {
            if let Err(e) = stream.feed(input, Some(options.fps)) {
                let _ = stop.send(Err(e));
            }
        });
    }
    let mut errors = child.stderr.take().unwrap();
    thread::spawn(move || {
        let _ = std::io::copy(&mut errors, &mut std::io::stderr());
        let _ = finish.send(Ok(false));
    });
    thread::spawn(move || {
        let _ = std::io::stdin().read_line(&mut String::new());
        let _ = tx.send(Ok(true));
    });
    let _ = writeln!(
        std::io::stdout(),
        "{}",
        json!({"v":1,"ok":true,"event":"recording","path":path})
    );
    let result = rx.recv().unwrap_or(Ok(false));
    if !matches!(result, Ok(false)) && child.try_wait()?.is_none() {
        let signaled = Command::new("kill")
            .args(["-INT", &child.id().to_string()])
            .status()
            .is_ok_and(|s| s.success());
        let deadline = Instant::now() + Duration::from_secs(8);
        while signaled && child.try_wait()?.is_none() && Instant::now() < deadline {
            thread::sleep(Duration::from_millis(20));
        }
        if child.try_wait()?.is_none() {
            let _ = child.kill();
        }
    }
    if !child.wait()?.success() {
        return Err(options.format.recording_error(&audio));
    }
    result?;
    let clip = video::probe(path, options.format).map_err(|e| failure(e.message))?;
    if !clip.matches(options.format, audio.enabled()) {
        return Err(failure(tr::CAPTURE_INVALID_TRACKS));
    }
    Ok(())
}

fn capture(
    target: &str,
    pointer: &str,
    crop: Option<Region>,
    picture: bool,
    audio: Audio,
) -> Result<Value> {
    let encoding = if picture {
        Encoding::Png
    } else {
        Encoding::Video(video::options()?, audio)
    };
    let path = destination(&encoding)?;
    let crop = if crate::compositor::umbriel() && crop.is_none() {
        if target == "@window" {
            return Err(window_error());
        }
        Some(Region::screen(target)?)
    } else {
        crop
    };
    let source = source(target, pointer, crop.as_ref(), picture)?;
    save(source, path, crop, encoding)
}

fn window_shot(pointer: &str, expected: Option<&str>) -> Result<Value> {
    let frame = window::grab(pointer, expected)?;
    save(
        Source::Window(frame),
        destination(&Encoding::Png)?,
        None,
        Encoding::Png,
    )
}

fn save(source: Source, path: PathBuf, crop: Option<Region>, encoding: Encoding) -> Result<Value> {
    let picture = !matches!(encoding, Encoding::Video(..));
    let file = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(&path)?;
    let result = encode(source, file, &path, crop.as_ref(), encoding);

    if let Err(mut err) = result {
        if picture || path.metadata().is_ok_and(|meta| meta.len() < 1024) {
            let _ = std::fs::remove_file(&path);
        } else {
            err.message.push_str(&format!(
                tr::template!(capture_recovery_path),
                path.display()
            ));
        }
        return Err(err);
    }
    Ok(json!({"ok":true,"v":1,"event":"saved","path":path}))
}

pub fn run(args: &[&str]) -> Result<Value> {
    match args {
        ["compress", path, limit] => compress::run(path, limit),
        ["freeze", target, pointer @ ("true" | "false")] => freeze::run(target, pointer, false),
        ["freeze", target, pointer @ ("true" | "false"), "desktop"] => {
            freeze::run(target, pointer, true)
        }
        ["record", target, pointer @ ("true" | "false"), opts @ ..] => {
            capture(target, pointer, None, false, Audio::parse(opts)?)
        }
        [
            operation @ ("shot-region" | "record-region"),
            target,
            pointer @ ("true" | "false"),
            coordinates @ ..,
        ] => {
            let picture = *operation == "shot-region";
            let (bounds, audio) = if !picture && coordinates.len() == 7 {
                (&coordinates[..6], Audio::parse(&coordinates[6..])?)
            } else {
                (coordinates, Audio::default())
            };
            let area = Region::resolve(target, bounds, !picture)?;
            capture(target, pointer, Some(area), picture, audio)
        }
        ["shot", "window", pointer @ ("true" | "false"), id] if crate::compositor::umbriel() => {
            window_shot(pointer, Some(id))
        }
        ["shot", target, pointer @ ("true" | "false")] => screenshot(target, pointer),
        _ => Err(Error::new(
            "usage",
            "hoshira capture compress PATH LIMIT_MB | hoshira capture shot screen|window|area true|false | hoshira capture record OUTPUT|@window true|false [silent|mic|system|both] | hoshira capture shot-region|record-region OUTPUT true|false X Y WIDTH HEIGHT CANVAS_WIDTH CANVAS_HEIGHT [silent|mic|system|both]",
        )),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn only_our_stream_is_recorded() {
        let own = json!({"session_id":4,"stream_id":5,"kind":"PipeWire","pw_node_id":7});
        let other = json!({"session_id":3,"stream_id":5,"kind":"PipeWire","pw_node_id":8});
        let snapshot = json!({"CastsChanged":{"casts":[other,own]}});
        assert_eq!(node_from_event(&snapshot, 4, 5), Some(7));
        assert_eq!(node_from_event(&snapshot, 4, 6), None);
        let change = json!({"CastStartedOrChanged":{"cast":own}});
        assert_eq!(node_from_event(&change, 4, 5), Some(7));
        assert_eq!(node_from_event(&change, 3, 5), None);
    }
    #[test]
    fn reject_invalid_targets_and_objects() {
        assert!(run(&["shot", "invalid", "false"]).is_err());
        assert!(run(&["record", "@window", "maybe"]).is_err());
        assert!(object(json!("/org/gnome/Mutter/ScreenCast/Session/u2"), "Stream").is_err());
    }
}
