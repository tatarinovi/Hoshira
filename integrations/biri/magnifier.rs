//! Short-lived handler for Biri's Alt, Escape and wheel bindings.
#[path = "../../src/compositor/environment.rs"]
mod environment;
#[path = "../../src/magnifier_options.rs"]
mod magnifier_options;
use magnifier_options::{MagnifierOptions, Shape, ZOOMS};
use serde::{Deserialize, Serialize};
use std::env;
use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Seek, Write};
use std::os::unix::fs::{FileExt, OpenOptionsExt};
use std::path::{Path, PathBuf};
use std::time::{Duration, UNIX_EPOCH};

const ACTIVE: &str = include_str!("magnifier.kdl");
const INACTIVE: &str = "// Hoshira magnifier off\n";
const DOUBLE_TAP_MS: u64 = 350;

fn directory(name: &str) -> io::Result<PathBuf> {
    env::var_os(name)
        .map(PathBuf::from)
        .filter(|path| path.is_absolute())
        .ok_or_else(|| io::Error::other(format!("Нет абсолютного пути {name}")))
}

fn config_home() -> io::Result<PathBuf> {
    directory("XDG_CONFIG_HOME").or_else(|_| directory("HOME").map(|p| p.join(".config")))
}

fn defaults() -> MagnifierOptions {
    // Use the last atomic save by Core, including when the shell is offline.
    config_home()
        .ok()
        .and_then(|dir| fs::read(dir.join("hoshira/config.json")).ok())
        .and_then(|bytes| serde_json::from_slice::<serde_json::Value>(&bytes).ok())
        .and_then(|doc| {
            serde_json::from_value::<MagnifierOptions>(doc["preferences"]["magnifier"].clone()).ok()
        })
        .filter(MagnifierOptions::valid)
        .unwrap_or_default()
}

#[derive(Clone, Copy, PartialEq)]
enum Phase {
    In,
    Active,
    Out,
}

fn render(opts: MagnifierOptions, phase: Phase) -> String {
    let clock = match phase {
        Phase::In => "clamp(niri_time / 0.160, 0.0, 1.0)",
        Phase::Active => "1.0",
        Phase::Out => "1.0 - clamp(niri_time / 0.130, 0.0, 1.0)",
    };
    let half = opts.size / 2;
    let shader = include_str!("magnifier.frag")
        .replace("@SQUARE@", &(opts.shape == Shape::Square).to_string())
        .replace("@CRISP@", &opts.crisp.to_string())
        .replace("@HALF@", &half.to_string())
        .replace("@ZOOM@", &format!("{:.2}", f32::from(opts.zoom) / 100.0))
        .replace("@TIME@", clock);
    ACTIVE
        .replace("@OPTIONS@", &serde_json::to_string(&opts).unwrap())
        .replace("@RADIUS@", &(half + 8).to_string())
        .replace(
            "@REDRAW@",
            if phase == Phase::Active {
                "on-damage"
            } else {
                "continuous"
            },
        )
        .replace("@SHADER@", &shader)
}

// Refuse to overwrite other content, even if it has a valid options header.
fn current(path: &Path) -> io::Result<Option<(MagnifierOptions, Phase)>> {
    if !path.symlink_metadata()?.is_file() {
        return Err(io::Error::other("Ожидается обычный файл лупы"));
    }
    let raw = fs::read_to_string(path)?;
    if raw == INACTIVE {
        return Ok(None);
    }
    if let Some(opts) = raw
        .lines()
        .next()
        .and_then(|line| line.strip_prefix("// Hoshira magnifier "))
        .and_then(|line| serde_json::from_str::<MagnifierOptions>(line).ok())
        .filter(MagnifierOptions::valid)
    {
        for phase in [Phase::Active, Phase::In, Phase::Out] {
            if raw == render(opts, phase) {
                return Ok(Some((opts, phase)));
            }
        }
    }
    Err(io::Error::other("Файл лупы изменён вручную"))
}

fn check_conflicts(config: &Path) -> io::Result<()> {
    let check = |path: &Path| -> io::Result<()> {
        for line in fs::read_to_string(path)?.lines() {
            let key = line
                .trim_start()
                .split([' ', '\t', '{'])
                .next()
                .unwrap_or_default();
            if matches!(
                key.trim_matches('"').to_ascii_lowercase().as_str(),
                "global-shader"
                    | "escape"
                    | "wheelscrollup"
                    | "wheelscrolldown"
                    | "shift+wheelscrollup"
                    | "shift+wheelscrolldown"
            ) {
                return Err(io::Error::other(format!(
                    "Конфликт лупы Biri с правилом {key}"
                )));
            }
        }
        Ok(())
    };
    check(&config.join("config.kdl"))?;
    for entry in fs::read_dir(config.join("cfg"))? {
        let path = entry?.path();
        if path.extension().is_some_and(|ext| ext == "kdl") {
            check(&path)?;
        }
    }
    Ok(())
}

fn toggle(config: &Path, file: &Path, off: bool) -> io::Result<()> {
    let (opts, phase, ms) = match current(file)? {
        None if off => return Ok(()),
        None => {
            check_conflicts(config)?;
            (defaults(), Phase::In, 160)
        }
        Some((opts, Phase::Active)) => (opts, Phase::Out, 130),
        Some(_) => {
            // Recover from a previously interrupted animation.
            replace(file, INACTIVE)?;
            reload();
            return Ok(());
        }
    };
    if env::var_os("NIRI_SOCKET").is_some() {
        let animation = render(opts, phase);
        replace(file, &animation)?;
        if reload() {
            std::thread::sleep(Duration::from_millis(ms + 24));
        }
        if fs::read_to_string(file)? != animation {
            return Err(io::Error::other("Файл лупы изменён во время перехода"));
        }
    }
    if phase == Phase::In {
        replace(file, &render(opts, Phase::Active))?;
    } else {
        replace(file, INACTIVE)?;
    }
    reload();
    Ok(())
}

fn reload() -> bool {
    env::var_os("NIRI_SOCKET").is_some()
        && std::process::Command::new("niri")
            .args(["msg", "action", "load-config-file"])
            .status()
            .is_ok_and(|status| status.success())
}

fn replace(file: &Path, next: &str) -> io::Result<()> {
    // Only replace the dedicated include. Biri watches it as a fallback.
    let tmp = file.with_extension(format!("tmp-{}", std::process::id()));
    let mut staged = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(&tmp)?;
    let result = staged
        .write_all(next.as_bytes())
        .and_then(|()| fs::rename(&tmp, file));
    if result.is_err() {
        let _ = fs::remove_file(tmp);
    }
    result
}

#[derive(Default, Serialize, Deserialize)]
struct Runtime {
    tap: u64,
    // First wheel process waits briefly and applies all ticks in one reload.
    pending: Option<(u64, MagnifierOptions)>,
}

impl Runtime {
    fn read(file: &mut File) -> io::Result<Self> {
        file.rewind()?;
        let mut bytes = Vec::new();
        file.read_to_end(&mut bytes)?;
        Ok(serde_json::from_slice(&bytes).unwrap_or_default())
    }

    fn save(&self, file: &File) -> io::Result<()> {
        file.set_len(0)?;
        file.write_all_at(&serde_json::to_vec(self)?, 0)
    }
}

fn adjust(mut opts: MagnifierOptions, action: &str) -> MagnifierOptions {
    match action {
        "grow" => opts.size = (opts.size + 20).min(900),
        "shrink" => opts.size = (opts.size - 20).max(120),
        "zoom-in" => {
            opts.zoom = ZOOMS
                .into_iter()
                .find(|z| *z > opts.zoom)
                .unwrap_or(opts.zoom)
        }
        "zoom-out" => {
            opts.zoom = ZOOMS
                .into_iter()
                .rev()
                .find(|z| *z < opts.zoom)
                .unwrap_or(opts.zoom)
        }
        _ => unreachable!(),
    }
    opts
}

fn wheel(file: &Path, state: &mut File, action: &str, now: u64) -> io::Result<()> {
    let Some((start, Phase::Active)) = current(file)? else {
        return Ok(());
    };
    let mut runtime = Runtime::read(state)?;
    let batch = runtime
        .pending
        .filter(|(id, target)| now.checked_sub(*id).is_some_and(|age| age < 250) && target.valid());
    let (id, previous) = batch.unwrap_or((now, start));
    let target = adjust(previous, action);
    if previous == target {
        return Ok(());
    }
    runtime.pending = Some((id, target));
    runtime.save(state)?;
    if batch.is_some() {
        return Ok(());
    }

    state.unlock()?;
    std::thread::sleep(Duration::from_millis(40));
    state.lock()?;
    let mut runtime = Runtime::read(state)?;
    if let Some((owner, target)) = runtime.pending
        && owner == id
    {
        runtime.pending = None;
        runtime.save(state)?;
        if target != start && target.valid() && current(file)? == Some((start, Phase::Active)) {
            replace(file, &render(target, Phase::Active))?;
            reload();
        }
    }
    Ok(())
}

fn main() -> io::Result<()> {
    let mut args = env::args().skip(1);
    let action = args.next().unwrap_or_default();
    match action.as_str() {
        "render" => {
            let phase = match args.next().as_deref() {
                Some("active") => Phase::Active,
                Some("in") => Phase::In,
                Some("out") => Phase::Out,
                _ => return Err(io::Error::other("render active | in | out")),
            };
            print!("{}", render(defaults(), phase));
            return Ok(());
        }
        "tap" | "off" | "grow" | "shrink" | "zoom-in" | "zoom-out" => (),
        _ => {
            return Err(io::Error::other(
                "hoshira-magnifier tap | off | grow | shrink | zoom-in | zoom-out",
            ));
        }
    }
    if environment::umbriel() {
        return Err(io::Error::other("Лупа Biri недоступна в Umbriel"));
    }
    let root = match directory("NIRI_CONFIG") {
        Ok(config) if config.ends_with("config.kdl") => config.parent().unwrap().to_owned(),
        Ok(_) => return Err(io::Error::other("Проверьте путь NIRI_CONFIG")),
        Err(_) => config_home()?.join("niri"),
    };
    let file = root.join("cfg/hoshira-magnifier.kdl");
    let mut state = OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .mode(0o600)
        .open(directory("XDG_RUNTIME_DIR")?.join("hoshira-magnifier-state"))?;
    let now = UNIX_EPOCH.elapsed().map_err(io::Error::other)?.as_millis() as u64;
    state.lock()?;
    match action.as_str() {
        "tap" => {
            let mut runtime = Runtime::read(&mut state)?;
            if !now
                .checked_sub(runtime.tap)
                .is_some_and(|ms| ms <= DOUBLE_TAP_MS)
            {
                runtime.tap = now;
                return runtime.save(&state);
            }
        }
        "off" => (),
        _ => return wheel(&file, &mut state, &action, now),
    }
    state.set_len(0)?;
    toggle(&root, &file, action == "off")
}
