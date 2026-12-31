//! File-preserving edits for Hoshira's split Niri preset.
mod conditions;
pub(crate) mod effects;
mod entries;
pub(crate) mod nodes;
mod options;
pub(crate) mod startup;
mod workspace_order;
use crate::config::{Error, Result, absolute};
use nodes::{Node, parse};
use serde_json::{Value, json};
use std::{
    collections::BTreeMap,
    fs::{self, File, OpenOptions},
    hash::{DefaultHasher, Hash, Hasher},
    io::Write,
    os::unix::fs::{DirBuilderExt, OpenOptionsExt},
    path::{Path, PathBuf},
    process::Command,
};

const AUTOSTART: &str = "cfg/autostart.kdl";
const BINDS: &str = "cfg/keybinds.kdl";
const LAYOUT: &str = "cfg/layout.kdl";
const RULES: &str = "cfg/window-rules.kdl";
const CONFIG: &str = "config.kdl";

fn unsupported() -> Error {
    Error::new(
        "unsupported_preset",
        "Ожидается однозначный блок KDL в структуре config.kdl и cfg/*.kdl. Изменения не внесены.",
    )
}
fn invalid() -> Error {
    Error::new(
        "invalid_value",
        "Проверьте параметры, формат и допустимые значения.",
    )
}
fn conflict() -> Error {
    Error::new(
        "conflict",
        "Файл изменился. Обновите страницу и повторите изменение.",
    )
}
fn read_error(error: std::io::Error) -> Error {
    use std::io::ErrorKind;
    let message = match error.kind() {
        ErrorKind::NotFound => {
            "Не найден файл настроек Niri. Проверьте конфигурацию и нажмите «Обновить»."
        }
        ErrorKind::PermissionDenied => "Нет доступа к настройкам Niri. Проверьте права на чтение.",
        _ => return error.into(),
    };
    eprintln!("Niri: {error}");
    Error::new("io", message)
}
fn read(path: &Path) -> Result<String> {
    let meta = path.symlink_metadata().map_err(read_error)?;
    if !meta.is_file() || meta.len() > 2_000_000 {
        return Err(unsupported());
    }
    fs::read_to_string(path).map_err(read_error)
}
pub(crate) fn snapshot(root: &Path, file: &str) -> Result<BTreeMap<String, String>> {
    if !root
        .join("cfg")
        .symlink_metadata()
        .map_err(read_error)?
        .is_dir()
    {
        return Err(unsupported());
    }
    let config = read(&root.join(CONFIG))?;
    let mut files = BTreeMap::new();
    for inc in parse(&config)?
        .children
        .iter()
        .filter(|node| node.name == "include")
    {
        let [arg] = inc.args.as_slice() else {
            return Err(unsupported());
        };
        let path = config[arg.clone()].trim_matches('"');
        if path == "~/.local/lib/hoshira/hoshira-switcher.kdl" {
            // Permit only our own installed, unmodified optional Alt+Tab include.
            let dir = absolute("HOME").ok_or_else(unsupported)?;
            if read(&dir.join(&path[2..]))?
                != include_str!("../integrations/switcher/hoshira-switcher.kdl")
            {
                return Err(unsupported());
            }
            continue;
        }
        let Some(name) = path.strip_prefix("cfg/") else {
            return Err(unsupported());
        };
        if name.contains('/') || !name.ends_with(".kdl") || path.contains('\\') || files.len() >= 64
        {
            return Err(unsupported());
        }
        let data = read(&root.join(path))?;
        if parse(&data)?.children.iter().any(|n| n.name == "include")
            || files.insert(path.into(), data).is_some()
        {
            return Err(unsupported());
        }
    }
    if file != CONFIG && !files.contains_key(file) {
        return Err(unsupported());
    }
    files.insert(CONFIG.into(), config);
    Ok(files)
}

struct Stage(PathBuf);
impl Drop for Stage {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

pub(crate) fn validate(root: &Path, file: &str, text: &str) -> Result<()> {
    let mut files = snapshot(root, file)?;
    files.insert(file.into(), text.into());
    validate_files(root, files)
}

fn validate_files(root: &Path, files: BTreeMap<String, String>) -> Result<()> {
    let path = root.join(format!(".hoshira-validate-{}", std::process::id()));
    fs::DirBuilder::new().mode(0o700).create(&path)?;
    let stage = Stage(path);
    fs::create_dir(stage.0.join("cfg"))?;
    for (name, data) in files {
        fs::write(stage.0.join(name), data)?;
    }
    let result = Command::new("niri")
        .args(["validate", "-c"])
        .arg(stage.0.join(CONFIG))
        .env("NO_COLOR", "1")
        .output()?;
    if !result.status.success() {
        let details = String::from_utf8_lossy(&result.stderr);
        return Err(Error::new(
            "validation",
            format!(
                "Niri отклонил изменения. {}",
                details.chars().take(500).collect::<String>()
            ),
        ));
    }
    Ok(())
}
pub(crate) fn write_atomic(path: &Path, data: &str) -> Result<()> {
    let parent = path.parent().ok_or_else(unsupported)?;
    let temp = parent.join(format!(".hoshira-write-{}", std::process::id()));
    let mut f = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(&temp)?;
    let result = (|| -> Result<()> {
        f.write_all(data.as_bytes())?;
        f.sync_all()?;
        fs::rename(&temp, path)?;
        File::open(parent)?.sync_all()?;
        Ok(())
    })();
    if result.is_err() {
        let _ = fs::remove_file(temp);
    }
    result
}
fn revision(data: &str) -> String {
    let mut h = DefaultHasher::new();
    data.hash(&mut h);
    format!("{:016x}", h.finish())
}

fn section<'a, 'b>(tree: &'b Node<'a>, name: &str) -> Result<&'b Node<'a>> {
    let node = tree.single(name)?.ok_or_else(unsupported)?;
    node.body()?;
    Ok(node)
}
fn bindings(text: &str) -> Result<Value> {
    let tree = parse(text)?;
    let binds = section(&tree, "binds")?;
    let items = binds
        .children
        .iter()
        .map(|n| {
            let [action] = n.children.as_slice() else {
                return Err(unsupported());
            };
            Ok(json!({"key":n.name, "action":&text[action.span()],
            "options":text[n.token.end..n.body()?.start-1].trim()}))
        })
        .collect::<Result<Vec<_>>>()?;
    Ok(json!(items))
}
fn all_bindings(text: &str, config: &str, modifier: &str) -> Result<Value> {
    let mut entries = bindings(text)?;
    let switcher = parse(config)?.children.iter().any(|node| {
        node.name == "include"
            && node.args.first().is_some_and(|arg| {
                config[arg.clone()].trim_matches('"') == "~/.local/lib/hoshira/hoshira-switcher.kdl"
            })
    });
    if switcher {
        let items = entries.as_array_mut().ok_or_else(unsupported)?;
        for mut row in bindings(include_str!(
            "../integrations/switcher/hoshira-switcher.kdl"
        ))?
        .as_array()
        .ok_or_else(unsupported)?
        .iter()
        .cloned()
        {
            let key = chord_id(row["key"].as_str().ok_or_else(unsupported)?, modifier);
            if items
                .iter()
                .any(|item| chord_id(item["key"].as_str().unwrap_or_default(), modifier) == key)
            {
                return Err(Error::new(
                    "duplicate",
                    "Сочетание занято переключателем окон Hoshira.",
                ));
            }
            row["readonly"] = json!(true);
            items.push(row);
        }
    }
    Ok(entries)
}
fn mod_key(files: &BTreeMap<String, String>) -> Result<String> {
    let Some(s) = files.get("cfg/input.kdl") else {
        return Ok("Super".into());
    };
    let tree = parse(s)?;
    if let Some(input) = tree.single("input")?
        && let Some(n) = input.single("mod-key")?
    {
        let [a] = n.args.as_slice() else {
            return Err(unsupported());
        };
        return Ok(s[a.clone()].trim_matches('"').to_owned());
    }
    Ok("Super".into())
}
fn chord_id(s: &str, modifier: &str) -> String {
    let mut keys = s
        .split('+')
        .map(|word| match word.to_ascii_lowercase().as_str() {
            "mod" => modifier.to_ascii_lowercase(),
            "iso_level3_shift" => "mod5".to_string(),
            "control" => "ctrl".to_owned(),
            "win" | "super" => "super".to_owned(),
            _ => word.to_ascii_lowercase(),
        })
        .collect::<Vec<_>>();
    let key = keys.pop().unwrap_or_default();
    keys.sort();
    keys.push(key);
    keys.join("+")
}
fn shortcut_with_mod(text: &str, patch: &Value, modifier: &str) -> Result<String> {
    let tree = parse(text)?;
    let binds = section(&tree, "binds")?;
    let fields = patch.as_object().ok_or_else(invalid)?;
    if fields
        .keys()
        .any(|key| !matches!(key.as_str(), "old" | "delete" | "key" | "action"))
    {
        return Err(invalid());
    }
    let old = patch["old"].as_str().ok_or_else(invalid)?;
    let existing = if old.is_empty() {
        None
    } else {
        Some(binds.single(old)?.ok_or_else(conflict)?)
    };
    let mut next = text.to_owned();
    if fields.contains_key("delete") {
        if patch["delete"] != true || fields.len() != 2 {
            return Err(invalid());
        }
        let mut span = existing.ok_or_else(invalid)?.span();
        if text[span.end..].starts_with(';') {
            span.end += 1;
        }
        next.replace_range(span, "");
        return Ok(next);
    }
    let key = patch["key"].as_str().ok_or_else(invalid)?;
    if key.is_empty()
        || key.len() > 128
        || !key
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || b"+_-".contains(&c))
    {
        return Err(invalid());
    }
    if binds
        .children
        .iter()
        .any(|node| node.name != old && chord_id(node.name, modifier) == chord_id(key, modifier))
    {
        return Err(Error::new(
            "duplicate",
            "Это сочетание клавиш уже используется.",
        ));
    }
    let action = patch["action"]
        .as_str()
        .map(str::trim)
        .filter(|a| !a.is_empty())
        .ok_or_else(invalid)?;
    if action.len() > 8192 || action.contains(['\n', '\r']) {
        return Err(invalid());
    }
    let parsed = parse(action)?;
    let [single] = parsed.children.as_slice() else {
        return Err(invalid());
    };
    if single.span() != (0..action.len()) || single.block.is_some() {
        return Err(invalid());
    }
    if let Some(node) = existing {
        let [before] = node.children.as_slice() else {
            return Err(unsupported());
        };
        if &text[before.span()] != action {
            next.replace_range(before.span(), action);
        }
        if node.name != key {
            next.replace_range(node.token.clone(), key);
        }
    } else {
        let options = if matches!(single.name, "spawn" | "spawn-sh") {
            " repeat=false"
        } else {
            ""
        };
        next.insert_str(
            binds.body()?.end,
            &format!("\n    {key}{options} {{ {action}; }}\n"),
        );
    }
    Ok(next)
}
pub(crate) fn root() -> Result<PathBuf> {
    if std::env::var_os("NIRI_CONFIG").is_some() {
        let path = absolute("NIRI_CONFIG").ok_or_else(unsupported)?;
        if path.file_name() != Some(std::ffi::OsStr::new(CONFIG)) {
            return Err(unsupported());
        }
        return Ok(path.parent().ok_or_else(unsupported)?.to_owned());
    }
    let base = absolute("XDG_CONFIG_HOME")
        .or_else(|| absolute("HOME").map(|h| h.join(".config")))
        .ok_or_else(unsupported)?;
    Ok(base.join("niri"))
}

pub(crate) fn commit(root: &Path, file: &str, old: &str, new: &str) -> Result<()> {
    let dir = File::open(root)?;
    dir.try_lock()
        .map_err(|_| Error::new("busy", "Другая запись Niri ещё не закончена."))?;
    commit_locked(root, file, old, new)
}

// Named desks can be referenced by an inline or included rule, or by an
// older Hoshira launcher binding. Check under the same lock as the write.
fn check_placement(files: &BTreeMap<String, String>, file: &str, new: &str) -> Result<()> {
    if !matches!(file, CONFIG | RULES | BINDS) {
        return Ok(());
    }
    let missing = |updated: bool| -> Result<BTreeMap<(String, &'static str), usize>> {
        let data = |name: &str| {
            if updated && name == file {
                new
            } else {
                files.get(name).map_or("", String::as_str)
            }
        };
        let config = data(CONFIG);
        let root = parse(config)?;
        let names = root
            .children
            .iter()
            .filter(|n| n.name == "workspace")
            .filter_map(|n| n.args.first())
            .filter_map(|a| serde_json::from_str::<String>(&config[a.clone()]).ok())
            .collect::<std::collections::HashSet<_>>();
        let mut counts = BTreeMap::new();
        let mut record = |raw: &str, section: &'static str| {
            if let Ok(name) = serde_json::from_str::<String>(raw)
                && !names.contains(&name)
            {
                *counts.entry((name, section)).or_default() += 1;
            }
        };
        for text in [config, data(RULES)] {
            for rule in parse(text)?
                .children
                .iter()
                .filter(|n| n.name == "window-rule")
            {
                for action in rule
                    .children
                    .iter()
                    .filter(|n| n.name == "open-on-workspace")
                {
                    if let Some(arg) = action.args.first() {
                        record(&text[arg.clone()], "Правила окон");
                    }
                }
            }
        }
        let keys = data(BINDS);
        for binds in parse(keys)?.children.iter().filter(|n| n.name == "binds") {
            for action in binds.children.iter().flat_map(|b| &b.children) {
                if action.name == "spawn"
                    && action
                        .args
                        .get(1)
                        .is_some_and(|a| &keys[a.clone()] == r#""open-app""#)
                {
                    for args in action.args.windows(2) {
                        if &keys[args[0].clone()] == r#""--workspace""# {
                            record(&keys[args[1].clone()], "Горячие клавиши");
                        }
                    }
                }
            }
        }
        Ok(counts)
    };
    let before = missing(false)?;
    for (key, count) in missing(true)? {
        if count > before.get(&key).copied().unwrap_or_default() {
            return Err(Error::new(
                "workspace",
                format!(
                    "Стол «{}» отсутствует или ещё используется. Проверьте раздел «{}».",
                    key.0, key.1
                ),
            ));
        }
    }
    Ok(())
}

pub(crate) fn commit_locked(root: &Path, file: &str, old: &str, new: &str) -> Result<()> {
    let initial = snapshot(root, file)?;
    if initial[file] != old {
        return Err(conflict());
    }
    if old == new {
        return Ok(());
    }
    check_placement(&initial, file, new)?;
    if matches!(file, CONFIG | AUTOSTART)
        && let Some(startup) = initial.get(AUTOSTART)
    {
        let config = &initial[CONFIG];
        let before = startup::orphans(config, startup)?;
        let after = if file == CONFIG {
            startup::orphans(new, startup)?
        } else {
            startup::orphans(config, new)?
        };
        // Stale external edits must remain repairable one row at a time.
        if after
            .iter()
            .any(|(name, count)| *count > before.get(name).copied().unwrap_or_default())
        {
            return Err(Error::new(
                "workspace",
                if file == CONFIG {
                    "Сначала снимите старое назначение стола в разделе «Автозапуск»."
                } else {
                    "Рабочий стол не найден. Обновите список рабочих столов."
                },
            ));
        }
    }
    validate(root, file, new)?;
    if snapshot(root, file)? != initial {
        return Err(conflict());
    }
    let path = root.join(file);
    write_atomic(&path.with_extension("kdl.hoshira-backup"), old)?;
    if read(&path)? != old {
        return Err(conflict());
    }
    write_atomic(&path, new)
}

// A zero-width border still has a separate enabled state in the compositor.
const FIELDS: [(&str, &str, &str, i32); 8] = [
    ("gaps", "", "gaps", 16),
    ("focus", "focus-ring", "", 1),
    ("focus_width", "focus-ring", "width", 4),
    ("border", "border", "", 0),
    ("border_width", "border", "width", 4),
    ("shadow", "shadow", "", 0),
    ("softness", "shadow", "softness", 30),
    ("spread", "shadow", "spread", 5),
];

fn value_node<'a, 'b>(group: &'b Node<'a>, field: &str) -> Result<Option<&'b Node<'a>>> {
    if !field.is_empty() {
        return group.single(field);
    }
    match (group.single("on")?, group.single("off")?) {
        (Some(_), Some(_)) => Err(unsupported()),
        (on, off) => Ok(on.or(off)),
    }
}
fn geometry(text: &str) -> Result<Value> {
    let tree = parse(text)?;
    let layout = section(&tree, "layout")?;
    let mut result = options::read(text, false)?;
    for (name, group, field, default) in FIELDS {
        let parent = if group.is_empty() {
            Some(layout)
        } else {
            layout.single(group)?
        };
        let node = match parent {
            Some(p) => value_node(p, field)?,
            None => None,
        };
        result[name] = if field.is_empty() {
            json!(node.map_or(default != 0, |n| n.name == "on"))
        } else if let Some(n) = node {
            let [arg] = n.args.as_slice() else {
                return Err(unsupported());
            };
            let number = text[arg.clone()]
                .parse::<f64>()
                .map_err(|_| unsupported())?;
            if !number.is_finite() {
                return Err(unsupported());
            }
            json!(number)
        } else {
            json!(default)
        };
    }
    Ok(result)
}
fn update_geometry(text: &str, patch: &Value) -> Result<String> {
    let mut next = text.to_owned();
    for (name, value) in patch.as_object().ok_or_else(invalid)? {
        let Some(&(_, group, field, _)) = FIELDS.iter().find(|f| f.0 == name) else {
            next = options::update(next, &json!({(name):value}), false)?;
            continue;
        };
        let replacement = if field.is_empty() {
            if value.as_bool().ok_or_else(invalid)? {
                "on".to_string()
            } else {
                "off".to_string()
            }
        } else {
            let v = value.as_f64().ok_or_else(invalid)?;
            let min = if field == "spread" { -128.0 } else { 0.0 };
            if !(min..=256.0).contains(&v) {
                return Err(invalid());
            }
            v.to_string()
        };
        let tree = parse(&next)?;
        let layout = section(&tree, "layout")?;
        let statement = if field.is_empty() {
            replacement.clone()
        } else {
            format!("{field} {replacement}")
        };
        let parent = if group.is_empty() {
            Some(layout)
        } else {
            layout.single(group)?
        };
        if let Some(parent) = parent {
            if let Some(node) = value_node(parent, field)? {
                let target = if field.is_empty() {
                    node.token.clone()
                } else {
                    let [arg] = node.args.as_slice() else {
                        return Err(unsupported());
                    };
                    arg.clone()
                };
                next.replace_range(target, &replacement);
            } else {
                let indent = if group.is_empty() { "    " } else { "        " };
                next.insert_str(parent.body()?.start, &format!("\n{indent}{statement};"));
            }
        } else {
            next.insert_str(
                layout.body()?.start,
                &format!("\n    {group} {{\n        {statement};\n    }};"),
            );
        }
    }
    Ok(next)
}

fn rules_file(files: &BTreeMap<String, String>) -> Result<&'static str> {
    if !files.contains_key(RULES) {
        return Ok(CONFIG);
    }
    if parse(&files[CONFIG])?
        .children
        .iter()
        .any(|n| n.name == "window-rule")
    {
        return Err(Error::new(
            "unsupported",
            "Соберите пользовательские правила окон в cfg/window-rules.kdl.",
        ));
    }
    Ok(RULES)
}

fn split_rules(config: &str) -> Result<(String, String)> {
    let tree = parse(config)?;
    let mut next = config.to_owned();
    let mut rules = String::new();
    let mut spans = Vec::new();
    for node in tree.children {
        // Moving a rule across an include could change precedence.
        if node.name == "include" && !spans.is_empty() {
            return Err(unsupported());
        }
        if node.name == "window-rule" {
            let mut span = node.span();
            rules.push_str(&config[span.clone()]);
            rules.push('\n');
            if config[span.end..].starts_with('\n') {
                span.end += 1;
            }
            spans.push(span);
        }
    }
    let include = format!("include \"{RULES}\"\n");
    if spans.is_empty() {
        next.push('\n');
        next.push_str(&include);
    }
    for (i, span) in spans.into_iter().enumerate().rev() {
        next.replace_range(span, if i == 0 { &include } else { "" });
    }
    Ok((next, rules))
}

fn migrate_rules(root: &Path) -> Result<Value> {
    let dir = File::open(root)?;
    dir.try_lock()
        .map_err(|_| Error::new("busy", "Другая запись Niri ещё не закончена."))?;
    let initial = snapshot(root, CONFIG)?;
    if rules_file(&initial)? == RULES {
        return Ok(json!({"ok":true,"v":1,"changed":false,"file":RULES}));
    }
    let old = &initial[CONFIG];
    let (next, rules) = split_rules(old)?;
    let mut staged = initial.clone();
    staged.insert(CONFIG.into(), next.clone());
    staged.insert(RULES.into(), rules.clone());
    validate_files(root, staged)?;
    if snapshot(root, CONFIG)? != initial {
        return Err(conflict());
    }
    // Publish the include last. Never replace a detached rules file.
    let mut file = OpenOptions::new()
        .create_new(true)
        .write(true)
        .mode(0o600)
        .open(root.join(RULES))?;
    file.write_all(rules.as_bytes())?;
    file.sync_all()?;
    File::open(root.join("cfg"))?.sync_all()?;
    write_atomic(&root.join("config.kdl.hoshira-backup"), old)?;
    if snapshot(root, CONFIG)? != initial || read(&root.join(RULES))? != rules {
        return Err(conflict());
    }
    write_atomic(&root.join(CONFIG), &next)?;
    Ok(json!({"ok":true,"v":1,"changed":true,"file":RULES}))
}

pub fn run(args: &[&str]) -> Result<Value> {
    let root = root()?;
    let Some(&section) = args.first() else {
        return Err(invalid());
    };
    if args == ["migrate-rules"] {
        return migrate_rules(&root);
    }
    let file = match section {
        "shortcuts" => BINDS,
        "geometry" => LAYOUT,
        "input" => "cfg/input.kdl",
        "autostart" => AUTOSTART,
        "workspaces" | "rules" => CONFIG,
        _ => {
            return Err(Error::new(
                "usage",
                "hoshira preset shortcuts|geometry|input|autostart|workspaces|rules [REVISION PATCH_JSON]",
            ));
        }
    };
    let files = snapshot(&root, file)?;
    let file = if section == "rules" {
        rules_file(&files)?
    } else {
        file
    };
    let old = &files[file];
    let modifier = if section == "shortcuts" {
        mod_key(&files)?
    } else {
        String::new()
    };
    let data = match args {
        [_] => old.clone(),
        [_, stamp, raw] => {
            if revision(old) != *stamp {
                return Err(conflict());
            }
            let patch: Value = serde_json::from_str(raw).map_err(|_| invalid())?;
            match section {
                "shortcuts" => shortcut_with_mod(old, &patch, &modifier)?,
                "geometry" => update_geometry(old, &patch)?,
                "input" => options::update(old.clone(), &patch, true)?,
                _ => entries::update(old, section, &patch)?,
            }
        }
        _ => return Err(invalid()),
    };
    let value = match section {
        "shortcuts" => all_bindings(&data, &files[CONFIG], &modifier)?,
        "geometry" => geometry(&data)?,
        "input" => options::read(&data, true)?,
        _ => entries::read(&data, section)?,
    };
    if args.len() > 1 {
        commit(&root, file, old, &data)?;
    }
    Ok(
        json!({"ok":true,"v":1,"file":file,"modifier":modifier,"value":value,"revision":revision(&data),"changed":&data!=old}),
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn missing_and_unreadable_presets_have_distinct_messages() {
        use std::io::ErrorKind;
        let missing = read_error(ErrorKind::NotFound.into());
        let denied = read_error(ErrorKind::PermissionDenied.into());
        assert_eq!(missing.code, "io");
        assert!(missing.message.contains("Не найден файл настроек Niri"));
        assert!(denied.message.contains("Нет доступа"));
    }

    fn shortcut(text: &str, patch: &Value) -> Result<String> {
        shortcut_with_mod(text, patch, "Super")
    }
    const KEYS: &str = r#"binds {
        // Mod+X { quit; }
        /-Mod+F { close-window; }
        Alt+Space repeat=false { spawn "with // } and ;"; } // launcher
        Mod+Ctrl+Left allow-when-locked=true {
            focus-monitor-left;
        }
    }
"#;
    const WINDOWS: &str = r#"layout {
        gaps 10 // keep
        focus-ring { width 2; }
        shadow { on; softness 20; spread 2; offset x=0 y=4; }
    }
    layer-rule { match namespace="^hoshira-wallpaper$"; place-within-backdrop true; }
"#;
    #[test]
    fn switcher_bindings_are_visible_and_reserved() {
        let config = r#"include "~/.local/lib/hoshira/hoshira-switcher.kdl""#;
        let entries = all_bindings(KEYS, config, "Super").unwrap();
        assert_eq!(entries[2]["readonly"], true);
        assert_eq!(entries[3]["key"], "Alt+Shift+Tab");
        assert!(all_bindings("binds { Shift+Alt+Tab { quit; }; }", config, "Super").is_err());
        assert_eq!(
            all_bindings(KEYS, "", "Super").unwrap(),
            bindings(KEYS).unwrap()
        );
    }
    #[test]
    fn shortcuts_preserve_context() {
        let entries = bindings(KEYS).unwrap();
        assert_eq!(entries.as_array().unwrap().len(), 2);
        let patch = json!({"old":"Alt+Space","key":"Mod+K","action":entries[0]["action"]});
        let next = shortcut(KEYS, &patch).unwrap();
        assert_eq!(next, KEYS.replace("Alt+Space", "Mod+K"));
        let add = json!({"old":"","key":"Mod+K","action":"close-window"});
        assert_eq!(shortcut(&next, &add).unwrap_err().code, "duplicate");
        let extra = shortcut(KEYS, &add).unwrap();
        assert_eq!(bindings(&extra).unwrap()[2]["key"], "Mod+K");
        let deleted = shortcut(&extra, &json!({"old":"Mod+K","delete":true})).unwrap();
        assert_eq!(bindings(&deleted).unwrap(), entries);
        for action in [
            "quit; spawn \"ignored\"",
            "quit; }",
            "spawn \"unfinished",
            "close-window //",
            "quit\nquit",
        ] {
            assert!(shortcut(KEYS, &json!({"old":"","key":"Mod+K","action":action})).is_err());
        }
    }
    #[test]
    fn geometry_updates_only_requested_tokens() {
        let next = update_geometry(
            WINDOWS,
            &json!({"gaps":11,"border":true,"border_width":3,"shadow":false,"focus_width":5}),
        )
        .unwrap();
        assert!(next.contains("gaps 11 // keep"));
        assert!(next.contains("offset x=0 y=4;"));
        assert!(next.ends_with(&WINDOWS[WINDOWS.find("layer-rule").unwrap()..]));
        let values = geometry(&next).unwrap();
        assert_eq!(values["border_width"], 3.0);
        assert_eq!(values["focus_width"], 5.0);
        assert_eq!(values["border"], true);
        assert_eq!(values["shadow"], false);
        assert!(update_geometry(WINDOWS, &json!({"gaps":-3})).is_err());
        assert!(update_geometry(WINDOWS, &json!({"shadow":"on"})).is_err());
        assert!(geometry("layout { gaps 2; gaps 3; }").is_err());
    }
    #[test]
    fn validate_before_replacing_a_preset() {
        if Command::new("niri").arg("--version").output().is_err() {
            return;
        }
        let path = std::env::temp_dir().join(format!("hoshira-preset-{}", std::process::id()));
        fs::DirBuilder::new().mode(0o700).create(&path).unwrap();
        let _dir = Stage(path.clone());
        fs::create_dir(path.join("cfg")).unwrap();
        fs::write(
            path.join(CONFIG),
            "include \"cfg/layout.kdl\"\ninclude \"cfg/keybinds.kdl\"\n",
        )
        .unwrap();
        fs::write(path.join(LAYOUT), WINDOWS).unwrap();
        fs::write(path.join(BINDS), "binds { Mod+K { close-window; }; }\n").unwrap();
        assert_eq!(
            commit(&path, LAYOUT, WINDOWS, "invalid-node\n")
                .unwrap_err()
                .code,
            "validation"
        );
        assert_eq!(read(&path.join(LAYOUT)).unwrap(), WINDOWS);
        let next = update_geometry(WINDOWS, &json!({"border":true,"border_width":3})).unwrap();
        commit(&path, LAYOUT, WINDOWS, &next).unwrap();
        assert_eq!(
            read(&path.join("cfg/layout.kdl.hoshira-backup")).unwrap(),
            WINDOWS
        );
        assert_eq!(
            commit(&path, LAYOUT, WINDOWS, WINDOWS).unwrap_err().code,
            "conflict"
        );
        assert_eq!(read(&path.join(LAYOUT)).unwrap(), next);
        fs::write(path.join(CONFIG), "include \"../layout.kdl\"").unwrap();
        assert!(snapshot(&path, LAYOUT).is_err());
    }
}

#[cfg(test)]
mod editor_tests;
