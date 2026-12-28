mod assistant;
mod assistant_context;
mod assistant_shell;
mod brightness;
mod capture;
mod clipboard;
mod config;
mod diagnostics;
mod displays;
mod encoding;
mod game;
mod help;
mod integrations;
mod ipc;
mod launcher;
mod layout;
mod login;
mod niri;
mod performance;
mod preferences;
mod preset;
mod processes;
mod rebuild;
mod session;
mod shelf;
mod spectrum;
mod throne;
mod thumbnails;
mod updates;
mod upgrade;
mod wallpaper;
use config::{Error, Result};
use serde_json::{Value, json};
use std::process::ExitCode;

fn execute() -> Result<Value> {
    let args = std::env::args_os()
        .skip(1)
        .map(|arg| {
            arg.into_string()
                .map_err(|_| Error::new("usage", "Arguments must be UTF-8"))
        })
        .collect::<Result<Vec<_>>>()?;
    let words: Vec<_> = args.iter().map(String::as_str).collect();
    let request = match words.as_slice() {
        ["help" | "--help" | "-h", "--json"] => return Ok(help::json()),
        ["upgrade", args @ ..] => return upgrade::run(args),
        ["rebuild"] => return rebuild::run(),
        ["integrations", rest @ ..] => return integrations::run(rest),
        ["rawline", "key"] => return throne::store_key(),
        ["ngate", action] => return session::ngate(action),
        ["login-sync", path, accent, tint] => return login::sync(path, accent, tint),
        ["wallpaper", "list", path] => return wallpaper::gallery(path),
        ["wallpaper", "thumbnails", paths @ ..] => return thumbnails::batch(paths),
        ["shelf", "preview", path] => return shelf::preview(path),
        ["clipboard", "image", path] => return clipboard::image(path),
        ["clipboard", "watch"] => return clipboard::run(),
        ["capture", rest @ ..] => return capture::run(rest),
        ["displays", rest @ ..] => return displays::run(rest),
        ["preset", rest @ ..] => return preset::run(rest),
        ["effects", rest @ ..] => return preset::effects::run(rest),
        ["assistant-context", rest @ ..] => return assistant_context::run(rest),
        ["assistant", "toggle"] => return session::open_ui("assistant", "toggle"),
        ["lock"] => return session::open_ui("session", "lock"),
        ["settings"] => return session::open_ui("settings", "open"),
        ["core"] => return ipc::run().map(|()| json!({"ok":true})),
        ["brightness"] => return brightness::run(None),
        ["brightness", direction @ ("up" | "down")] => return brightness::step(*direction == "up"),
        ["brightness", id, level] => return brightness::run(Some((id, level))),
        ["notifications", "list"] => json!({"v":1,"op":"notifications"}),
        ["notifications", "clear"] => json!({"v":1,"op":"clear_notifications"}),
        ["game"] => json!({"v":1,"op":"get"}),
        ["game", mode @ ("on" | "auto" | "off")] => {
            json!({"v":1,"op":"set","key":"preferences","value":{"game_mode":mode}})
        }
        ["performance"] => json!({"v":1,"op":"performance"}),
        ["performance", "top", metric] => return processes::top(metric),
        ["models" | "translate", ..] => {
            // Run the optional language helper in place. Translation reads text from stdin only.
            use std::os::unix::process::CommandExt;
            let error = std::process::Command::new("python3")
                .args(["-IB", "-c", include_str!("languages.py")])
                .args(&args)
                .exec();
            return Err(Error::new("unavailable", format!("Python 3: {error}")));
        }
        ["updates", rest @ ..] => return updates::run(rest),
        ["diagnostics"] => return Ok(diagnostics::report()),
        ["doctor"] => return Ok(session::doctor()),
        [
            action @ ("start" | "stop" | "restart" | "reload" | "status" | "logs"),
            rest @ ..,
        ] if rest.len() <= 1 => return session::manage(action, rest.first().copied()),
        ["launcher", "history"] => json!({"v":1,"op":"history"}),
        ["launcher", "clear"] => json!({"v":1,"op":"clear_history"}),
        ["launcher", "forget", app] => json!({"v":1,"op":"forget_launch","app":app}),
        ["desktop", "get"] => json!({"v":1,"op":"desktop"}),
        [
            "desktop",
            method @ ("open" | "widgets" | "clipboard" | "capture" | "screenshot" | "record"),
        ] => return session::open_ui("desktop", method),
        ["focus", kind @ ("workspace" | "window"), id] => {
            json!({"v":1,"op":"focus","kind":kind,"id":id})
        }
        ["config", "get"] => json!({"v":1,"op":"get"}),
        ["config", "set", key, raw] => {
            let value: Value =
                serde_json::from_str(raw).map_err(|e| Error::new("invalid_json", e))?;
            json!({"v":1,"op":"set","key":key,"value":value})
        }
        _ => {
            return Err(Error::new(
                "usage",
                "Проверьте аргументы команды. Справка — sorae help",
            ));
        }
    };
    let reply = ipc::call(request)?;
    if words.first() == Some(&"game") && reply["ok"] == true {
        let Some(active) = reply["game_active"].as_bool() else {
            return Err(Error::new("unsupported", "Обновите ядро Sorae"));
        };
        return Ok(
            json!({"v":1,"ok":true,"mode":reply["config"]["preferences"]["game_mode"],"active":active,"sources":reply["game_sources"],"returning":reply["game_returning"]}),
        );
    }
    Ok(reply)
}

fn main() -> ExitCode {
    if std::env::args_os().nth(1).as_deref() == Some(std::ffi::OsStr::new("spectrum")) {
        return spectrum::run(&std::env::args().skip(2).collect::<Vec<_>>());
    }
    if std::env::args_os().nth(1).as_deref() == Some(std::ffi::OsStr::new("assistant-shell")) {
        return assistant_shell::run();
    }
    if std::env::args_os().skip(1).eq(["assistant"])
        || std::env::args_os().skip(1).eq(["assistant", "resume"])
    {
        return assistant::run();
    }
    let mut args = std::env::args_os().skip(1);
    if args
        .next()
        .is_some_and(|arg| matches!(arg.to_str(), Some("help" | "--help" | "-h")))
        && args.next().is_none()
    {
        help::print();
        return ExitCode::SUCCESS;
    }
    let reply = execute().unwrap_or_else(ipc::failure);
    println!("{reply}");
    if reply["ok"] == true {
        ExitCode::SUCCESS
    } else {
        ExitCode::FAILURE
    }
}
