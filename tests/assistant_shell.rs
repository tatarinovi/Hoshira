use serde_json::{Value, json};
use std::io::Write;
use std::process::{Command, Stdio};

fn exercise(directory: &str, script: &str, cancel: Option<&str>) -> Value {
    let mut child = Command::new(env!("CARGO_BIN_EXE_hoshira"))
        .arg("assistant-shell")
        .env_clear()
        .env("PATH", "/usr/bin")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let mut input = child.stdin.take().unwrap();
    writeln!(input, "{}", json!({"command":script,"directory":directory})).unwrap();
    if let Some(frame) = cancel {
        write!(input, "{frame}").unwrap();
        drop(input);
    }
    let output = child.wait_with_output().unwrap();
    assert!(output.status.success());
    serde_json::from_slice(&output.stdout).unwrap()
}

#[test]
fn isolated_shell_command() {
    let dir = std::env::temp_dir().join(format!("hoshira-shell-{}", std::process::id()));
    std::fs::create_dir(&dir).unwrap();
    let here = dir.to_str().unwrap();
    let result = exercise(here, "pwd; printf 'тест' >&2", None);
    assert_eq!(result["success"], true);
    assert_eq!(result["text"], format!("{here}\nтест"));
    let result = exercise(here, "exit 7", None);
    assert_eq!(result["success"], false);
    assert_eq!(result["text"], "Код завершения 7");
    let result = exercise(here, "printf '%040000d' 1", None);
    assert_eq!(result["success"], true);
    assert!(result["text"].as_str().unwrap().ends_with("32 КиБ"));
    assert_eq!(exercise(".", "pwd", None)["success"], false);
    for marker in ["cancel\n", ""] {
        let result = exercise(here, "sleep 2 && printf 'unexpected'", Some(marker));
        assert_eq!(result["text"], "Команда остановлена");
    }
    std::fs::remove_dir(dir).unwrap();
}
