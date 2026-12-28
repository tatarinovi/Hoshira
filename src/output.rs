//! Human-readable presentation of CLI replies. Never transform the IPC payload.
use serde_json::Value;
use std::io::{self, Write};

fn text(v: &Value) -> String {
    let Some(s) = v.as_str() else {
        return v.to_string();
    };
    // Data may contain terminal control characters, e.g. window titles or paths.
    if s.chars().any(char::is_control) {
        v.to_string()
    } else {
        s.to_owned()
    }
}

fn yes(v: &Value) -> &'static str {
    match v.as_bool() {
        Some(true) => "да",
        Some(false) => "нет",
        None => "неизвестно",
    }
}

fn error(out: &mut dyn Write, e: &Value) -> io::Result<()> {
    let hint = match e["code"].as_str() {
        Some("unknown_key") => {
            "Неизвестный ключ настройки. Список доступен через sorae config get."
        }
        Some("invalid_json") => "Некорректный JSON.",
        Some("invalid_value") => "Недопустимое значение настройки или аргумента.",
        Some("unavailable") => "Служба или программа недоступна.",
        Some("disconnected") => "Соединение с ядром закрыто.",
        _ => "",
    };
    write!(out, "Ошибка [{}] — ", text(&e["code"]))?;
    if !hint.is_empty() {
        write!(out, "{hint} ")?;
    }
    writeln!(out, "{}", text(&e["message"]))
}

fn doctor(out: &mut dyn Write, reply: &Value) -> io::Result<()> {
    let core = &reply["core"];
    if core.is_object() {
        let compat = &reply["compatibility"];
        writeln!(
            out,
            "Sorae {} · PID {} · подключений {}",
            text(&core["version"]),
            core["pid"],
            core["watchers"]
        )?;
        writeln!(
            out,
            "API ядра {} · API CLI {} · совместимы — {}",
            compat["core_api"],
            compat["cli_api"],
            yes(&compat["matched"])
        )?;
        writeln!(
            out,
            "Настройки — {} ({})",
            text(&core["config_path"]),
            text(&core["startup"])
        )?;
        writeln!(
            out,
            "Сокет — {} · Niri подключён — {}",
            text(&core["socket"]),
            yes(&core["niri"])
        )?;
    } else {
        writeln!(out, "Проверьте состояние ядра командой sorae status core.")?;
    }
    let env = &reply["environment"];
    writeln!(
        out,
        "Wayland — {}",
        env["wayland"]
            .as_str()
            .map(|_| text(&env["wayland"]))
            .unwrap_or_else(|| "нет дисплея".into())
    )?;
    for (key, label) in [
        ("quickshell", "Quickshell"),
        ("managed_quickshell", "Quickshell Sorae"),
    ] {
        let q = &env[key];
        if q.is_object() {
            let qt = &q["qt"];
            writeln!(
                out,
                "{label} {} · {} · Qt {} (сборка {}) · совпадают — {}",
                text(&q["version"]),
                text(&q["binary"]),
                text(&qt["runtime"]),
                text(&qt["built"]),
                yes(&qt["compatible"])
            )?;
        }
    }
    for (key, title) in [("services", "Службы D-Bus"), ("tools", "Утилиты")] {
        if let Some(group) = env[key].as_object() {
            writeln!(out, "\n{title}")?;
            for (name, found) in group {
                writeln!(out, "  {name} — {}", yes(found))?;
            }
        }
    }
    Ok(())
}

fn config(out: &mut dyn Write, args: &[&str], r: &Value) -> io::Result<()> {
    let cfg = &r["config"];
    let field = |out: &mut dyn Write, key: &str, value: &Value| writeln!(out, "  {key} = {value}");
    if let ["config", "set", key, raw] = args {
        writeln!(
            out,
            "{}",
            if r["changed"] == true {
                "Сохранено"
            } else {
                "Без изменений"
            }
        )?;
        match *key {
            "game_rule" => field(
                out,
                "preferences.game_apps",
                &cfg["preferences"]["game_apps"],
            )?,
            "reset_appearance" => writeln!(out, "  Восстановлены настройки оформления.")?,
            "preferences" => {
                if let Ok(Value::Object(patch)) = serde_json::from_str(raw) {
                    for (k, v) in patch {
                        if k == "integrations"
                            && let Some(apps) = v.as_object()
                        {
                            for app in apps.keys() {
                                field(
                                    out,
                                    &format!("preferences.integrations.{app}"),
                                    &cfg["preferences"][&k][app],
                                )?;
                            }
                        } else {
                            field(out, &format!("preferences.{k}"), &cfg["preferences"][&k])?;
                        }
                    }
                }
            }
            _ => field(out, key, &cfg[*key])?,
        }
    } else if let Some(entries) = cfg.as_object() {
        writeln!(out, "Настройки Sorae")?;
        for (k, v) in entries {
            if k != "version" && k != "preferences" {
                field(out, k, v)?;
            }
        }
        if let Some(prefs) = cfg["preferences"].as_object() {
            writeln!(out, "\nПараметры (preferences)")?;
            for (k, v) in prefs {
                field(out, k, v)?;
            }
        }
    }
    Ok(())
}

fn updates(out: &mut dyn Write, r: &Value) -> io::Result<()> {
    for (key, name) in [("sorae", "Sorae"), ("pacman", "Система"), ("aur", "AUR")] {
        let s = &r["sources"][key];
        let state = match s["state"].as_str() {
            Some("current") => "актуально",
            Some("available") => "есть обновления",
            Some("local_ahead") => "локальная ветка впереди",
            Some("diverged") => "ветки разошлись",
            Some("different") => "версии различаются, направление неизвестно",
            Some("error") => "ошибка проверки",
            _ => "нет данных",
        };
        write!(out, "{name} — {state}")?;
        let items = s["items"].as_array().map(Vec::as_slice).unwrap_or_default();
        if !items.is_empty() {
            write!(out, " ({})", items.len())?;
        }
        if s["stale"] == true && s["checked_at"].is_number() {
            write!(out, " · устаревшие данные")?;
        }
        writeln!(out)?;
        if s["error"].is_object() {
            error(out, &s["error"])?;
        }
        if key == "sorae" && s["current"].as_str().is_some_and(|c| !c.is_empty()) {
            writeln!(
                out,
                "  Локально {:.10} · main {:.10}",
                text(&s["current"]),
                text(&s["latest"])
            )?;
        }
        for pkg in items {
            writeln!(
                out,
                "  {}  {} → {}",
                text(&pkg["name"]),
                text(&pkg["current"]),
                text(&pkg["latest"])
            )?;
        }
    }
    Ok(())
}

fn models(out: &mut dyn Write, r: &Value) -> io::Result<()> {
    writeln!(out, "Языковые модели")?;
    for m in r["models"].as_array().into_iter().flatten() {
        let state = if m["managed"] == true && m["installed"] == true {
            "установлена в Sorae"
        } else if m["installed"] == true {
            "системная"
        } else {
            "не установлена"
        };
        writeln!(
            out,
            "  {:6} {} · {} · {:.1} МиБ",
            text(&m["id"]),
            text(&m["title"]),
            state,
            m["bytes"].as_f64().unwrap_or_default() / 1048576.
        )?;
    }
    if r["runtime_error"]
        .as_str()
        .is_some_and(|err| !err.is_empty())
    {
        writeln!(out, "{}", text(&r["runtime_error"]))?;
    } else if let Some(bytes) = r["runtime_bytes"].as_u64()
        && bytes > 0
    {
        writeln!(
            out,
            "При первой установке перевода движок потребует ещё {:.1} МиБ.",
            bytes as f64 / 1048576.
        )?;
    }
    Ok(())
}

pub fn write(out: &mut dyn Write, args: &[&str], r: &Value) -> io::Result<()> {
    if r["ok"] != true {
        error(out, &r["error"])?;
        if args != ["doctor"] {
            return Ok(());
        }
    }
    match args {
        ["doctor"] => doctor(out, r),
        ["config", ..] => config(out, args, r),
        ["updates", ..] => updates(out, r),
        ["models", ..] => models(out, r),
        ["game", ..] => {
            let mode = match r["mode"].as_str() {
                Some("auto") => "автоматический",
                Some("on") => "включён",
                Some("off") => "выключен",
                _ => "неизвестно",
            };
            writeln!(
                out,
                "Игровой режим — {mode} · активен — {}",
                yes(&r["active"])
            )?;
            if r["returning"] == true {
                writeln!(out, "Ожидается возврат к обычному режиму.")?;
            }
            for source in r["sources"].as_array().into_iter().flatten() {
                writeln!(out, "  {}", text(source))?;
            }
            Ok(())
        }
        _ => {
            writeln!(out, "Выполнено")?;
            if let Some(fields) = r.as_object() {
                for (key, value) in fields {
                    if key != "ok" && key != "v" {
                        writeln!(out, "  {key} = {value:#}")?;
                    }
                }
            }
            Ok(())
        }
    }
}
