//! Terminal-only views. The machine protocol is emitted separately by main.
use serde_json::Value;
use std::{
    env,
    io::{self, IsTerminal, Write},
};

fn ai_usage(report: &Value) -> String {
    let mut view = if report.get("codex").is_some() {
        String::from("ChatGPT")
    } else {
        String::new()
    };
    let codex = &report["codex"];
    if let Some(err) = codex["error"].as_str() {
        view.push_str(&format!("\n  {err}"));
    }
    for (key, title) in [("primary", "Основной"), ("secondary", "Дополнительный")]
    {
        let window = &codex[key];
        if let Some(left) = window["remaining"].as_f64() {
            let period = match window["minutes"].as_u64() {
                Some(10080) => "Неделя".into(),
                Some(n) if n % 60 == 0 => format!("{} ч", n / 60),
                Some(n) => format!("{n} мин"),
                None => title.to_owned(),
            };
            view.push_str(&format!("\n  {period} · осталось {left}%"));
            if let Some(reset) = window["reset"].as_u64()
                && let Ok(now) = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH)
            {
                let minutes = reset.saturating_sub(now.as_secs()).div_ceil(60);
                view.push_str(&format!(
                    " · сброс через {} ч {} мин",
                    minutes / 60,
                    minutes % 60
                ));
            }
        }
    }
    if let Some(router) = report.get("openrouter") {
        if !view.is_empty() {
            view.push_str("\n\n");
        }
        view.push_str("OpenRouter · ключ");
        if let Some(err) = router["error"].as_str() {
            view.push_str(&format!("\n  {err}"));
        }
        if let Some(err) = router["balance_error"].as_str() {
            view.push_str(&format!("\n  {err}"));
        }
        for (key, title) in [
            ("balance", "Баланс аккаунта"),
            ("remaining", "Осталось"),
            ("limit", "Лимит"),
            ("daily", "Сегодня"),
            ("weekly", "За неделю"),
            ("monthly", "За месяц"),
        ] {
            if let Some(cost) = router[key].as_f64() {
                view.push_str(&format!("\n  {title} · ${cost:.2}"));
            }
        }
    }
    view
}

fn local(args: &[&str], r: &Value) -> Option<String> {
    Some(match args {
        ["audio", ..] => {
            let mut view = String::from("Звуковые устройства");
            for row in r["devices"].as_array().into_iter().flatten() {
                let kind = if row["direction"] == "input" {
                    "Вход"
                } else {
                    "Выход"
                };
                let state = if row["enabled"] == true {
                    "включён"
                } else {
                    "отключён"
                };
                view.push_str(&format!(
                    "\n  {kind} · {} · {state}\n    {}",
                    row["label"].as_str().unwrap_or_default(),
                    row["id"].as_str().unwrap_or_default()
                ));
            }
            view
        }
        ["progress", "list"] => {
            let mut rows = Vec::new();
            for task in r["progress"].as_array().into_iter().flatten() {
                let id = task["id"].as_str().unwrap_or_default();
                let title = task["title"].as_str().unwrap_or_default();
                let detail = task["detail"].as_str().unwrap_or_default();
                let progress = task["percent"]
                    .as_u64()
                    .map_or_else(|| "в работе".to_owned(), |p| format!("{p}%"));
                rows.push(
                    format!("{id}  {title} · {progress}  {detail}")
                        .trim_end()
                        .to_owned(),
                );
            }
            if rows.is_empty() {
                "Нет операций от скриптов".into()
            } else {
                rows.join("\n")
            }
        }
        ["progress", "remove", _] if r["changed"] == false => "Операция уже отсутствует".into(),
        ["progress", "remove", _] => "Операция убрана".into(),
        ["progress", "finish", ..] => "Операция завершена".into(),
        ["progress", "set" | "update", ..] => "Прогресс принят".into(),
        ["activity", "clear"] => "Статистика активности очищена".into(),
        ["activity", "get"] => {
            let mut view = "Активность приложений за 30 дней".to_string();
            for day in r["days"].as_array().into_iter().flatten().rev() {
                view.push_str(&format!("\n{}", day["date"].as_str().unwrap_or_default()));
                for (id, seconds) in day["apps"].as_object().into_iter().flatten() {
                    let s = seconds.as_u64().unwrap_or_default();
                    view.push_str(&format!(
                        "\n  {id}  {}:{:02}:{:02}",
                        s / 3600,
                        s / 60 % 60,
                        s % 60
                    ));
                }
            }
            if r["days"].as_array().is_none_or(Vec::is_empty) {
                view.push_str("\nПока нет данных");
            }
            view
        }
        ["ai-usage"] | ["ai-usage", "--codex-only" | "--openrouter-only"] => ai_usage(r),
        ["umbriel", ..] => format!(
            "Настройки Umbriel · {}\nВерсия файлов · {}",
            r["file"].as_str().unwrap_or_default(),
            r["revision"].as_str().unwrap_or_default()
        ),
        ["settings"] => "Запрошено окно настроек Hoshira".into(),
        ["lock"] => "Запрошена блокировка сеанса".into(),
        ["assistant", "toggle"] => "Команда переключения передана Quake Console".into(),
        ["core"] => "Ядро Hoshira остановлено".into(),
        ["assistant-context", "--paste"] => r["image"]["name"].as_str().map_or_else(
            || "В буфере нет изображения".into(),
            |name| format!("Изображение из буфера · {name}"),
        ),
        ["assistant-context", _, _] => {
            let rows = r["results"]
                .as_array()
                .map(Vec::as_slice)
                .unwrap_or_default();
            let mut view = format!("Контекст проекта · найдено {}", rows.len());
            for row in rows {
                view.push_str("\n  ");
                view.push_str(row["name"].as_str().unwrap_or_default());
            }
            view
        }
        _ => return None,
    })
}

fn render(args: &[&str], r: &Value) -> Option<String> {
    local(args, r)
        .or_else(|| crate::output_system::render(args, r))
        .or_else(|| crate::output_desktop::render(args, r))
}

fn error(e: &Value) -> String {
    let code = e["code"].as_str().unwrap_or("unknown");
    let message = e["message"].as_str().unwrap_or_default();
    let hint = match code {
        "invalid_json" => {
            "Введите корректное значение JSON. Например, hoshira config set show_seconds true"
        }
        "unknown_key" => {
            "Неизвестный ключ настройки. Проверьте список через hoshira --json config get"
        }
        "invalid_value" => "Проверьте тип и допустимый диапазон значения.",
        "disconnected" => "Соединение с ядром закрыто. Проверьте hoshira doctor",
        "unavailable" => "Проверьте доступность службы через hoshira diagnostics",
        _ => "",
    };
    let mut view = format!("Ошибка [{code}]");
    for line in [message, hint] {
        if !line.is_empty() {
            view.push_str("\n  ");
            view.push_str(line);
        }
    }
    view
}

// Reject terminal escape sequences even in filenames, titles and journal entries.
fn plain(text: &str) -> String {
    text.chars()
        .map(|c| {
            if c.is_control() && c != '\n' && c != '\t' {
                '�'
            } else {
                c
            }
        })
        .collect()
}

pub fn write(out: &mut dyn Write, args: &[&str], r: &Value) -> io::Result<()> {
    let failed = r["ok"] != true;
    let mut view = String::new();
    if failed {
        view = error(&r["error"]);
    }
    if !failed || args == ["doctor"] || r["issues"].is_array() {
        if failed {
            view.push_str("\n\n");
        }
        view.push_str(
            &render(args, r).unwrap_or_else(|| "Ответ доступен через hoshira --json".to_owned()),
        );
    }
    let color = io::stdout().is_terminal()
        && env::var_os("NO_COLOR").is_none()
        && env::var("TERM").as_deref() != Ok("dumb");
    let clean = plain(&view);
    if !color || args.first() == Some(&"translate") {
        return writeln!(out, "{clean}");
    }
    for (i, line) in clean.lines().enumerate() {
        if line.is_empty() || line.starts_with(' ') {
            writeln!(out, "{line}")?;
        } else {
            let ink = if i == 0 && failed { 31 } else { 36 };
            writeln!(out, "\x1b[1;{ink}m{line}\x1b[0m")?;
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn documented_actions_have_a_terminal_view() {
        let catalogue = crate::help::json();
        for command in catalogue["commands"].as_array().unwrap() {
            let words = command["usage"]
                .as_str()
                .unwrap()
                .split_whitespace()
                .map(|word| word.split('|').next().unwrap())
                .collect::<Vec<_>>();
            if matches!(
                &words[..],
                ["help" | "spectrum" | "assistant-shell", ..]
                    | ["assistant"]
                    | ["assistant", "resume"]
                    | ["capture", "freeze" | "record-region" | "record", ..]
                    | ["displays", "preview" | "guard", ..]
                    | ["clipboard", "watch"]
            ) {
                continue;
            }
            assert!(
                render(&words, &json!({"ok":true})).is_some(),
                "{}",
                command["usage"]
            );
        }
    }
    #[test]
    fn avoid_terminal_controls_and_attachment_data() {
        assert!(!plain("\x1b[2J\r\u{009b}").chars().any(char::is_control));
        let image = json!({"image":{"name":"test.png","data":"private bytes"}});
        assert!(
            !render(&["assistant-context", "--paste"], &image)
                .unwrap()
                .contains("private")
        );
    }
}
