//! Terminal-only views. The machine protocol is emitted separately by main.
use serde_json::Value;
use std::{
    env,
    io::{self, IsTerminal, Write},
};

fn local(args: &[&str], r: &Value) -> Option<String> {
    Some(match args {
        ["settings"] => "Запрошено окно настроек Sorae".into(),
        ["lock"] => "Запрошена блокировка сеанса".into(),
        ["assistant", "toggle"] => "Команда переключения передана Quake Console".into(),
        ["core"] => "Ядро Sorae остановлено".into(),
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
            "Введите корректное значение JSON. Например, sorae config set show_seconds true"
        }
        "unknown_key" => {
            "Неизвестный ключ настройки. Проверьте список через sorae --json config get"
        }
        "invalid_value" => "Проверьте тип и допустимый диапазон значения.",
        "disconnected" => "Соединение с ядром закрыто. Проверьте sorae doctor",
        "unavailable" => "Проверьте доступность службы через sorae diagnostics",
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
            &render(args, r).unwrap_or_else(|| "Ответ доступен через sorae --json".to_owned()),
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
