use super::{invalid, validate};
use crate::config::{Result, absolute};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    collections::HashSet,
    env, fs,
    hash::{DefaultHasher, Hash, Hasher},
    path::{Path, PathBuf},
};
use toml_edit::{DocumentMut, Item, Table, TableLike, ser::ValueSerializer};

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub(super) struct Change {
    path: Vec<String>,
    #[serde(default)]
    value: Option<Value>,
}

impl Change {
    pub(super) fn preview(&self) -> bool {
        matches!(
            self.path.first().map(String::as_str),
            Some("output" | "include" | "drm")
        )
    }
}

pub(super) struct Snapshot {
    pub text: String,
    pub exists: bool,
    pub revision: String,
    local: Value,
    inherited: Value,
}

fn read(path: &Path) -> Result<String> {
    let meta = path.metadata()?;
    if !meta.is_file() || meta.len() > 2_000_000 {
        return Err(invalid("Ожидается обычный файл TOML до 2 МБ."));
    }
    Ok(fs::read_to_string(path)?)
}
fn parse(text: &str) -> Result<Value> {
    toml_edit::de::from_str(text)
        .map_err(|_| invalid("Ошибка формата TOML. Проверьте конфигурацию Umbriel."))
}
fn expand(raw: &str, base: &Path) -> Result<PathBuf> {
    let mut chars = raw.chars().peekable();
    let mut name = String::new();
    while let Some(c) = chars.next() {
        if c != '$' {
            name.push(c);
            continue;
        }
        let mut key = String::new();
        if chars.next_if_eq(&'{').is_some() {
            if !chars.by_ref().any(|c| {
                if c == '}' {
                    true
                } else {
                    key.push(c);
                    false
                }
            }) {
                return Err(invalid("Ошибка в пути include."));
            }
        } else if chars
            .peek()
            .is_some_and(|c| c.is_ascii_alphabetic() || *c == '_')
        {
            while let Some(ch) = chars.next_if(|ch| ch.is_ascii_alphanumeric() || *ch == '_') {
                key.push(ch);
            }
        } else {
            name.push('$');
            continue;
        }
        name.push_str(&env::var(key).unwrap_or_default());
    }
    if let Ok(rest) = Path::new(&name).strip_prefix("~")
        && let Some(home) = absolute("HOME")
    {
        return Ok(home.join(rest));
    }
    Ok(base.join(name))
}

// Umbriel merges tables recursively and appends nonempty lists of tables.
// Ordinary lists (modes, positions, startup commands) replace the previous list.
fn overlay(base: &mut Value, next: Value) {
    match (base, next) {
        (Value::Object(a), Value::Object(b)) => {
            for (k, v) in b {
                overlay(a.entry(k).or_insert(Value::Null), v);
            }
        }
        (Value::Array(a), Value::Array(b))
            if !b.is_empty() && b.iter().chain(a.iter()).all(Value::is_object) =>
        {
            a.extend(b)
        }
        (dest, value) => *dest = value,
    }
}

#[derive(Default)]
struct Includes {
    visited: HashSet<PathBuf>,
    hash: DefaultHasher,
    bytes: usize,
}
impl Includes {
    fn load(&mut self, dir: &Path, spec: &Value, depth: u8) -> Result<Value> {
        let mut base = json!({});
        for (optional, list) in [(false, &spec["files"]), (true, &spec["optional"]["files"])] {
            for raw in list.as_array().into_iter().flatten() {
                let path = expand(
                    raw.as_str()
                        .ok_or_else(|| invalid("Неверный путь include."))?,
                    dir,
                )?;
                if optional && !path.try_exists()? {
                    continue;
                }
                let path = path.canonicalize()?;
                if !self.visited.insert(path.clone()) {
                    continue;
                }
                if depth >= 32 || self.visited.len() > 512 {
                    return Err(invalid("Слишком много подключённых файлов Umbriel."));
                }
                let text = read(&path)?;
                self.bytes += text.len();
                if self.bytes > 16_000_000 {
                    return Err(invalid("Общий размер настроек Umbriel больше 16 МБ."));
                }
                path.hash(&mut self.hash);
                text.hash(&mut self.hash);
                let mut local = parse(&text)?;
                let include = local
                    .as_object_mut()
                    .and_then(|v| v.remove("include"))
                    .unwrap_or_default();
                let mut child = self.load(path.parent().unwrap(), &include, depth + 1)?;
                overlay(&mut child, local);
                overlay(&mut base, child);
            }
        }
        Ok(base)
    }
}
impl Snapshot {
    pub fn read(path: &Path) -> Result<Self> {
        if path.is_symlink() {
            return Err(invalid(
                "Файл config.toml — символическая ссылка. Сохранение отключено.",
            ));
        }
        if path.try_exists()? {
            return Self::parse(path, &read(path)?, true);
        }
        // Never edit the distribution default. Keep its settings on first write.
        let system = validate(None)?;
        let mut doc = DocumentMut::new();
        if system.is_absolute() && system.is_file() && system != path {
            let mut files = toml_edit::Array::new();
            files.push(system.to_string_lossy().as_ref());
            doc["include"]["files"] = toml_edit::value(files);
        }
        Self::parse(path, &doc.to_string(), false)
    }
    pub fn parse(path: &Path, text: &str, exists: bool) -> Result<Self> {
        let local = parse(text)?;
        let mut inc = Includes::default();
        exists.hash(&mut inc.hash);
        text.hash(&mut inc.hash);
        inc.visited
            .insert(path.canonicalize().unwrap_or_else(|_| path.into()));
        let inherited = inc.load(path.parent().unwrap(), &local["include"], 0)?;
        Ok(Self {
            text: text.into(),
            exists,
            revision: format!("{:016x}", inc.hash.finish()),
            local,
            inherited,
        })
    }
    pub fn reply(&self, changed: bool, reverted: bool) -> Value {
        json!({"ok":true,"v":1,"revision":self.revision,"file":"umbriel/config.toml","local":self.local,"inherited":self.inherited,"changed":changed,"reverted":reverted,"exists":self.exists})
    }
    pub fn edit(&self, changes: &[Change]) -> Result<String> {
        let mut doc = self
            .text
            .parse::<DocumentMut>()
            .map_err(|_| invalid("Неверный формат TOML"))?;
        for change in changes {
            if change.path.is_empty()
                || change.path.len() > 16
                || change.path.iter().any(|key| {
                    key.is_empty() || key.len() > 1024 || key.chars().any(char::is_control)
                })
            {
                return Err(invalid("Неверный путь настройки."));
            }
            set(doc.as_table_mut(), &change.path, change.value.as_ref())?;
        }
        let result = doc.to_string();
        if result.len() > 2_000_000 {
            return Err(invalid("Слишком большой файл настроек."));
        }
        Ok(result)
    }
}

fn set(table: &mut dyn TableLike, path: &[String], value: Option<&Value>) -> Result<()> {
    let key = &path[0];
    if path.len() > 1 {
        if !table.contains_key(key) {
            if value.is_none() {
                return Ok(());
            }
            let mut section = Table::new();
            section.set_implicit(true);
            table.insert(key, Item::Table(section));
        }
        let node = table.get_mut(key).unwrap();
        if node.as_table_like().is_none() {
            if let Some(action) = node.as_str()
                && path.len() == 2
            {
                let mut inline = toml_edit::InlineTable::new();
                inline.insert("action", action.into());
                *node = toml_edit::value(inline);
            } else {
                return Err(invalid(format!("Поле «{key}» не является разделом.")));
            }
        }
        let section = node.as_table_like_mut().unwrap();
        set(section, &path[1..], value)?;
        if section.is_empty() {
            table.remove(key);
        }
    } else if let Some(value) = value {
        let mut item = Item::Value(
            value
                .serialize(ValueSerializer::new())
                .map_err(|_| invalid("Значение не представимо в TOML."))?,
        );
        if let Some(prev) = table.get_mut(key) {
            if let (Some(old), Some(new)) = (prev.as_value(), item.as_value_mut()) {
                *new.decor_mut() = old.decor().clone();
            }
            if prev.is_array_of_tables()
                && let Ok(tables) = item.clone().into_array_of_tables()
            {
                item = Item::ArrayOfTables(tables);
            }
            *prev = item;
        } else {
            table.insert(key, item);
        }
    } else {
        table.remove(key);
    }
    Ok(())
}
