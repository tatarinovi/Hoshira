//! Local completion and explicit paste. Directory scans read names, never file contents.
use crate::config::{Error, Result};
use serde_json::{Value, json};
use std::collections::VecDeque;
use std::fmt::Write;
use std::fs;
use std::path::{Component, Path};

const MAX_BASE64: usize = (8usize << 20).div_ceil(3) * 4;
const MAX_ENTRIES: usize = 20000;

pub fn run(args: &[&str]) -> Result<Value> {
    match args {
        ["--paste"] => {
            let Some((mime, bytes)) = crate::clipboard::paste_image()? else {
                return Ok(json!({"ok":true}));
            };
            let extension = match mime {
                "image/png" if bytes.starts_with(b"\x89PNG\r\n\x1a\n") => "PNG",
                "image/jpeg" if bytes.starts_with(b"\xff\xd8\xff") => "JPEG",
                _ => return Err(Error::new("invalid_value", "Неподдерживаемое изображение")),
            };
            let name = format!("{extension} · {} КиБ", bytes.len().div_ceil(1024));
            Ok(
                json!({"ok":true,"image":{"name":name,"kind":"image","mimeType":mime,"data":base64(&bytes)}}),
            )
        }
        ["", _] => Ok(json!({"ok":true,"results":[]})),
        [dir, query] if Path::new(dir).is_absolute() && query.len() < 4096 => {
            Ok(json!({"ok":true,"results":search(Path::new(dir), query)?}))
        }
        _ => Err(Error::new("usage", "Нужны каталог проекта и строка поиска")),
    }
}

fn search(root: &Path, query: &str) -> Result<Vec<Value>> {
    let mut queue = VecDeque::from([root.to_owned()]);
    let query = query.to_lowercase();
    let mut hits = vec![];
    let mut count = 0;
    'scan: while let Some(directory) = queue.pop_front() {
        let entries = match fs::read_dir(&directory) {
            Ok(entries) => entries,
            Err(e) if directory == root => return Err(e.into()),
            Err(_) => continue,
        };
        for entry in entries.flatten() {
            count += 1;
            if count > MAX_ENTRIES {
                break 'scan;
            }
            let Ok(name) = entry.file_name().into_string() else {
                continue;
            };
            if name.starts_with('.') || name.chars().any(char::is_control) {
                continue;
            }
            let Ok(kind) = entry.file_type() else {
                continue;
            };
            let path = entry.path();
            let Ok(relative) = path.strip_prefix(root) else {
                continue;
            };
            if kind.is_dir() {
                if matches!(name.as_str(), "node_modules" | "target" | "__pycache__") {
                    continue;
                }
                if relative.components().count() < 15 {
                    queue.push_back(path.clone());
                }
            } else if !kind.is_file() {
                continue;
            }
            let Some(label) = relative.to_str() else {
                continue;
            };
            let lower = label.to_lowercase();
            if let Some(position) = lower.find(&query) {
                let rank = (
                    !name.to_lowercase().starts_with(&query),
                    position,
                    label.len(),
                );
                hits.push((rank, label.to_owned(), kind.is_dir()));
            }
        }
        if query.is_empty() && hits.len() >= 30 {
            break;
        }
    }
    hits.sort_unstable();
    Ok(hits
        .into_iter()
        .take(30)
        .map(|(_, name, dir)| {
            let (kind, description) = if dir {
                ("directory", "Папка")
            } else {
                ("file", "Файл")
            };
            json!({"name":name,"kind":kind,"description":description})
        })
        .collect())
}

fn file_uri(path: &Path) -> String {
    let mut uri = String::from("file://");
    for &b in path.as_os_str().as_encoded_bytes() {
        if b.is_ascii_alphanumeric() || b"/-._~".contains(&b) {
            uri.push(b as char);
        } else {
            write!(uri, "%{b:02X}").unwrap();
        }
    }
    uri
}

pub fn prompt(request: &Value, cwd: &Path) -> std::result::Result<Value, &'static str> {
    let mut blocks = vec![];
    let text = request["text"].as_str().unwrap_or_default();
    if !text.trim().is_empty() {
        blocks.push(json!({"type":"text","text":text}));
    }
    let mut size = 0;
    let attachments = request["attachments"]
        .as_array()
        .map(Vec::as_slice)
        .unwrap_or_default();
    if attachments.len() > 12 {
        return Err("Допускается до 12 вложений");
    }
    for attachment in attachments {
        match attachment["kind"].as_str() {
            Some("file" | "directory") => {
                let name = attachment["name"].as_str().unwrap_or_default();
                if name.is_empty()
                    || name.len() > 4096
                    || Path::new(name)
                        .components()
                        .any(|c| !matches!(c, Component::Normal(_)))
                {
                    return Err("Нужен относительный путь в проекте");
                }
                let root = cwd.canonicalize().map_err(|_| "Папка проекта недоступна")?;
                let path = root.join(name);
                let is_dir = attachment["kind"] == "directory";
                if path.canonicalize().as_ref().ok() != Some(&path)
                    || !(if is_dir {
                        path.is_dir()
                    } else {
                        path.is_file()
                    })
                {
                    return Err("Вложение недоступно или ссылается на другой путь");
                }
                let mut link = json!({"type":"resource_link","name":name,"uri":file_uri(&path)});
                if is_dir {
                    link["mimeType"] = json!("inode/directory");
                }
                blocks.push(link);
            }
            Some("image") => {
                let mime = attachment["mimeType"].as_str().unwrap_or_default();
                let data = attachment["data"].as_str().unwrap_or_default();
                size += data.len();
                if size > MAX_BASE64 {
                    return Err("Общий размер изображений больше 8 МиБ");
                }
                if !matches!(mime, "image/png" | "image/jpeg")
                    || data.is_empty()
                    || !data.len().is_multiple_of(4)
                    || !data
                        .bytes()
                        .all(|b| b.is_ascii_alphanumeric() || b"+/=".contains(&b))
                {
                    return Err("Некорректное изображение");
                }
                blocks.push(json!({"type":"image","mimeType":mime,"data":data}));
            }
            _ => return Err("Неизвестный тип вложения"),
        }
    }
    if blocks.is_empty() {
        return Err("Введите запрос");
    }
    Ok(Value::Array(blocks))
}

fn base64(bytes: &[u8]) -> String {
    const ALPHABET: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(bytes.len().div_ceil(3) * 4);
    for chunk in bytes.chunks(3) {
        let mut group = [0; 4];
        group[1..=chunk.len()].copy_from_slice(chunk);
        let bits = u32::from_be_bytes(group);
        for i in 0..4 {
            out.push(if i > chunk.len() {
                '='
            } else {
                ALPHABET[((bits >> (18 - i * 6)) & 63) as usize] as char
            });
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::symlink;

    #[test]
    fn bounded_context() {
        let root = std::env::temp_dir().join(format!("sorae-context-{}", std::process::id()));
        fs::create_dir(&root).unwrap();
        fs::create_dir(root.join("src")).unwrap();
        fs::create_dir(root.join("target")).unwrap();
        fs::write(root.join("src/п #.rs"), "private").unwrap();
        fs::write(root.join("target/no.rs"), "private").unwrap();
        fs::write(root.join(".env"), "private").unwrap();
        symlink("/tmp", root.join("link")).unwrap();
        assert_eq!(search(&root, "").unwrap().len(), 2);
        let rows = search(&root, ".RS").unwrap();
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0]["name"], "src/п #.rs");
        let p = prompt(&json!({"text":"test","attachments":rows}), &root).unwrap();
        assert_eq!(p[1]["type"], "resource_link");
        assert!(
            p[1]["uri"]
                .as_str()
                .unwrap()
                .ends_with("/src/%D0%BF%20%23.rs")
        );
        assert!(!p.to_string().contains("private"));
        for name in ["..", "/tmp", "link", "missing"] {
            assert!(
                prompt(
                    &json!({"attachments":[{"kind":"directory","name":name}]}),
                    &root
                )
                .is_err()
            );
        }
        fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn image_only_prompt() {
        assert_eq!(base64(b"abc"), "YWJj");
        assert_eq!(base64(b"ab"), "YWI=");
        assert_eq!(base64(b"a"), "YQ==");
        let image = json!({"kind":"image","mimeType":"image/png","data":"iVBORw0KGgo="});
        let p = prompt(&json!({"attachments":[image]}), Path::new("/")).unwrap();
        assert_eq!(p[0]["type"], "image");
        assert_eq!(p[0]["data"], image["data"]);
        assert!(prompt(&json!({"attachments":vec![image;13]}), Path::new("/")).is_err());
    }
}
