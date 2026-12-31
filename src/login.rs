//! Publish only images to a pre-provisioned SDDM directory. No theme code,
//! accounts, event history or configuration file crosses this boundary.
use crate::config::{Error, Result};
use crate::i18n as tr;
use serde_json::{Value, json};
use std::fs::{self, File, OpenOptions};
use std::io::{self, Read};
use std::os::unix::fs::{MetadataExt, OpenOptionsExt, PermissionsExt};
use std::path::Path;

fn color(hex: &str) -> Result<[u8; 3]> {
    if hex.len() != 7 || !hex.starts_with('#') || !hex[1..].bytes().all(|c| c.is_ascii_hexdigit()) {
        return Err(Error::new("invalid_value", tr::LOGIN_INVALID_COLOR));
    }
    let bits = u32::from_str_radix(&hex[1..], 16).unwrap().to_be_bytes();
    Ok([bits[1], bits[2], bits[3]])
}

fn write_asset(root: &Path, name: &str, data: impl Read) -> Result<()> {
    let path = root.join(format!(".{name}-{}", std::process::id()));
    let mut file = OpenOptions::new()
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(&path)?;
    let publish = || -> Result<()> {
        const LIMIT: u64 = 128 * 1024 * 1024;
        if io::copy(&mut data.take(LIMIT + 1), &mut file)? > LIMIT {
            return Err(Error::new("invalid_value", tr::LOGIN_WALLPAPER_TOO_LARGE));
        }
        file.set_permissions(fs::Permissions::from_mode(0o640))?;
        file.sync_all()?;
        fs::rename(&path, root.join(name))?;
        Ok(())
    };
    let result = publish();
    if result.is_err() {
        let _ = fs::remove_file(path);
    }
    result
}

fn publish(root: &Path, path: &Path, accent: &str, tint: &str) -> Result<Value> {
    let mut palette = b"P6\n2 1\n255\n".to_vec();
    palette.extend(color(accent)?);
    palette.extend(color(tint)?);
    let meta = fs::symlink_metadata(root)?;
    if !meta.is_dir() || meta.uid() != fs::metadata("/proc/self")?.uid() || meta.mode() & 0o027 != 0
    {
        return Err(Error::new("session", tr::LOGIN_INVALID_PERMISSIONS));
    }
    if !path.is_absolute() || !path.is_file() {
        return Err(Error::new(
            "invalid_value",
            tr::LOGIN_WALLPAPER_PATH_REQUIRED,
        ));
    }
    let mut file = File::open(path)?;
    let mut head = [0; 12];
    file.read_exact(&mut head)?;
    if !(head.starts_with(b"\x89PNG\r\n\x1a\n")
        || head.starts_with(b"\xff\xd8\xff")
        || (head.starts_with(b"RIFF") && &head[8..] == b"WEBP"))
    {
        return Err(Error::new("invalid_value", tr::LOGIN_UNSUPPORTED_WALLPAPER));
    }
    write_asset(root, "background", head.as_slice().chain(file))?;
    write_asset(root, "palette.ppm", palette.as_slice())?;
    Ok(json!({"ok":true,"v":1,"published":true}))
}

pub fn sync(path: &str, accent: &str, tint: &str) -> Result<Value> {
    let root = Path::new("/var/lib/hoshira-login/share");
    if !root.exists() {
        return Ok(json!({"ok":true,"v":1,"published":false}));
    }
    publish(root, Path::new(path), accent, tint)
}

#[test]
fn export_is_data_only() -> Result<()> {
    let dir = std::env::temp_dir().join(format!("hoshira-login-{}", std::process::id()));
    fs::create_dir(&dir)?;
    fs::set_permissions(&dir, fs::Permissions::from_mode(0o750))?;
    let image = std::env::current_dir()?.join("ui/assets/dusk.png");
    publish(&dir, &image, "#abcdef", "#102030")?;
    assert_eq!(fs::read(dir.join("background"))?, fs::read(&image)?);
    assert!(fs::read(dir.join("palette.ppm"))?.ends_with(&[171, 205, 239, 16, 32, 48]));
    assert!(publish(&dir, &image, "#12345g", "#102030").is_err());
    assert!(
        publish(
            &dir,
            &std::env::current_dir()?.join("Cargo.toml"),
            "#123456",
            "#102030"
        )
        .is_err()
    );
    fs::remove_dir_all(dir)?;
    Ok(())
}
