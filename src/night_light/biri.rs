//! В Biri аппаратный фильтр управляется командой toggle. Запоминаем, какому
//! экземпляру композитора уже отправили команду, на случай перезапуска Core.
use crate::{
    config::{Error, Result, absolute},
    niri, preset,
};
use serde_json::json;
use std::{fs, os::unix::fs::MetadataExt};

pub(super) fn set_mono(enabled: bool) -> Result<()> {
    let unsupported = || {
        Error::new(
            "unsupported",
            "Для оттенков серого нужен Umbriel или Biri с поддержкой аппаратного фильтра CTM",
        )
    };
    let marker = absolute("XDG_RUNTIME_DIR")
        .ok_or_else(unsupported)?
        .join("hoshira-night-biri");
    if !enabled && !marker.try_exists()? {
        return Ok(());
    }
    let Some(path) = absolute("NIRI_SOCKET") else {
        return if enabled { Err(unsupported()) } else { Ok(()) };
    };
    let socket = fs::metadata(&path)?;
    let id = format!("{}:{}:{}", socket.dev(), socket.ino(), socket.ctime());
    let active = fs::read_to_string(&marker).is_ok_and(|v| v == id);
    if enabled == active {
        return Ok(());
    }
    if enabled && !preset::effects::biri() {
        return Err(unsupported());
    }
    if enabled {
        preset::write_atomic(&marker, &id)?;
    }
    let result = niri::request(&path, json!({"Action":{"ToggleHardwareGrayscale":{}}}));
    // Удаляем отметку при отказе включить фильтр или после успешного выключения.
    if (enabled && result.is_err()) || (!enabled && result.is_ok()) {
        fs::remove_file(marker)?;
    }
    result.map(drop).map_err(|_| unsupported())
}
