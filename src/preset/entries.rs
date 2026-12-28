//! Edit one repeated top-level declaration, preserving other declarations.
use super::startup::{HELPER, Launch};
use super::{
    Error, Node, Result, Value, conflict, invalid, json, nodes::parse_root, options, parse,
    unsupported,
};

fn target(section: &str, n: &Node) -> bool {
    match section {
        "workspaces" => n.name == "workspace",
        "rules" => n.name == "window-rule",
        "autostart" => matches!(n.name, "spawn-at-startup" | "spawn-sh-at-startup"),
        _ => false,
    }
}
fn string(s: &str) -> Result<String> {
    serde_json::from_str(s).map_err(|_| unsupported())
}
fn arg<'a>(s: &'a str, node: &Node) -> Result<&'a str> {
    let [a] = node.args.as_slice() else {
        return Err(unsupported());
    };
    Ok(&s[a.clone()])
}
fn child_string(s: &str, node: &Node, name: &str) -> Result<String> {
    if let Some(n) = node.single(name)? {
        string(arg(s, n)?)
    } else {
        Ok(String::new())
    }
}
fn read_entry(s: &str, n: &Node) -> Result<Value> {
    match n.name {
        "workspace" => {
            Ok(json!({"name":string(arg(s,n)?)?,"output":child_string(s,n,"open-on-output")?}))
        }
        "spawn-at-startup" | "spawn-sh-at-startup" => {
            let shell = n.name == "spawn-sh-at-startup";
            let command = if shell {
                string(arg(s, n)?)?
            } else {
                let args = n
                    .args
                    .iter()
                    .map(|a| string(&s[a.clone()]))
                    .collect::<Result<Vec<_>>>()?;
                if args.is_empty() {
                    return Err(unsupported());
                }
                if matches!(args.as_slice(), [bin, op, ..] if bin == HELPER && op == "startup") {
                    let [_, _, raw] = args.as_slice() else {
                        return Err(unsupported());
                    };
                    let launch =
                        Launch::from_value(serde_json::from_str(raw).map_err(|_| unsupported())?)?;
                    launch.argv()?;
                    let mut row = json!(launch);
                    row["enabled"] = json!(n.disabled.is_none());
                    return Ok(row);
                }
                serde_json::to_string(&args).map_err(|_| unsupported())?
            };
            Ok(
                json!({"shell":shell,"command":command,"enabled":n.disabled.is_none(),"workspace":"","delay":0,"app_id":"","network":false}),
            )
        }
        "window-rule" => {
            let mut item = json!({
                "app":"","title":"",
                "workspace":child_string(s,n,"open-on-workspace")?,
                "output":child_string(s,n,"open-on-output")?,
                "x":null,"y":null,"anchor":"top-left",
            });
            for &(key, field) in SIZES {
                item[key] = match n.single(field)? {
                    None => Value::Null,
                    Some(size) => {
                        let [fixed] = size.children.as_slice() else {
                            return Err(unsupported());
                        };
                        if fixed.name != "fixed" || fixed.block.is_some() || !size.args.is_empty() {
                            return Err(unsupported());
                        }
                        json!(arg(s, fixed)?.parse::<u32>().map_err(|_| unsupported())?)
                    }
                };
            }
            if let Some(position) = n.single("default-floating-position")? {
                let mut args = position.args.iter();
                while let Some(range) = args.next() {
                    let (key, raw) = s[range.clone()].split_once('=').ok_or_else(unsupported)?;
                    match key {
                        "x" | "y" if item[key].is_null() => {
                            item[key] = json!(raw.parse::<i32>().map_err(|_| unsupported())?);
                        }
                        "relative-to" if raw.is_empty() => {
                            let anchor = string(&s[args.next().ok_or_else(unsupported)?.clone()])?;
                            if !ANCHORS.contains(&anchor.as_str()) {
                                return Err(unsupported());
                            }
                            item["anchor"] = json!(anchor);
                        }
                        _ => return Err(unsupported()),
                    }
                }
                if item["x"].is_null() || item["y"].is_null() || position.block.is_some() {
                    return Err(unsupported());
                }
            }
            if let Some(m) = n.single("match")? {
                let (chunks, remainder) = m.args.as_chunks::<2>();
                for pair in chunks {
                    let key = match &s[pair[0].clone()] {
                        "app-id=" => "app",
                        "title=" => "title",
                        _ => return Err(unsupported()),
                    };
                    item[key] = json!(string(&s[pair[1].clone()])?);
                }
                if !remainder.is_empty() {
                    return Err(unsupported());
                }
            }
            if n.children.iter().any(|c| c.name == "exclude") {
                return Err(unsupported());
            }
            for &(key, field) in FIELDS {
                item[key] = match n.single(field)? {
                    None => Value::Null,
                    Some(child) => {
                        serde_json::from_str(arg(s, child)?).map_err(|_| unsupported())?
                    }
                };
            }
            Ok(item)
        }
        _ => Err(unsupported()),
    }
}
const ANCHORS: &[&str] = &["top-left", "top-right", "bottom-left", "bottom-right"];
const SIZES: &[(&str, &str)] = &[
    ("width", "default-column-width"),
    ("height", "default-window-height"),
];
const FIELDS: &[(&str, &str)] = &[
    ("radius", "geometry-corner-radius"),
    ("clip", "clip-to-geometry"),
    ("opacity", "opacity"),
    ("floating", "open-floating"),
    ("maximized", "open-maximized"),
    ("fullscreen", "open-fullscreen"),
];

pub(super) fn read(s: &str, section: &str) -> Result<Value> {
    let root = parse_root(s, section == "autostart")?;
    let mut entries = vec![];
    for node in root.children.iter().filter(|n| target(section, n)) {
        let entry = read_entry(s, node).unwrap_or_else(|_| {
            let description = s[node.span()].chars().take(170).collect::<String>();
            json!({"readonly": true, "description": description})
        });
        entries.push(entry);
    }
    if section == "workspaces" {
        super::workspace_order::describe(s, &mut entries)?;
    }
    Ok(json!(entries))
}

fn text(v: &Value) -> Result<&str> {
    v.as_str()
        .filter(|s| s.len() <= 4096 && !s.chars().any(char::is_control))
        .ok_or_else(invalid)
}

fn startup(value: &Value) -> Result<String> {
    let mut payload = value.clone();
    let enabled = payload
        .as_object_mut()
        .and_then(|row| row.remove("enabled"))
        .and_then(|v| v.as_bool())
        .ok_or_else(invalid)?;
    let prefix = if enabled { "" } else { "/-" };
    let launch = Launch::from_value(payload)?;
    let args = launch.argv()?;
    if launch.delay != 0
        || !launch.workspace.is_empty()
        || launch.network
        || !launch.app_id.is_empty()
    {
        let payload = json!(launch).to_string();
        return Ok(format!(
            r#"{prefix}spawn-at-startup "{HELPER}" "startup" {}"#,
            json!(payload)
        ));
    }
    if launch.shell {
        return Ok(format!(
            "{prefix}spawn-sh-at-startup {}",
            json!(launch.command)
        ));
    }
    let args = args
        .iter()
        .map(|arg| json!(arg).to_string())
        .collect::<Vec<_>>();
    Ok(format!("{prefix}spawn-at-startup {}", args.join(" ")))
}

fn workspace(original: &str, value: &Value) -> Result<String> {
    let name = text(&value["name"])?;
    if name.trim().is_empty() || name.trim() != name {
        return Err(invalid());
    }
    let output = text(&value["output"])?;
    let mut next = if original.is_empty() {
        format!("workspace {}", json!(name))
    } else {
        let tree = parse(original)?;
        let mut next = original.to_string();
        next.replace_range(tree.children[0].args[0].clone(), &json!(name).to_string());
        next
    };
    let plain = parse(&next)?.children[0].block.is_none();
    if plain && !output.is_empty() {
        next.push_str(" {}");
    }
    if output.is_empty() && plain {
        return Ok(next);
    }
    options::set(
        &next,
        "workspace.open-on-output",
        (!output.is_empty()).then(|| json!(output).to_string()),
    )
}

fn rule(original: &str, value: &Value, patch: &Value) -> Result<String> {
    let mut next = if original.is_empty() {
        "window-rule {}".to_string()
    } else {
        original.to_owned()
    };
    for (field, path) in [
        ("workspace", "window-rule.open-on-workspace"),
        ("output", "window-rule.open-on-output"),
    ] {
        if let Some(v) = patch.get(field) {
            let name = text(v)?;
            next = options::set(
                &next,
                path,
                (!name.is_empty()).then(|| json!(name).to_string()),
            )?;
        }
    }
    for &(key, field) in SIZES {
        if let Some(v) = patch.get(key) {
            let path = format!("window-rule.{field}");
            next = if v.is_null() {
                replace_geometry(&next, field, None)?
            } else {
                let size = v
                    .as_u64()
                    .filter(|n| (1..=65535).contains(n))
                    .ok_or_else(invalid)?;
                options::set(&next, &format!("{path}.fixed"), Some(size.to_string()))?
            };
        }
    }
    if ["x", "y", "anchor"]
        .iter()
        .any(|key| patch.get(key).is_some())
    {
        let anchor = text(&value["anchor"])?;
        if !ANCHORS.contains(&anchor) {
            return Err(invalid());
        }
        let field = "default-floating-position";
        let args = if !value["x"].is_null() || !value["y"].is_null() {
            let coordinate = |key: &str| {
                value[key]
                    .as_i64()
                    .filter(|n| (-65535..=65535).contains(n))
                    .ok_or_else(invalid)
            };
            Some(format!(
                "x={} y={} relative-to={}",
                coordinate("x")?,
                coordinate("y")?,
                json!(anchor)
            ))
        } else {
            None
        };
        next = replace_geometry(&next, field, args)?;
    }
    for &(key, field) in FIELDS {
        if patch.get(key).is_none() {
            continue;
        }
        let v = &value[key];
        if !v.is_null() {
            let valid = match key {
                "opacity" => v.as_f64().is_some_and(|x| (0.0..=1.0).contains(&x)),
                "radius" => v.as_f64().is_some_and(|x| (0.0..=256.).contains(&x)),
                _ => v.is_boolean(),
            };
            if !valid {
                return Err(invalid());
            }
        }
        next = options::set(
            &next,
            &format!("window-rule.{field}"),
            (!v.is_null()).then(|| v.to_string()),
        )?;
    }
    let mut filter = String::new();
    for (key, field) in [("app", "app-id"), ("title", "title")] {
        let pattern = text(&value[key])?;
        if !pattern.is_empty() {
            filter.push_str(&format!(" {field}={}", json!(pattern)));
        }
    }
    let tree = parse(&next)?;
    let node = &tree.children[0];
    if node.children.iter().all(|n| n.name == "match") {
        return Err(Error::new(
            "invalid_value",
            "Выберите хотя бы одно действие правила.",
        ));
    }
    if patch.get("app").is_none() && patch.get("title").is_none() {
        return Ok(next);
    }
    if let Some(m) = node.single("match")? {
        if filter.is_empty() {
            let span = m.span();
            options::remove(&mut next, span);
        } else {
            next.replace_range(m.span(), &format!("match{filter}"));
        }
    } else if !filter.is_empty() {
        let at = node.body()?.start;
        let end = if next[at..].starts_with('\n') {
            ""
        } else {
            "\n"
        };
        next.insert_str(at, &format!("\n    match{filter}{end}"));
    }
    Ok(next)
}

// Never discard comments or disabled subnodes when replacing a geometry override.
fn replace_geometry(s: &str, field: &str, args: Option<String>) -> Result<String> {
    let tree = parse(s)?;
    let Some(node) = tree.children[0].single(field)? else {
        return options::set(s, &format!("window-rule.{field}"), args);
    };
    let raw = &s[node.span()];
    if raw.contains("//") || raw.contains("/*") || raw.contains("/-") {
        return Err(unsupported());
    }
    let mut next = s.to_owned();
    if let Some(args) = args {
        next.replace_range(node.span(), &format!("{field} {args}"));
    } else {
        options::remove(&mut next, node.span());
    }
    Ok(next)
}

pub(super) fn update(s: &str, section: &str, patch: &Value) -> Result<String> {
    if section == "workspaces" {
        return super::workspace_order::update(s, patch);
    }
    if section == "rules"
        && let Some(dest) = patch.get("move_to")
    {
        let mut fields = patch.as_object().cloned().ok_or_else(invalid)?;
        fields.remove("move_to");
        if fields.contains_key("delete") {
            return Err(invalid());
        }
        let source = patch["index"].as_u64().ok_or_else(invalid)? as usize;
        let dest = dest.as_u64().ok_or_else(invalid)? as usize;
        let mut next = if fields.len() > 1 {
            update_entry(s, section, &Value::Object(fields))?
        } else {
            s.to_owned()
        };
        let tree = parse(&next)?;
        let rules: Vec<_> = tree
            .children
            .iter()
            .filter(|n| target(section, n))
            .collect();
        read_entry(&next, rules.get(source).ok_or_else(conflict)?)?;
        if dest >= rules.len() {
            return Err(invalid());
        }
        // Keep non-rule nodes, comments and separators in their original slots.
        let slots: Vec<_> = rules.iter().map(|n| n.span()).collect();
        let mut texts: Vec<_> = slots
            .iter()
            .map(|slot| next[slot.clone()].to_owned())
            .collect();
        let moving = texts.remove(source);
        texts.insert(dest, moving);
        for (slot, text) in slots.into_iter().zip(texts).rev() {
            next.replace_range(slot, &text);
        }
        return Ok(next);
    }
    update_entry(s, section, patch)
}
pub(super) fn update_entry(s: &str, section: &str, patch: &Value) -> Result<String> {
    let root = parse_root(s, section == "autostart")?;
    let index = patch["index"]
        .as_i64()
        .filter(|&n| n >= -1)
        .ok_or_else(invalid)?;
    let nodes = root
        .children
        .iter()
        .filter(|n| target(section, n))
        .collect::<Vec<_>>();
    let mut next = s.to_owned();
    let mut span = s.len()..s.len();
    let mut value = match section {
        "workspaces" => json!({"name":"","output":""}),
        "rules" => read_entry("window-rule {}", &parse("window-rule {}")?.children[0])?,
        "autostart" => {
            json!({"command":"","enabled":true,"shell":true,"workspace":"","delay":0,"app_id":"","network":false})
        }
        _ => return Err(invalid()),
    };
    let mut original = "";
    if index != -1 {
        let n = nodes.get(index as usize).ok_or_else(conflict)?;
        value = read_entry(s, n)?;
        original = &s[n.span()];
        span = n.span();
        if let Some(skip) = n.disabled {
            span.start = skip;
        }
    }
    let fields = patch.as_object().ok_or_else(invalid)?;
    if fields.len() < 2 {
        return Err(invalid());
    }
    if fields.contains_key("delete") {
        if index == -1 || patch["delete"] != true || fields.len() != 2 {
            return Err(invalid());
        }
        options::remove(&mut next, span);
        return Ok(next);
    }
    for (key, v) in fields {
        if key == "index" {
            continue;
        }
        if value.get(key).is_none() {
            return Err(invalid());
        }
        value[key] = v.clone();
    }
    let rendered = match section {
        "workspaces" => {
            for (i, n) in nodes.iter().enumerate() {
                if i as i64 != index
                    && string(arg(s, n)?)?.to_lowercase() == text(&value["name"])?.to_lowercase()
                {
                    return Err(Error::new("duplicate", "Имя рабочего стола уже занято."));
                }
            }
            workspace(original, &value)?
        }
        "rules" => rule(original, &value, patch)?,
        "autostart" => startup(&value)?,
        _ => return Err(invalid()),
    };
    if index == -1 {
        next.push_str(&format!("\n{rendered}\n"));
    } else if rendered != original || section == "autostart" {
        next.replace_range(span, &rendered);
    }
    Ok(next)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn geometry_round_trip_with_partial_patch_and_reset() {
        let patch = json!({"index":-1,"app":"^app$", "output":"DP-3", "width":960,"height":720,
            "x":12,"y":12,"anchor":"bottom-right","fullscreen":false,"floating":true});
        let first = update("", "rules", &patch).unwrap();
        let values = read(&first, "rules").unwrap();
        for (key, expected) in patch.as_object().unwrap() {
            if key != "index" {
                assert_eq!(values[0][key], *expected);
            }
        }
        let next = update(&first, "rules", &json!({"index":0,"x":-6,"height":480})).unwrap();
        assert_eq!(
            next,
            first
                .replace("x=12", "x=-6")
                .replace("fixed 720", "fixed 480")
        );
        let cleared = update(
            &next,
            "rules",
            &json!({"index":0,"x":null,"y":null,"width":null,
            "height":null,"output":"","fullscreen":null}),
        )
        .unwrap();
        assert!(!cleared.contains("default-"));
        assert!(!cleared.contains("open-on-output"));
        assert!(!cleared.contains("open-fullscreen"));
        assert!(cleared.contains("open-floating true"));
        assert_eq!(read(&cleared, "rules").unwrap()[0]["anchor"], "top-left");
    }

    #[test]
    fn geometry_does_not_discard_comments_or_unsupported_sizes() {
        let source =
            "window-rule { default-column-width { /* note */ fixed 850; }; open-focused false; }";
        assert!(update(source, "rules", &json!({"index":0,"width":null})).is_err());
        let next = update(source, "rules", &json!({"index":0,"width":680})).unwrap();
        assert_eq!(next, source.replace("850", "680"));
        for size in ["proportion 0.6;", ""] {
            let rule = source.replace("fixed 850;", size);
            assert_eq!(read(&rule, "rules").unwrap()[0]["readonly"], true);
            assert!(update(&rule, "rules", &json!({"index":0,"width":640})).is_err());
        }
        for patch in [
            json!({"width":0}),
            json!({"height":65536}),
            json!({"width":123.5}),
            json!({"x":3}),
            json!({"x":3,"y":-65536}),
            json!({"x":1,"y":1,"anchor":"invalid"}),
            json!({"fullscreen":"yes"}),
        ] {
            let mut patch = patch;
            patch["index"] = json!(0);
            assert!(update(source, "rules", &patch).is_err());
        }
    }

    #[test]
    fn reordering_uses_final_index_and_keeps_unrelated_nodes() {
        let a = "window-rule { open-floating true; }";
        let b = "window-rule { match title=\"A\"; match title=\"B\"; open-focused false; }";
        let c = "window-rule { opacity 0.87; }";
        let render =
            |one, two, three| format!("{one}\n// keep\nworkspace \"dev\"\n{two}; {three}\n");
        let source = render(a, b, c);
        let moved = update(&source, "rules", &json!({"index":0,"move_to":2})).unwrap();
        assert_eq!(moved, render(b, c, a));
        assert_eq!(
            update(
                &moved,
                "rules",
                &json!({"index":2,"move_to":0,"floating":false})
            )
            .unwrap(),
            source.replace("true", "false")
        );
        for invalid in [
            json!({"index":-1,"move_to":0}),
            json!({"index":1,"move_to":0}),
            json!({"index":0,"move_to":3}),
            json!({"index":0,"move_to":1,"delete":true}),
        ] {
            assert!(update(&source, "rules", &invalid).is_err());
        }
    }
}
