//! Inspect one explicit selection. Never open URLs or execute clipboard data.
use super::Entry;
use serde::Serialize;
use std::path::Path;

#[derive(Serialize)]
pub(super) struct Action {
    pub kind: &'static str,
    pub value: String,
}

pub(super) fn inspect(entry: &Entry) -> Option<Action> {
    if entry.data.kind.starts_with("image/") {
        return None;
    }
    let raw = std::str::from_utf8(&entry.data.bytes).ok()?;
    let text = raw.trim();
    let (kind, value) = if let Some(color) = color(text) {
        color
    } else if text.starts_with(['[', '{']) {
        ("json", pretty(text)?)
    } else if text.starts_with("http://") || text.starts_with("https://") {
        ("clean", clean(text)?)
    } else {
        ("folder", folder(raw.trim_end_matches(['\r', '\n']))?)
    };
    Some(Action { kind, value })
}

fn color(input: &str) -> Option<(&'static str, String)> {
    let text = input.to_ascii_lowercase();
    if let Some(hex) = text
        .strip_prefix('#')
        .filter(|s| matches!(s.len(), 3 | 6) && s.bytes().all(|b| b.is_ascii_hexdigit()))
    {
        let value = u32::from_str_radix(hex, 16).ok()?;
        let rgb = if hex.len() == 3 {
            [value >> 8, (value >> 4) & 15, value & 15].map(|c| c * 17)
        } else {
            [value >> 16, (value >> 8) & 255, value & 255]
        };
        return Some(("rgb", format!("rgb({}, {}, {})", rgb[0], rgb[1], rgb[2])));
    }
    let args = text.strip_prefix("rgb(")?.strip_suffix(')')?;
    let mut parts = args.split(',');
    let mut channel = || parts.next()?.trim().parse::<u8>().ok();
    let (r, g, b) = (channel()?, channel()?, channel()?);
    parts
        .next()
        .is_none()
        .then(|| ("hex", format!("#{r:02X}{g:02X}{b:02X}")))
}

fn clean(input: &str) -> Option<String> {
    if input.chars().any(|c| c.is_control() || c.is_whitespace()) {
        return None;
    }
    let (url, fragment) = input.split_at(input.find('#').unwrap_or(input.len()));
    let (base, query) = url.split_once('?')?;
    let host = base.split_once("://")?.1.split('/').next()?;
    if host.is_empty() || host.contains('@') {
        return None;
    }
    let mut keep = Vec::new();
    let mut changed = false;
    for part in query.split('&') {
        let key = part.split('=').next()?.to_ascii_lowercase();
        if matches!(
            key.as_str(),
            "signature" | "sig" | "x-amz-signature" | "x-goog-signature"
        ) {
            return None;
        }
        if key.starts_with("utm_")
            || matches!(key.as_str(), "gclid" | "fbclid" | "yclid" | "msclkid")
        {
            changed = true;
        } else {
            keep.push(part);
        }
    }
    changed.then(|| {
        format!(
            "{base}{}{}{fragment}",
            if keep.is_empty() { "" } else { "?" },
            keep.join("&")
        )
    })
}

fn folder(input: &str) -> Option<String> {
    let decoded;
    let path = if let Some(encoded) = input.strip_prefix("file://") {
        if encoded.contains(['#', '?']) || !encoded.starts_with('/') {
            return None;
        }
        let mut bytes = encoded.bytes();
        let mut out = Vec::new();
        while let Some(byte) = bytes.next() {
            out.push(if byte == b'%' {
                let hex = [bytes.next()?, bytes.next()?];
                u8::from_str_radix(std::str::from_utf8(&hex).ok()?, 16).ok()?
            } else {
                byte
            });
        }
        decoded = String::from_utf8(out).ok()?;
        decoded.as_str()
    } else {
        input
    };
    if !path.starts_with('/') || path.starts_with("//") || path.chars().any(char::is_control) {
        return None;
    }
    let path = Path::new(path);
    let meta = path.metadata().ok()?;
    if meta.is_dir() {
        Some(path.to_str()?.into())
    } else if meta.is_file() {
        Some(path.parent()?.to_str()?.into())
    } else {
        None
    }
}

// Validate with serde_json, then change whitespace only. Map deserialization and
// serialization would otherwise collapse duplicate keys and round long numbers.
fn pretty(text: &str) -> Option<String> {
    serde_json::from_str::<serde::de::IgnoredAny>(text).ok()?;
    let mut output = String::new();
    let mut depth = 0usize;
    let mut string = false;
    let mut escaped = false;
    let mut prev = '\0';
    let newline = |out: &mut String, n| {
        out.push('\n');
        out.push_str(&"  ".repeat(n));
    };
    for c in text.chars() {
        if output.len() > 65536 || depth > 128 {
            return None;
        }
        if string {
            output.push(c);
            if !escaped && c == '"' {
                string = false;
            }
            escaped = !escaped && c == '\\';
        } else if !c.is_ascii_whitespace() {
            let opening = matches!(prev, '[' | '{');
            if matches!(c, ']' | '}') {
                depth = depth.checked_sub(1)?;
                if !opening {
                    newline(&mut output, depth);
                }
            } else if opening || prev == ',' {
                newline(&mut output, depth);
            }
            if matches!(c, '[' | '{') {
                depth += 1;
            }
            output.push(c);
            if c == ':' {
                output.push(' ');
            }
            string = c == '"';
        } else {
            continue;
        }
        prev = c;
    }
    (output.len() <= 65536 && output != text).then_some(output)
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn color_boundaries() {
        assert_eq!(color("#f03").unwrap().1, "rgb(255, 0, 51)");
        assert_eq!(color("RGB(255, 0, 51)").unwrap().1, "#FF0033");
        assert!(color("rgb(65536,0,0)").is_none());
        assert!(color("#12345678").is_none());
    }
    #[test]
    fn preserves_json_tokens() {
        let text = r#"{"a":123456789012345678901,"a":[1.00,"a: , \" b",{}]}"#;
        let result = pretty(text).unwrap();
        assert_eq!(
            result,
            "{\n  \"a\": 123456789012345678901,\n  \"a\": [\n    1.00,\n    \"a: , \\\" b\",\n    {}\n  ]\n}"
        );
        assert!(pretty("{bad}").is_none());
    }
    #[test]
    fn links_keep_user_parameters_and_fragment() {
        assert_eq!(
            clean("https://example.com/?utm_source=x&a=b%3D&a=2&gclid=x#z").unwrap(),
            "https://example.com/?a=b%3D&a=2#z"
        );
        assert!(clean("https://example.com/?sig=2&fbclid=q").is_none());
        assert!(clean("https://example.com/#?utm_medium=x").is_none());
    }
    #[test]
    fn local_paths_only() {
        assert_eq!(folder("file:///tmp").as_deref(), Some("/tmp"));
        for value in [
            "//host/share",
            "file://host/tmp",
            "/tmp\n/tmp",
            "./",
            "file:///tmp%00",
        ] {
            assert!(folder(value).is_none());
        }
    }
}
