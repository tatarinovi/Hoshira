//! Workspace presentation is stored with its declaration, never in a second profile.
use super::{Node, Result, Value, conflict, invalid, json, options, parse, unsupported};
use std::ops::Range;

const FOCUS: &str = r#"spawn-at-startup /*hoshira:focus*/ "niri" "msg" "action" "focus-workspace" "--skip-animation" "#;
const ICONS: &[&str] = &[
    "workspace",
    "home",
    "code",
    "browser",
    "chat",
    "music",
    "game",
    "folder",
    "command",
    "palette",
];

fn focus(s: &str) -> Result<Option<(Range<usize>, String)>> {
    let mut found = None;
    for node in parse(s)?.children {
        if node.name == "spawn-at-startup"
            && let Some(arg) = s[node.span()].strip_prefix(FOCUS)
        {
            if found.is_some() {
                return Err(unsupported());
            }
            found = Some((
                node.span(),
                serde_json::from_str(arg).map_err(|_| unsupported())?,
            ));
        }
    }
    Ok(found)
}

fn icon(s: &str, n: &Node) -> Option<(&'static str, Range<usize>)> {
    let start = n.token.end;
    let rest = s[start..n.args.first()?.start].strip_prefix(" /*hoshira:")?;
    let (key, _) = rest.split_once("*/")?;
    let name = *ICONS.iter().find(|k| **k == key)?;
    Some((name, start..start + " /*hoshira:*/".len() + key.len()))
}

pub(super) fn describe(s: &str, entries: &mut [Value]) -> Result<()> {
    let root = parse(s)?;
    let focused = focus(s)?;
    for (row, n) in entries
        .iter_mut()
        .zip(root.children.iter().filter(|n| n.name == "workspace"))
    {
        row["icon"] = json!(icon(s, n).map_or("workspace", |i| i.0));
        row["startup"] = json!(
            focused
                .as_ref()
                .is_some_and(|(_, name)| row["name"] == *name)
        );
    }
    Ok(())
}

pub(super) fn update(s: &str, patch: &Value) -> Result<String> {
    let mut basic = patch.as_object().cloned().ok_or_else(invalid)?;
    let index = patch["index"]
        .as_i64()
        .filter(|&v| v >= -1)
        .ok_or_else(invalid)?;
    let dest = basic.remove("move_to");
    let glyph = basic.remove("icon");
    let startup = basic.remove("startup");
    let delete = patch["delete"] == true;
    if (delete && basic.len() != patch.as_object().unwrap().len()) || (index < 0 && dest.is_some())
    {
        return Err(invalid());
    }
    let old = super::entries::read(s, "workspaces")?;
    let rows = old.as_array().ok_or_else(invalid)?;
    let i = if index < 0 {
        rows.len()
    } else {
        index as usize
    };
    let was_start = if index < 0 {
        false
    } else {
        let row = rows.get(i).ok_or_else(conflict)?;
        if row["readonly"] == true {
            return Err(unsupported());
        }
        row["startup"] == true
    };
    let mut next = if basic.len() > 1 {
        super::entries::update_entry(s, "workspaces", &Value::Object(basic))?
    } else if index >= 0 && (dest.is_some() || glyph.is_some() || startup.is_some()) {
        s.to_owned()
    } else {
        return Err(invalid());
    };
    let wants_start = match startup {
        None => was_start && !delete,
        Some(v) => v.as_bool().ok_or_else(invalid)?,
    };
    if !delete {
        let root = parse(&next)?;
        let nodes: Vec<_> = root
            .children
            .iter()
            .filter(|n| n.name == "workspace")
            .collect();
        let node = nodes.get(i).ok_or_else(conflict)?;
        let mut item = next[node.span()].to_owned();
        if let Some(value) = glyph {
            let key = value
                .as_str()
                .filter(|v| ICONS.contains(v))
                .ok_or_else(invalid)?;
            let pos = node.token.end;
            let end = icon(&next, node).map_or(pos, |v| v.1.end);
            let tag = if key == "workspace" {
                String::new()
            } else {
                format!(" /*hoshira:{key}*/")
            };
            item.replace_range(pos - node.token.start..end - node.token.start, &tag);
        }
        let to = match dest {
            Some(v) => v
                .as_u64()
                .and_then(|v| usize::try_from(v).ok())
                .filter(|&v| v < nodes.len())
                .ok_or_else(invalid)?,
            None => i,
        };
        let mut slots: Vec<_> = nodes.iter().map(|n| n.span()).collect();
        let mut items: Vec<_> = slots
            .iter()
            .map(|span| next[span.clone()].to_owned())
            .collect();
        items.remove(i);
        items.insert(to, item);
        for (span, body) in slots.drain(..).zip(items).rev() {
            next.replace_range(span, &body);
        }
    }
    if was_start || wants_start {
        let desired = if wants_start {
            let name = patch.get("name").unwrap_or(&old[i]["name"]);
            if name
                .as_str()
                .is_none_or(|s| s.parse::<u64>().is_ok() || s.starts_with('-'))
            {
                return Err(super::Error::new(
                    "invalid_value",
                    "Для стартового стола укажите имя, не начинающееся с дефиса и не состоящее только из цифр.",
                ));
            }
            Some(format!("{FOCUS}{name}"))
        } else {
            None
        };
        match (focus(&next)?, desired) {
            (Some((span, _)), Some(line)) => next.replace_range(span, &line),
            (Some((span, _)), None) => options::remove(&mut next, span),
            (None, Some(line)) => next.push_str(&format!("\n{line}\n")),
            _ => {}
        }
    }
    Ok(next)
}

#[test]
fn desktop_order_and_focus_follow_names() {
    let s = "workspace \"A\"\n// keep\nworkspace \"B\" { open-on-output \"DP-1\"; }\nspawn-at-startup \"kitty\"\n";
    let x = update(
        s,
        &json!({"index":1,"move_to":0,"icon":"code","startup":true}),
    )
    .unwrap();
    let rows = super::entries::read(&x, "workspaces").unwrap();
    assert_eq!(
        rows[0],
        json!({"name":"B","output":"DP-1","icon":"code","startup":true})
    );
    let y = update(&x, &json!({"index":0,"name":"Код","output":"DP-2"})).unwrap();
    assert!(y.contains(&format!("{FOCUS}\"Код\"")));
    assert!(y.contains("// keep") && y.contains("spawn-at-startup \"kitty\""));
    let z = update(&y, &json!({"index":1,"startup":true})).unwrap();
    assert_eq!(z.matches(FOCUS).count(), 1);
    assert!(
        !update(&z, &json!({"index":1,"delete":true}))
            .unwrap()
            .contains(FOCUS)
    );
    assert!(update(s, &json!({"index":0,"move_to":2})).is_err());
    assert!(update(s, &json!({"index":0,"icon":"*/"})).is_err());
}
