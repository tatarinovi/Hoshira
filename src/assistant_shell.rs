//! One explicitly confirmed local command. No ACP history, model or Core access.
use serde::Deserialize;
use serde_json::json;
use std::io::{self, BufRead, Read};
use std::os::unix::process::CommandExt;
use std::path::PathBuf;
use std::process::{Command, ExitCode, Stdio};
use std::sync::mpsc;
use std::time::{Duration, Instant};
use std::{env, thread};

const LIMIT: usize = 32 * 1024;
const DEADLINE: Duration = Duration::from_secs(120);

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Request {
    command: String,
    directory: PathBuf,
}

enum Event {
    Cancel,
    Output(io::Result<Vec<u8>>),
}

fn output(mut pipe: io::PipeReader) -> io::Result<Vec<u8>> {
    let mut data = Vec::new();
    pipe.by_ref()
        .take((LIMIT + 1) as u64)
        .read_to_end(&mut data)?;
    // Drain excess without allocating more or causing a broken pipe in the program.
    if data.len() > LIMIT {
        io::copy(&mut pipe, &mut io::sink())?;
    }
    Ok(data)
}

fn guard() -> io::Result<(bool, String)> {
    let mut line = Vec::new();
    io::stdin()
        .lock()
        .take(65536)
        .read_until(b'\n', &mut line)?;
    if line.last() != Some(&b'\n') {
        return Err(io::Error::other("Нет полной строки запроса (до 64 КиБ)"));
    }
    let req: Request = serde_json::from_slice(&line)?;
    if !req.directory.is_absolute() || !req.directory.is_dir() || req.command.trim().is_empty() {
        return Err(io::Error::other("Проверьте команду и каталог проекта"));
    }
    let (reader, writer) = io::pipe()?;
    let mut child = Command::new("/bin/sh")
        .args(["-c", &req.command])
        .process_group(0)
        .current_dir(req.directory)
        .stdin(Stdio::null())
        .stdout(writer.try_clone()?)
        .stderr(writer)
        .spawn()?;
    let (tx, rx) = mpsc::channel();
    let cancel = tx.clone();
    thread::spawn(move || {
        // Any further input or losing the client ends the command.
        let _ = io::stdin().read(&mut [0]);
        let _ = cancel.send(Event::Cancel);
    });
    thread::spawn(move || {
        let _ = tx.send(Event::Output(output(reader)));
    });
    let started = Instant::now();
    let mut result = None;
    let reason = loop {
        let left = DEADLINE.saturating_sub(started.elapsed());
        if left.is_zero() {
            break "Время выполнения превысило 120 с";
        }
        let wait = if result.is_some() {
            left.min(Duration::from_millis(50))
        } else {
            left
        };
        match rx.recv_timeout(wait) {
            Ok(Event::Output(Ok(data))) => result = Some(data),
            Ok(Event::Output(Err(_))) => break "Ошибка чтения вывода",
            Err(mpsc::RecvTimeoutError::Timeout) => (),
            _ => break "Команда остановлена",
        }
        if let Some(data) = &result
            && let Some(status) = child.try_wait()?
        {
            let mut text = String::from_utf8_lossy(&data[..data.len().min(LIMIT)]).into_owned();
            if data.len() > LIMIT {
                text.push_str("\n… Вывод ограничен 32 КиБ");
            }
            if !status.success() {
                if !text.is_empty() && !text.ends_with('\n') {
                    text.push('\n');
                }
                text.push_str(&status.code().map_or_else(
                    || "Процесс прерван".to_string(),
                    |code| format!("Код завершения {code}"),
                ));
            } else if text.trim().is_empty() {
                text = "Выполнено".into();
            }
            return Ok((status.success(), text));
        }
    };
    // Still holding the unreaped leader, so this group ID cannot have been reused.
    let _ = Command::new("/usr/bin/kill")
        .args(["-KILL", "--", &format!("-{}", child.id())])
        .status();
    let _ = child.kill();
    let _ = child.wait();
    Ok((false, reason.to_string()))
}

pub fn run() -> ExitCode {
    // Quickshell may kill its direct child during a hot reload. The isolated
    // supervisor keeps the original stdin open and receives EOF on disconnect.
    if env::args_os().skip(1).eq(["assistant-shell"]) {
        let status = env::current_exe().and_then(|exe| {
            Command::new(exe)
                .args(["assistant-shell", "guard"])
                .process_group(0)
                .status()
        });
        return if status.is_ok_and(|s| s.success()) {
            ExitCode::SUCCESS
        } else {
            ExitCode::FAILURE
        };
    }
    if !env::args_os().skip(1).eq(["assistant-shell", "guard"]) {
        return ExitCode::FAILURE;
    }
    let (success, text) =
        guard().unwrap_or_else(|e| (false, format!("Ошибка запуска команды: {e}")));
    println!("{}", json!({"success":success, "text":text}));
    ExitCode::SUCCESS
}
