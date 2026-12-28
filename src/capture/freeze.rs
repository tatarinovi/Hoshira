//! The editor owns a private frame until save, cancel or IPC disconnect.
use super::{Audio, Cast, Region, Result, absolute, destination, encode, failure, node};
use serde_json::{Value, json};
use std::{
    fs::{self, OpenOptions},
    io::{Read, Write},
    os::unix::fs::{DirBuilderExt, OpenOptionsExt},
    path::PathBuf,
    time::{SystemTime, UNIX_EPOCH},
};

struct Temporary(PathBuf);
impl Drop for Temporary {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

pub(super) fn run(target: &str, pointer: &str) -> Result<Value> {
    let socket = absolute("NIRI_SOCKET").ok_or_else(|| failure("Нет подключения к Niri"))?;
    let runtime = absolute("XDG_RUNTIME_DIR").ok_or_else(|| failure("Нет XDG_RUNTIME_DIR"))?;
    let stamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(failure)?
        .as_nanos();
    let dir = runtime.join(format!("sorae-shot-{}-{stamp}", std::process::id()));
    fs::DirBuilder::new().mode(0o700).create(&dir)?;
    let temp = Temporary(dir);
    let path = temp.0.join("frame.png");
    let edited = temp.0.join("result.png");
    let frame = Region::screen(target)?;
    let mut cast = Cast::create(&socket)?;
    let stream = cast.start(target, pointer, Some(&socket))?;
    let id = node(&socket, cast.id, stream)?;
    let serial = frame.serial(target, cast.id, stream, id)?;
    let file = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(&path)?;
    encode(
        format!("target-object={serial}"),
        file,
        &path,
        Some(&frame),
        super::Encoding::EditorFrame,
        Audio::default(),
    )?;
    drop(cast);
    println!(
        "{}",
        json!({"v":1,"ok":true,"event":"frozen","frame":path,"result":edited})
    );
    std::io::stdout().flush()?;
    let mut line = String::new();
    std::io::stdin().read_line(&mut line)?;
    if line.trim() != "save" {
        return Ok(json!({"v":1,"ok":true,"event":"cancelled"}));
    }
    let mut source = fs::File::open(edited)?;
    let mut signature = [0; 8];
    source.read_exact(&mut signature)?;
    if &signature != b"\x89PNG\r\n\x1a\n" {
        return Err(failure("Редактор не создал PNG"));
    }
    let path = destination(true)?;
    let mut file = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(&path)?;
    if let Err(e) = file
        .write_all(&signature)
        .and_then(|_| std::io::copy(&mut source, &mut file))
        .and_then(|_| file.sync_all())
    {
        let _ = fs::remove_file(&path);
        return Err(e.into());
    }
    Ok(json!({"v":1,"ok":true,"event":"saved","path":path}))
}
