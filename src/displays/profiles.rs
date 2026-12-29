//! Named plans never apply automatically: loading one creates an editable draft.
use super::{Plan, check, reject, snapshot};
use crate::config::{self, Result};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    collections::BTreeMap,
    fs::{self, File},
    io::ErrorKind,
    os::unix::fs::DirBuilderExt,
};

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct Profile {
    // Includes disabled but connected outputs, preventing a profile from silently
    // switching off a screen connected since that profile was created.
    models: BTreeMap<String, String>,
    plan: Plan,
}
#[derive(Deserialize, Serialize)]
struct Profiles {
    version: u8,
    profiles: BTreeMap<String, Profile>,
}

pub(super) fn run(args: &[&str]) -> Result<Value> {
    let folder = config::config_path()?.with_file_name("monitors");
    fs::DirBuilder::new()
        .mode(0o700)
        .recursive(true)
        .create(&folder)?;
    let dir = File::open(&folder)?;
    dir.try_lock()
        .map_err(|_| reject("Профили мониторов уже открыты для записи"))?;
    let path = folder.join("profiles.json");
    let mut store: Profiles = match fs::read(&path) {
        Ok(data) => serde_json::from_slice(&data).map_err(reject)?,
        Err(e) if e.kind() == ErrorKind::NotFound => Profiles {
            version: 1,
            profiles: BTreeMap::new(),
        },
        Err(e) => return Err(e.into()),
    };
    if store.version != 1 {
        return Err(reject("Неизвестный формат профилей экранов"));
    }
    let profiles = &mut store.profiles;
    match args {
        [] => {}
        ["save", name, raw] => {
            if name.trim() != *name
                || name.is_empty()
                || name.chars().count() > 48
                || name.chars().any(char::is_control)
            {
                return Err(reject("Введите название до 48 символов"));
            }
            if profiles.contains_key(*name) {
                return Err(reject("Имя уже занято. Выберите другое название."));
            }
            if profiles.len() >= 32 {
                return Err(reject("Доступно до 32 профилей экранов"));
            }
            let (outputs, before) = snapshot()?;
            let plan: Plan = serde_json::from_str(raw).map_err(reject)?;
            check(&outputs, &before, &plan)?;
            let models = outputs
                .into_iter()
                .map(|(name, data)| (name, data.model))
                .collect();
            profiles.insert((*name).to_owned(), Profile { models, plan });
        }
        ["delete", name] => {
            if profiles.remove(*name).is_none() {
                return Err(reject("Профиль уже удалён. Обновите список."));
            }
        }
        _ => {
            return Err(reject(
                "hoshira displays profiles [save NAME JSON | delete NAME]",
            ));
        }
    }
    if !args.is_empty() {
        config::replace(&path, &serde_json::to_vec_pretty(&store).map_err(reject)?)?;
    }
    Ok(json!({"ok":true,"v":1,"profiles":store.profiles}))
}
