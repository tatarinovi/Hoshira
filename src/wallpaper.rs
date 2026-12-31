use crate::config::{Error, Result};
use crate::i18n as tr;
use std::{collections::BTreeMap, path::PathBuf};

pub type Wallpapers = BTreeMap<String, PathBuf>;

pub fn validate(paths: &Wallpapers, check_files: bool) -> Result<()> {
    if paths.len() > 17 || paths.len() == 17 && !paths.contains_key("*") {
        return Err(Error::new(
            "invalid_value",
            "Expected at most 16 outputs and '*'",
        ));
    }
    for (output, path) in paths {
        if output.is_empty() || output.len() > 80 || output.chars().any(char::is_control) {
            return Err(Error::new("invalid_value", "Invalid output name"));
        }
        if !path.is_absolute() || path.as_os_str().as_encoded_bytes().contains(&0) {
            return Err(Error::new(
                "invalid_value",
                "Expected an absolute local wallpaper path",
            ));
        }
        // Removable media may be absent at startup. Keep the saved path for the next session.
        if check_files && !path.is_file() {
            return Err(Error::new(
                "invalid_value",
                format!("Wallpaper file not found: {}", path.display()),
            ));
        }
    }
    Ok(())
}

pub fn validate_blur(radius: u8) -> Result<()> {
    if radius > 64 {
        return Err(Error::new("invalid_value", "overview_blur must be 0..64"));
    }
    Ok(())
}

fn supported(path: &std::path::Path) -> bool {
    path.to_str().is_some()
        && path
            .extension()
            .and_then(|e| e.to_str())
            .is_some_and(|ext| {
                matches!(
                    ext.to_ascii_lowercase().as_str(),
                    "png" | "jpg" | "jpeg" | "webp"
                )
            })
}

// A single, short lived CLI request keeps directory walks off the IPC and UI threads.
pub fn gallery(folder: &str) -> Result<serde_json::Value> {
    let root = PathBuf::from(folder);
    if !root.is_absolute() {
        return Err(Error::new(
            "invalid_value",
            tr::WALLPAPER_ABSOLUTE_PATH_REQUIRED,
        ));
    }
    let mut queue = std::collections::VecDeque::from([root.clone()]);
    let mut files = Vec::new();
    let mut scanned = 0;
    let mut truncated = false;
    'walk: while let Some(directory) = queue.pop_front() {
        let entries = match std::fs::read_dir(&directory) {
            Ok(entries) => entries,
            Err(e) if directory == root => return Err(e.into()),
            Err(_) => continue,
        };
        for entry in entries.flatten() {
            scanned += 1;
            if scanned > 20000 || files.len() == 4096 {
                truncated = true;
                break 'walk;
            }
            if entry.file_name().as_encoded_bytes().starts_with(b".") {
                continue;
            }
            let Ok(kind) = entry.file_type() else {
                continue;
            };
            let path = entry.path();
            if kind.is_dir() {
                queue.push_back(path);
            } else if kind.is_file() && supported(&path) {
                files.push(path);
            }
        }
    }
    files.sort();
    Ok(serde_json::json!({"v":1,"ok":true,"files":files,"truncated":truncated}))
}

pub fn next(folder: &str, current: Option<&PathBuf>) -> Option<PathBuf> {
    let mut files = std::fs::read_dir(folder)
        .ok()?
        .flatten()
        .map(|e| e.path())
        .filter(|p| supported(p) && p.is_file())
        .collect::<Vec<_>>();
    files.sort();
    let index = current
        .and_then(|path| files.iter().position(|f| f == path))
        .map_or(0, |i| i + 1);
    files.get(index).or_else(|| files.first()).cloned()
}

#[test]
fn rotation_wraps_and_ignores_non_images() {
    let dir = std::env::temp_dir().join(format!("hoshira-rotation-{}", std::process::id()));
    std::fs::create_dir(&dir).unwrap();
    let folder = dir.to_str().unwrap();
    let a = dir.join("a.png");
    let b = dir.join("b.JPG");
    for path in [&a, &b, &dir.join("readme.txt")] {
        std::fs::write(path, []).unwrap();
    }
    assert_eq!(next(folder, None), Some(a.clone()));
    assert_eq!(next(folder, Some(&a)), Some(b.clone()));
    assert_eq!(next(folder, Some(&b)), Some(a));
    std::fs::remove_dir_all(dir).unwrap();
}

#[test]
fn gallery_lists_nested_images_without_following_symlinks() {
    let dir = std::env::temp_dir().join(format!("hoshira-gallery-{}", std::process::id()));
    std::fs::create_dir(&dir).unwrap();
    let nested = dir.join("Горы #1 %");
    std::fs::create_dir(&nested).unwrap();
    std::os::unix::fs::symlink(&dir, nested.join("loop")).unwrap();
    for path in [
        dir.join("a.JPEG"),
        dir.join(".hidden.png"),
        nested.join("b.webp"),
        nested.join("file.txt"),
    ] {
        std::fs::write(path, []).unwrap();
    }
    let names = gallery(dir.to_str().unwrap()).unwrap();
    assert_eq!(
        names["files"],
        serde_json::json!([dir.join("a.JPEG"), nested.join("b.webp")])
    );
    assert_eq!(names["truncated"], false);
    std::fs::remove_dir_all(&dir).unwrap();
    assert!(gallery(dir.to_str().unwrap()).is_err());
    assert!(gallery("relative").is_err());
}
