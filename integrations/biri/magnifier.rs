//! Short-lived handler for Biri's unmodified Alt release bind.
use std::env;
use std::fs::{self, OpenOptions};
use std::io::{self, Read, Write};
use std::os::unix::fs::{FileExt, OpenOptionsExt};
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;

const ACTIVE: &str = include_str!("magnifier.kdl");
const INACTIVE: &str = "// Sorae magnifier off\n";
const DOUBLE_TAP_MS: u64 = 350;

fn directory(name: &str) -> io::Result<PathBuf> {
    env::var_os(name)
        .map(PathBuf::from)
        .filter(|path| path.is_absolute())
        .ok_or_else(|| io::Error::other(format!("Нет абсолютного пути {name}")))
}

// Biri merges global shaders from included files. Do not supersede a filter
// the user has configured since installation.
fn check_filters(config: &Path) -> io::Result<()> {
    let check = |path: &Path| -> io::Result<()> {
        if fs::read_to_string(path)?
            .lines()
            .any(|line| line.trim_start().starts_with("global-shader"))
        {
            return Err(io::Error::other(
                "Отключите глобальный фильтр Biri перед включением лупы",
            ));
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

fn toggle(config: &Path, off: bool) -> io::Result<()> {
    let file = config.join("cfg/sorae-magnifier.kdl");
    if !file.symlink_metadata()?.is_file() {
        return Err(io::Error::other("Ожидается обычный файл лупы"));
    }
    let next = match fs::read_to_string(&file)?.as_str() {
        ACTIVE => INACTIVE,
        INACTIVE if off => return Ok(()),
        INACTIVE => {
            check_filters(config)?;
            ACTIVE
        }
        _ => return Err(io::Error::other("Файл лупы изменён вручную")),
    };
    // Only replace the dedicated include. Biri watches it as a fallback.
    let tmp = file.with_extension(format!("tmp-{}", std::process::id()));
    let mut staged = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(&tmp)?;
    let result = staged
        .write_all(next.as_bytes())
        .and_then(|()| fs::rename(&tmp, &file));
    if result.is_err() {
        let _ = fs::remove_file(tmp);
    }
    result
}

fn main() -> io::Result<()> {
    let off = match env::args().nth(1).as_deref() {
        Some("tap") => false,
        Some("off") => true,
        _ => return Err(io::Error::other("sorae-magnifier tap | off")),
    };
    let mut state = OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .mode(0o600)
        .open(directory("XDG_RUNTIME_DIR")?.join("sorae-alt-tap"))?;
    state.lock()?;
    if !off {
        let now = UNIX_EPOCH.elapsed().map_err(io::Error::other)?.as_millis() as u64;
        let mut stamp = [0; 8];
        let paired = state.read_exact(&mut stamp).is_ok()
            && now
                .checked_sub(u64::from_le_bytes(stamp))
                .is_some_and(|ms| ms <= DOUBLE_TAP_MS);
        if !paired {
            return state.write_all_at(&now.to_le_bytes(), 0);
        }
    }
    state.set_len(0)?;
    let root = match directory("NIRI_CONFIG") {
        Ok(config) if config.ends_with("config.kdl") => config.parent().unwrap().to_owned(),
        Ok(_) => return Err(io::Error::other("Проверьте путь NIRI_CONFIG")),
        Err(_) => directory("XDG_CONFIG_HOME")
            .or_else(|_| directory("HOME").map(|p| p.join(".config")))?
            .join("niri"),
    };
    toggle(&root, off)?;
    // Wake the file watcher now so Escape is bound only while the lens is up.
    if env::var_os("NIRI_SOCKET").is_some() {
        std::process::Command::new("niri")
            .args(["msg", "action", "load-config-file"])
            .status()?;
    }
    Ok(())
}
