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
            let mut item =
                json!({"app":"","title":"","workspace":child_string(s,n,"open-on-workspace")?});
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
const FIELDS: &[(&str, &str)] = &[
    ("radius", "geometry-corner-radius"),
    ("clip", "clip-to-geometry"),
    ("opacity", "opacity"),
    ("floating", "open-floating"),
    ("maximized", "open-maximized"),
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
    if patch.get("workspace").is_some() {
        let workspace = text(&value["workspace"])?;
        next = options::set(
            &next,
            "window-rule.open-on-workspace",
            (!workspace.is_empty()).then(|| json!(workspace).to_string()),
        )?;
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

pub(super) fn update(s: &str, section: &str, patch: &Value) -> Result<String> {
    if section == "workspaces" {
        return super::workspace_order::update(s, patch);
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
