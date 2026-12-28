//! Preserve individual match/exclude nodes when only effects change.
use super::{Node, Result, Value, invalid, json, options, parse, unsupported};
use serde::{Deserialize, Serialize};

#[derive(Default, Deserialize, Serialize, PartialEq)]
#[serde(default, deny_unknown_fields)]
struct Condition {
    app: String,
    title: String,
}

impl Condition {
    fn read(s: &str, node: &Node) -> Result<Self> {
        let (pairs, remainder) = node.args.as_chunks::<2>();
        if node.block.is_some() || pairs.is_empty() || !remainder.is_empty() {
            return Err(unsupported());
        }
        let mut row = Self::default();
        for pair in pairs {
            let field = match &s[pair[0].clone()] {
                "app-id=" => &mut row.app,
                "title=" => &mut row.title,
                _ => return Err(unsupported()),
            };
            if !field.is_empty() {
                return Err(unsupported());
            }
            *field = serde_json::from_str(&s[pair[1].clone()]).map_err(|_| unsupported())?;
            if field.is_empty() {
                return Err(unsupported());
            }
        }
        Ok(row)
    }

    fn render(&self, name: &str) -> Result<String> {
        if self.app.is_empty() && self.title.is_empty() {
            return Err(invalid());
        }
        let mut line = name.to_string();
        for (field, pattern) in [("app-id", &self.app), ("title", &self.title)] {
            if pattern.len() > 4096 || pattern.chars().any(char::is_control) {
                return Err(invalid());
            }
            if !pattern.is_empty() {
                line.push_str(&format!(" {field}={}", json!(pattern)));
            }
        }
        Ok(line)
    }
}

pub(super) fn read(s: &str, rule: &Node, item: &mut Value) -> Result<()> {
    for (name, key) in [("match", "matches"), ("exclude", "excludes")] {
        let rows = rule
            .children
            .iter()
            .filter(|n| n.name == name)
            .map(|n| Condition::read(s, n))
            .collect::<Result<Vec<_>>>()?;
        if name == "match"
            && let Some(first) = rows.first()
        {
            item["app"] = json!(first.app);
            item["title"] = json!(first.title);
        }
        item[key] = json!(rows);
    }
    Ok(())
}

pub(super) fn update(mut s: String, value: &Value, patch: &Value) -> Result<String> {
    let legacy = patch.get("app").is_some() || patch.get("title").is_some();
    for (name, key) in [("match", "matches"), ("exclude", "excludes")] {
        let rows: Vec<Condition> = if legacy && name == "match" {
            if patch.get("matches").is_some()
                || value["matches"].as_array().is_none_or(|a| a.len() > 1)
            {
                return Err(invalid());
            }
            let row = Condition {
                app: value["app"].as_str().ok_or_else(invalid)?.into(),
                title: value["title"].as_str().ok_or_else(invalid)?.into(),
            };
            if row == Condition::default() {
                vec![]
            } else {
                vec![row]
            }
        } else if let Some(data) = patch.get(key) {
            if !data.is_array() {
                return Err(invalid());
            }
            serde_json::from_value(data.clone()).map_err(|_| invalid())?
        } else {
            continue;
        };
        let tree = parse(&s)?;
        let rule = &tree.children[0];
        let nodes = rule
            .children
            .iter()
            .filter(|n| n.name == name)
            .collect::<Vec<_>>();
        let mut next = s.clone();
        for (i, node) in nodes.iter().enumerate().rev() {
            if Some(&Condition::read(&s, node)?) == rows.get(i) {
                continue;
            }
            if s[node.span()].contains("/*") {
                return Err(unsupported());
            }
            if let Some(row) = rows.get(i) {
                next.replace_range(node.span(), &row.render(name)?);
            } else {
                options::remove(&mut next, node.span());
            }
        }
        if rows.len() > nodes.len() {
            let end = parse(&next)?.children[0].body()?.end;
            let mut lines = String::new();
            for row in &rows[nodes.len()..] {
                lines.push_str(&format!("\n    {}", row.render(name)?));
            }
            next.insert_str(end, &format!("{lines}\n"));
        }
        s = next;
    }
    Ok(s)
}
