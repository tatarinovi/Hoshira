use crate::config::{Error, Result, absolute};
use serde_json::{Value, json};
use std::{
    collections::hash_map::DefaultHasher,
    fs::{self, File, OpenOptions},
    hash::{Hash, Hasher},
    io::Write,
    os::unix::fs::{DirBuilderExt, MetadataExt, OpenOptionsExt},
    path::{Path, PathBuf},
    process::{Command, Stdio},
};

const LIMIT: usize = 256;

pub fn batch(paths: &[&str]) -> Result<Value> {
    if !(1..=8).contains(&paths.len()) || paths.iter().any(|p| !Path::new(p).is_absolute()) {
        return Err(Error::new("usage", "Expected 1..8 absolute paths"));
    }
    let dir = absolute("XDG_CACHE_HOME")
        .or_else(|| absolute("HOME").map(|p| p.join(".cache")))
        .map(|p| p.join("hoshira/thumbs-v1"));
    let mut created = false;
    let mut revisions = vec![None; paths.len()];
    let files: Vec<_> = paths
        .iter()
        .zip(&mut revisions)
        .map(|(p, revision)| preview(dir.as_ref()?, Path::new(p), &mut created, revision))
        .collect();
    if created && let Some(dir) = dir {
        prune(&dir);
    }
    Ok(json!({"v":1,"ok":true,"files":files,"revisions":revisions}))
}

fn preview(
    dir: &Path,
    path: &Path,
    created: &mut bool,
    revision: &mut Option<String>,
) -> Option<PathBuf> {
    let codec = match path.extension()?.to_str()?.to_ascii_lowercase().as_str() {
        "jpg" | "jpeg" => "mjpeg",
        "png" => "png",
        "webp" => "webp",
        _ => return None,
    };
    let meta = path.metadata().ok()?;
    if !meta.is_file() {
        return None;
    }
    let mut hash = DefaultHasher::new();
    (
        path,
        meta.dev(),
        meta.ino(),
        meta.len(),
        meta.modified().ok()?,
        meta.ctime(),
        meta.ctime_nsec(),
    )
        .hash(&mut hash);
    let key = format!("{:016x}", hash.finish());
    if meta.len() < 128 * 1024 {
        // Small on disk can still mean millions of pixels. Let Qt reuse its
        // exact scaled image without persisting another lossy thumbnail.
        *revision = Some(key);
        return None;
    }
    let target = dir.join(format!("{key}.jpg"));
    if target.is_file() {
        return Some(target);
    }
    fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(dir)
        .ok()?;
    // Only feed a local still image to its decoder. No URL or playlist probing.
    let output = Command::new("timeout")
        .args([
            "4",
            "ffmpeg",
            "-nostdin",
            "-v",
            "error",
            "-threads",
            "1",
            "-filter_threads",
            "1",
            "-protocol_whitelist",
            "pipe",
            "-f",
            "image2pipe",
            "-c:v",
            codec,
            "-i",
            "pipe:0",
            "-frames:v",
            "1",
            "-vf",
            "crop='min(iw,ih*16/9)':'min(ih,iw*9/16)',scale=512:288,setsar=1",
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
        .stdin(File::open(path).ok()?)
        .stderr(Stdio::null())
        .output()
        .ok()?;
    if !output.status.success() || !output.stdout.starts_with(&[0xff, 0xd8]) {
        return None;
    }
    let temp = dir.join(format!(".{key}-{}.tmp", std::process::id()));
    let mut file = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(&temp)
        .ok()?;
    if file
        .write_all(&output.stdout)
        .and_then(|_| fs::rename(&temp, &target))
        .is_err()
    {
        let _ = fs::remove_file(temp);
        return None;
    }
    *created = true;
    Some(target)
}

fn prune(dir: &Path) {
    let Ok(entries) = dir.read_dir() else { return };
    let mut files: Vec<_> = entries
        .flatten()
        .filter_map(|entry| {
            let path = entry.path();
            let name = path.file_name()?.to_str()?.strip_suffix(".jpg")?;
            if name.len() != 16 || !name.bytes().all(|b| b.is_ascii_hexdigit()) {
                return None;
            }
            Some((entry.metadata().ok()?.modified().ok()?, path))
        })
        .collect();
    files.sort_unstable();
    let excess = files.len().saturating_sub(LIMIT);
    for (_, path) in files.into_iter().take(excess) {
        let _ = fs::remove_file(path);
    }
}
