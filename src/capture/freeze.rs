//! The editor owns a private frame until save, cancel or IPC disconnect.
use super::{Encoding, Result, absolute, canvas, destination, failure};
use crate::i18n as tr;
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

pub(super) fn run(target: &str, pointer: &str, desktop: bool) -> Result<Value> {
    let runtime = absolute("XDG_RUNTIME_DIR").ok_or_else(|| failure(tr::MISSING_RUNTIME_DIR))?;
    let stamp = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(failure)?
        .as_nanos();
    let dir = runtime.join(format!("hoshira-shot-{}-{stamp}", std::process::id()));
    fs::DirBuilder::new().mode(0o700).create(&dir)?;
    let temp = Temporary(dir);
    let path = temp.0.join("frame.png");
    let edited = temp.0.join("result.png");
    let outputs = if desktop {
        canvas::layout(target)?
    } else {
        Vec::new()
    };
    let windows = canvas::capture(target, pointer, &outputs, &path)?;
    println!(
        "{}",
        json!({"v":1,"ok":true,"event":"frozen","frame":path,"result":edited,"windows":windows,"window_editor":true,"outputs":outputs})
    );
    std::io::stdout().flush()?;
    // Keep the original desktop available for Backspace. An editable window
    // is already a saved PNG, independent of any subsequent annotation export.
    loop {
        let mut line = String::new();
        std::io::stdin().read_line(&mut line)?;
        let command = line.trim();
        if command == "save" {
            break;
        }
        let Some((action @ ("window" | "edit-window"), index)) = command.split_once(' ') else {
            return Ok(json!({"v":1,"ok":true,"event":"cancelled"}));
        };
        let index = index
            .parse::<usize>()
            .map_err(|_| failure(tr::CAPTURE_SOURCE_UNVERIFIED))?;
        let hit = windows
            .get(index)
            .ok_or_else(|| failure(tr::CAPTURE_SOURCE_UNVERIFIED))?;
        let frame = super::window::picked(&hit.output, &hit.id)?;
        let mut saved = super::save(
            super::Source::Window(frame),
            destination(&Encoding::Png)?,
            None,
            Encoding::Png,
        )?;
        if action == "window" {
            return Ok(saved);
        }
        saved["event"] = json!("window-saved");
        saved["index"] = json!(index);
        println!("{saved}");
        std::io::stdout().flush()?;
    }
    let mut source = fs::File::open(edited)?;
    let mut signature = [0; 8];
    source.read_exact(&mut signature)?;
    if &signature != b"\x89PNG\r\n\x1a\n" {
        return Err(failure(tr::CAPTURE_PNG_MISSING));
    }
    let path = destination(&Encoding::Png)?;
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
