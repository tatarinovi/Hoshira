use super::{Error, Result, Value, json, lookup, parse, unsupported};
const NAMES: &[&str] = &[
    "workspace-switch",
    "window-open",
    "window-close",
    "horizontal-view-movement",
    "window-movement",
    "window-resize",
    "config-notification-open-close",
    "screenshot-ui-open",
    "overview-open-close",
    "recent-windows-close",
    "focus-ring",
];
fn fields(text: &str) -> Result<Vec<(String, String, std::ops::Range<usize>)>> {
    let tree = parse(text)?;
    let mut out = vec![];
    for name in NAMES {
        let Some(block) = lookup(&tree, &["animations", name])? else {
            continue;
        };
        if let Some(duration) = block.single("duration-ms")?
            && let [arg] = duration.args.as_slice()
        {
            out.push((name.to_string(), "duration".into(), arg.clone()));
        }
        if let Some(spring) = block.single("spring")? {
            for arg in &spring.args {
                if let Some(raw) = text[arg.clone()].strip_prefix("stiffness=")
                    && raw.parse::<u32>().is_ok()
                {
                    out.push((
                        name.to_string(),
                        "spring".into(),
                        arg.end - raw.len()..arg.end,
                    ));
                }
            }
        }
    }
    Ok(out)
}
pub(super) fn data(text: &str) -> Result<Value> {
    let mut out = vec![];
    for (name, kind, span) in fields(text)? {
        if let Ok(value) = text[span].parse::<u32>() {
            out.push(json!({"name":name,"kind":kind,"value":value}));
        }
    }
    Ok(json!(out))
}
pub(super) fn update(text: &str, key: &str, raw: &str) -> Result<String> {
    for (name, kind, span) in fields(text)? {
        if key != name {
            continue;
        }
        let n = raw.parse::<u32>().map_err(|_| unsupported())?;
        if !(if kind == "spring" { 1..=5000 } else { 0..=3000 }).contains(&n) {
            return Err(Error::new(
                "invalid_value",
                "Значение вне диапазона анимации",
            ));
        }
        let mut next = text.to_owned();
        next.replace_range(span, &n.to_string());
        return Ok(next);
    }
    Err(unsupported())
}
const CURVES: &[&str] = &["linear", "ease-out-quad", "ease-out-cubic", "ease-out-expo"];

fn parameter(
    text: &str,
    spring: &super::Node<'_>,
    name: &str,
) -> Result<Option<std::ops::Range<usize>>> {
    let mut found = None;
    for arg in &spring.args {
        if let Some((key, raw)) = text[arg.clone()].split_once('=')
            && key == name
        {
            if found.is_some() || raw.parse::<f64>().is_err() {
                return Err(unsupported());
            }
            found = Some(arg.end - raw.len()..arg.end);
        }
    }
    Ok(found)
}

pub(super) fn controls(text: &str, biri: bool) -> Result<Value> {
    let tree = parse(text)?;
    let mut rows = Vec::new();
    let existing = data(text)?;
    for &name in NAMES {
        if name == "focus-ring" && !biri {
            continue;
        }
        let mut row = existing
            .as_array()
            .unwrap()
            .iter()
            .find(|row| row["name"] == name)
            .cloned()
            .unwrap_or_else(|| json!({"name":name,"kind":"default"}));
        let block = lookup(&tree, &["animations", name])?;
        row["enabled"] = json!(lookup(&tree, &["animations", name, "off"])?.is_none());
        if let Some(block) = block {
            if let Some(spring) = block.single("spring")? {
                for (key, arg) in [("damping", "damping-ratio"), ("epsilon", "epsilon")] {
                    if let Some(span) = parameter(text, spring, arg)? {
                        row[key] = json!(text[span].parse::<f64>().map_err(|_| unsupported())?);
                    }
                }
            }
            if let Some(curve) = block.single("curve")?
                && let [span] = curve.args.as_slice()
            {
                let value = text[span.clone()].trim_matches('"');
                if CURVES.contains(&value) {
                    row["curve"] = json!(value);
                }
            }
        }
        rows.push(row);
    }
    Ok(json!(rows))
}

fn invalid() -> Error {
    Error::new(
        "invalid_value",
        "Неизвестная анимация или недопустимое значение",
    )
}

// Remove only the off token and its optional terminator. Keep KDL comments,
// custom shaders, disabled nodes and Biri's drag-physics block byte-for-byte.
fn toggle(text: &str, path: &[&str], enabled: bool) -> Result<String> {
    let tree = parse(text)?;
    let mut next = text.to_string();
    if let Some(group) = lookup(&tree, path)? {
        if let Some(off) = group.single("off")? {
            if !off.args.is_empty() || off.block.is_some() {
                return Err(unsupported());
            }
            if enabled {
                let mut span = off.span();
                if text[span.end..].starts_with(';') {
                    span.end += 1;
                }
                next.replace_range(span, "");
            }
        } else if !enabled {
            next.insert_str(group.body()?.start, " off;");
        }
    } else if !enabled {
        if let Some(group) = tree.single("animations")? {
            next.insert_str(
                group.body()?.start,
                &format!("\n    {} {{ off; }};\n", path[1]),
            );
        } else if path.len() == 1 {
            next.push_str("\nanimations { off; }\n");
        } else {
            next.push_str(&format!("\nanimations {{ {} {{ off; }}; }}\n", path[1]));
        }
    }
    Ok(next)
}

fn edit(text: &str, name: &str, key: &str, value: &Value) -> Result<String> {
    let path = ["animations", name];
    if key == "enabled" {
        return toggle(text, &path, value.as_bool().ok_or_else(invalid)?);
    }
    if key == "value" {
        return update(text, name, &value.as_u64().ok_or_else(invalid)?.to_string());
    }
    let tree = parse(text)?;
    let block = lookup(&tree, &path)?.ok_or_else(unsupported)?;
    let (span, replacement) = match key {
        "damping" | "epsilon" => {
            let spring = block.single("spring")?.ok_or_else(unsupported)?;
            let (field, range) = if key == "damping" {
                ("damping-ratio", 0.1..=3.0)
            } else {
                ("epsilon", 0.000001..=0.1)
            };
            let span = parameter(text, spring, field)?.ok_or_else(unsupported)?;
            let n = value
                .as_f64()
                .filter(|v| range.contains(v))
                .ok_or_else(invalid)?;
            (span, n.to_string())
        }
        "curve" => {
            let curve = block.single("curve")?.ok_or_else(unsupported)?;
            let [span] = curve.args.as_slice() else {
                return Err(unsupported());
            };
            if !CURVES.contains(&text[span.clone()].trim_matches('"')) {
                return Err(unsupported());
            }
            let name = value
                .as_str()
                .filter(|v| CURVES.contains(v))
                .ok_or_else(invalid)?;
            (span.clone(), format!("\"{name}\""))
        }
        _ => return Err(invalid()),
    };
    let mut next = text.to_string();
    next.replace_range(span, &replacement);
    Ok(next)
}

pub(super) fn batch(text: &str, raw: &str, biri: bool) -> Result<String> {
    let patch: Value = serde_json::from_str(raw).map_err(|_| invalid())?;
    let mut next = text.to_owned();
    for (name, value) in patch.as_object().ok_or_else(invalid)? {
        match name.as_str() {
            "enabled" => {
                next = toggle(&next, &["animations"], value.as_bool().ok_or_else(invalid)?)?
            }
            "speed" => {
                next = super::update(
                    &next,
                    "speed",
                    &value.as_f64().ok_or_else(invalid)?.to_string(),
                    biri,
                )?
            }
            name if NAMES.contains(&name) && (name != "focus-ring" || biri) => {
                for (key, field) in value.as_object().ok_or_else(invalid)? {
                    next = edit(&next, name, key, field)?;
                }
            }
            _ => return Err(invalid()),
        }
    }
    Ok(next)
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn preserve_springs() {
        let old = "animations { window-open { duration-ms 200; }; window-resize { spring damping-ratio=1.0 stiffness=900 epsilon=0.1; }; }";
        assert_eq!(data(old).unwrap().as_array().unwrap().len(), 2);
        let new = update(old, "window-resize", "700").unwrap();
        assert_eq!(new, old.replace("900", "700"));
        assert!(update(old, "window-open", "-1").is_err());
    }

    #[test]
    fn profiles_preserve_unknown_fields_and_reject_injection() {
        let old = r#"animations {
            // untouched
            window-open { duration-ms 200; curve "ease-out-quad"; custom-shader "keep"; }
            window-resize { spring damping-ratio=1.0 stiffness=900 epsilon=0.001; }
        }"#;
        let patch = r#"{"speed":0.8,"window-open":{"enabled":false,"curve":"linear","value":100},"window-resize":{"damping":0.75,"epsilon":0.0001,"value":560}}"#;
        let new = batch(old, patch, false).unwrap();
        assert!(new.contains("damping-ratio=0.75 stiffness=560 epsilon=0.0001"));
        assert!(new.contains(r#"off; duration-ms 100; curve "linear"; custom-shader "keep";"#));
        assert!(new.contains("// untouched"));
        let reset = batch(&new, r#"{"window-open":{"enabled":true}}"#, false).unwrap();
        assert!(!reset.contains("off;"));
        for invalid in [
            r#"{"speed":4}"#,
            r#"{"window-open":{"value":-1}}"#,
            r#"{"window-open":{"curve":"x; off;"}}"#,
            r#"{"window-resize":{"epsilon":0}}"#,
            r#"{"window-open":{"enabled":1}}"#,
            r#"{"focus-ring":{"enabled":false}}"#,
        ] {
            assert!(batch(old, invalid, false).is_err());
        }
    }
    #[test]
    fn global_and_missing_animation_toggles() {
        let text = batch(
            "",
            r#"{"enabled":false,"focus-ring":{"enabled":false}}"#,
            true,
        )
        .unwrap();
        let rows = controls(&text, true).unwrap();
        assert_eq!(rows.as_array().unwrap().last().unwrap()["enabled"], false);
        let reset = batch(
            &text,
            r#"{"enabled":true,"focus-ring":{"enabled":true}}"#,
            true,
        )
        .unwrap();
        assert!(!reset.contains("off;"));
    }
}
