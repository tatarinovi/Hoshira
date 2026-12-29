//! Выбор протокола принадлежит процессу, а не файлу настроек.
//! При обрыве IPC Umbriel не переключаемся на унаследованный NIRI_SOCKET.
use crate::{
    config::{Error, Result, absolute},
    niri, umbriel,
};
use serde_json::Value;
use std::{env, path::PathBuf};

mod environment;
pub use environment::umbriel;

pub fn name() -> &'static str {
    if umbriel() {
        "umbriel"
    } else if absolute("NIRI_SOCKET").is_some() {
        "niri"
    } else {
        "none"
    }
}

pub fn umbriel_socket() -> Result<PathBuf> {
    if env::var_os("UMBRIEL_SOCKET").is_some_and(|s| !s.is_empty()) {
        return absolute("UMBRIEL_SOCKET")
            .ok_or_else(|| Error::new("umbriel", "Нужен абсолютный путь UMBRIEL_SOCKET"));
    }
    let display = env::var("WAYLAND_DISPLAY")
        .ok()
        .filter(|s| !s.is_empty() && !s.contains('/'))
        .ok_or_else(|| Error::new("umbriel", "Нет имени WAYLAND_DISPLAY"))?;
    let dir =
        absolute("XDG_RUNTIME_DIR").ok_or_else(|| Error::new("umbriel", "Нет XDG_RUNTIME_DIR"))?;
    Ok(dir.join(format!("umbriel-{display}.sock")))
}

pub fn subscribe(auto_width: bool, publish: impl FnMut(Value) + Send + 'static) -> Result<()> {
    if umbriel() {
        umbriel::subscribe(publish)
    } else {
        niri::subscribe(auto_width, publish)
    }
}

pub fn focus(kind: niri::Target, id: &str) -> Result<()> {
    if umbriel() {
        umbriel::focus(kind, id)
    } else {
        niri::focus(kind, id)
    }
}

pub fn switch_layout(index: u8) -> Result<()> {
    if umbriel() {
        umbriel::switch_layout(index)
    } else {
        niri::switch_layout(index)
    }
}

pub fn power(on: bool) -> Result<()> {
    if !umbriel() {
        return Err(Error::new("unsupported", "Для этой команды нужен Umbriel"));
    }
    umbriel::power(on)
}
