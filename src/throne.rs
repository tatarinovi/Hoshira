use crate::config::{self, Error, Result};
use serde_json::{Value, json};
use std::io::{BufRead, Read};

pub fn store_key() -> Result<Value> {
    let path = config::config_path()?.with_file_name("throne.key");
    let mut line = Vec::new();
    std::io::stdin()
        .lock()
        .take(46)
        .read_until(b'\n', &mut line)?;
    let raw = line.strip_suffix(b"\n").unwrap_or(&line);
    let key = raw.strip_suffix(b"\r").unwrap_or(raw);
    if key.len() != 43
        || !key
            .iter()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, b'_' | b'-'))
    {
        return Err(Error::new(
            "invalid_value",
            "Проверьте формат ключа Rawline",
        ));
    }
    std::fs::create_dir_all(path.parent().unwrap())?;
    config::replace(&path, key)?;
    Ok(json!({"ok":true,"v":1}))
}
