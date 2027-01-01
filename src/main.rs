mod activity;
mod ai_options;
mod ai_usage;
mod assistant;
mod assistant_context;
mod assistant_shell;
mod audio;
mod brightness;
mod capture;
mod clipboard;
mod compositor;
mod config;
mod diagnostics;
mod displays;
mod encoding;
mod game;
mod help;
mod i18n;
mod integrations;
mod ipc;
mod island;
mod launcher;
mod layout;
mod login;
mod magnifier_options;
mod night_light;
mod niri;
mod output;
mod output_desktop;
mod output_system;
mod performance;
mod phone;
mod preferences;
mod preset;
mod processes;
mod progress;
mod rebuild;
mod release;
mod session;
mod shelf;
mod spectrum;
mod throne;
mod thumbnails;
mod umbriel;
mod updates;
mod upgrade;
mod wallpaper;
mod wayland;
use crate::i18n as tr;
use config::{Error, Result};
use serde_json::{Value, json};
use std::{
    io::{self, IsTerminal, Write},
    process::{ExitCode, Stdio},
};

fn execute(words: &[&str], human: bool) -> Result<Value> {
    let request = match words {
        ["help" | "--help" | "-h"] | ["help" | "--help" | "-h", "--json"] => {
            return Ok(help::json());
        }
        ["upgrade", args @ ..] => return upgrade::run(args, !human),
        ["ai-usage"] => return Ok(ai_usage::read(ai_usage::Providers::Both)),
        ["ai-usage", "--codex-only"] => return Ok(ai_usage::read(ai_usage::Providers::ChatGpt)),
        ["ai-usage", "--openrouter-only"] => {
            return Ok(ai_usage::read(ai_usage::Providers::OpenRouter));
        }
        ["rebuild"] => return rebuild::run(),
        ["audio", rest @ ..] => return audio::run(rest),
        ["integrations", rest @ ..] => return integrations::run(rest),
        ["rawline", "key"] => return throne::store_key(),
        ["ngate", action] => return session::ngate(action),
        ["login-sync", path, accent, tint] => return login::sync(path, accent, tint),
        ["wallpaper", "list", path] => return wallpaper::gallery(path),
        ["wallpaper", "thumbnails", paths @ ..] => return thumbnails::batch(paths),
        ["shelf", "preview", path] => return shelf::preview(path),
        ["clipboard", "image", path] => return clipboard::image(path),
        ["clipboard", "watch"] => return clipboard::run(),
        ["umbriel", rest @ ..] => return umbriel::settings::run(rest),
        ["effects", "detect"] if compositor::umbriel() => {
            return Ok(json!({"v":1,"ok":true,"biri":false}));
        }
        ["preset" | "startup" | "effects", ..] if compositor::umbriel() => {
            return Err(Error::new("unsupported", tr::CLI_KDL_UNSUPPORTED));
        }
        ["capture", rest @ ..] => return capture::run(rest),
        ["displays", rest @ ..] => return displays::run(rest),
        ["preset", rest @ ..] => return preset::run(rest),
        ["startup", raw] => return preset::startup::run(raw),
        ["open-app", args @ ..] => return preset::startup::open_app(args),
        ["effects", rest @ ..] => return preset::effects::run(rest),
        ["assistant-context", rest @ ..] => return assistant_context::run(rest),
        ["assistant", "toggle"] => return session::open_ui("assistant", "toggle"),
        ["lock"] => return session::open_ui("session", "lock"),
        ["settings"] => return session::open_ui("settings", "open"),
        ["__release", action] => return release::run(action),
        ["core"] if ipc::REVISION.is_some() => return release::run("core"),
        ["core"] => return ipc::run().map(|()| json!({"ok":true})),
        ["brightness"] => return brightness::run(None),
        ["brightness", direction @ ("up" | "down")] => return brightness::step(*direction == "up"),
        ["brightness", id, level] => return brightness::run(Some((id, level))),
        ["notifications", "list"] => json!({"v":1,"op":"notifications"}),
        ["notifications", "clear"] => json!({"v":1,"op":"clear_notifications"}),
        ["game"] => json!({"v":1,"op":"get"}),
        ["magnifier", action] => json!({"v":1,"op":"magnifier","action":action}),
        ["game", mode @ ("on" | "auto" | "off")] => {
            json!({"v":1,"op":"set","key":"preferences","value":{"game_mode":mode}})
        }
        ["performance"] => json!({"v":1,"op":"performance"}),
        ["performance", "top", metric] => return processes::top(metric),
        ["models" | "translate", ..] => {
            use std::os::unix::process::CommandExt;
            let mut helper = std::process::Command::new("python3");
            helper
                .args(["-IB", "-c", include_str!("languages.py")])
                .arg(include_str!("../ui/i18n/ru/services.json"))
                .args(words);
            if !human {
                // Quickshell must be able to cancel the helper directly.
                return Err(Error::new(
                    "unavailable",
                    format!("Python 3: {}", helper.exec()),
                ));
            }
            let result = helper
                .stdin(Stdio::inherit())
                .stderr(Stdio::inherit())
                .output()?;
            return serde_json::from_slice(&result.stdout)
                .map_err(|_| Error::new("language", tr::CLI_LANGUAGE_MODULE_FAILED));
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
        ["progress", args @ ..] => progress::request(args)?,
        ["activity", "get"] => json!({"v":1,"op":"activity_get"}),
        ["activity", "clear"] => json!({"v":1,"op":"activity_clear"}),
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
            return Err(Error::new("usage", tr::CLI_INVALID_ARGUMENTS));
        }
    };
    let reply = ipc::call(request)?;
    if words.first() == Some(&"game") && reply["ok"] == true {
        let Some(active) = reply["game_active"].as_bool() else {
            return Err(Error::new("unsupported", tr::CLI_UPDATE_CORE_REQUIRED));
        };
        return Ok(
            json!({"v":1,"ok":true,"mode":reply["config"]["preferences"]["game_mode"],"active":active,"sources":reply["game_sources"],"returning":reply["game_returning"]}),
        );
    }
    Ok(reply)
}

fn run() -> io::Result<ExitCode> {
    let mut argv = std::env::args_os().skip(1).peekable();
    let mut human = match argv.peek().and_then(|s| s.to_str()) {
        Some("--human") => {
            argv.next();
            true
        }
        Some("--json") => {
            argv.next();
            false
        }
        _ => io::stdout().is_terminal(),
    };
    let raw: Vec<_> = argv.collect();
    let args: Option<Vec<_>> = raw.iter().map(|s| s.to_str()).collect();
    let words = args.as_deref().unwrap_or_default();
    // Streaming protocols are independent of whether stdout is a terminal.
    match words {
        ["__phone", mode] => return Ok(phone::run(mode)),
        ["spectrum", ..] => return Ok(spectrum::run(&words[1..])),
        ["assistant-shell", rest @ ..] => return Ok(assistant_shell::run(rest)),
        ["assistant"] | ["assistant", "resume"] => return Ok(assistant::run(words.len() == 2)),
        ["clipboard", "watch"]
        | ["displays", "preview" | "guard", ..]
        | ["umbriel", "apply" | "guard", ..]
        | ["capture", "freeze" | "record" | "record-region", ..] => human = false,
        ["help" | "--help" | "-h", "--json"] => human = false,
        ["help" | "--help" | "-h"] if human => {
            help::print(io::stdout().lock())?;
            return Ok(ExitCode::SUCCESS);
        }
        _ => {}
    }
    let reply = if args.is_some() {
        execute(words, human)
    } else {
        Err(Error::new("usage", tr::CLI_ARGUMENTS_UTF8))
    }
    .unwrap_or_else(ipc::failure);
    let mut out = io::stdout().lock();
    if human {
        output::write(&mut out, words, &reply)?;
    } else {
        writeln!(out, "{reply}")?;
    }
    Ok(if reply["ok"] == true {
        ExitCode::SUCCESS
    } else {
        ExitCode::FAILURE
    })
}

fn main() -> ExitCode {
    match run() {
        Ok(code) => code,
        Err(e) if e.kind() == io::ErrorKind::BrokenPipe => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!(tr::template!(cli_output_failed), e = e);
            ExitCode::FAILURE
        }
    }
}
