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
}
