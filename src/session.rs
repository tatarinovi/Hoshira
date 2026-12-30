//! Local CLI only. Never accept service operations through the core socket.
use crate::{
    config::{Error, Result, absolute},
    ipc,
};
use serde_json::{Value, json};
use std::process::Command;

fn run(program: &str, args: &[&str]) -> Result<String> {
    let output = Command::new(program)
        .args(args)
        .output()
        .map_err(|e| Error::new("session", format!("{program}: {e}")))?;
    if !output.status.success() {
        return Err(Error::new(
            "session",
            format!(
                "{program} ({}): {}",
                output.status,
                String::from_utf8_lossy(&output.stderr).trim()
            ),
        ));
    }
    Ok(String::from_utf8_lossy(&output.stdout).trim().to_owned())
}

fn qt_version(line: &str) -> Option<Value> {
    let (runtime, built) = line
        .strip_prefix("Qt: ")?
        .trim_end_matches(')')
        .split_once(" (built against ")?;
    Some(json!({"runtime":runtime,"built":built,"compatible":runtime==built}))
}

fn version(binary: &str) -> Value {
    let Ok(data) = run(binary, &["-Vv"]) else {
        return Value::Null;
    };
    json!({"binary":binary,"version":data.lines().find_map(|s|s.strip_prefix("Quickshell: ")).and_then(|v|v.split_whitespace().next()),"qt":data.lines().find_map(qt_version)})
}

// Inspect the application's portal without activating it or requesting a stream.
fn screencast_portal() -> Option<bool> {
    let data = run(
        "busctl",
        &[
            "--user",
            "--timeout=1s",
            "--auto-start=no",
            "--json=short",
            "call",
            "org.freedesktop.portal.Desktop",
            "/org/freedesktop/portal/desktop",
            "org.freedesktop.DBus.Introspectable",
            "Introspect",
        ],
    )
    .ok()?;
    let reply: Value = serde_json::from_str(&data).ok()?;
    let xml = reply["data"][0].as_str()?;
    Some(xml.contains(r#"<interface name="org.freedesktop.portal.ScreenCast""#))
}

pub fn doctor() -> Value {
    let mut reply = ipc::call(json!({"v":1,"op":"doctor"})).unwrap_or_else(ipc::failure);
    let managed = absolute("HOME")
        .map(|p| p.join(".local/lib/hoshira/quickshell"))
        .filter(|p| p.is_file());
    let mut tools = json!({});
    for tool in [
        if crate::compositor::umbriel() {
            "umbriel"
        } else {
            "niri"
        },
        "quickshell",
        "wpctl",
        "pw-record",
        "opencode",
        "nmcli",
        "bluetoothctl",
        "ddcutil",
        "powerprofilesctl",
        "busctl",
        "systemctl",
        "journalctl",
    ] {
        tools[tool] = json!(std::env::var_os("PATH").is_some_and(|paths| {
            std::env::split_paths(&paths).any(|p| p.join(tool).is_file())
        }));
    }
    let mut services = json!({});
    for (bus, name) in [
        ("--system", "org.bluez"),
        ("--system", "org.freedesktop.NetworkManager"),
        ("--system", "org.freedesktop.UPower"),
        ("--user", "org.freedesktop.Notifications"),
        ("--user", "org.gnome.Mutter.ScreenCast"),
    ] {
        services[name] = json!(
            run(
                "busctl",
                &[
                    bus,
                    "--timeout=1s",
                    "call",
                    "org.freedesktop.DBus",
                    "/org/freedesktop/DBus",
                    "org.freedesktop.DBus",
                    "NameHasOwner",
                    "s",
                    name
                ]
            )
            .ok()
            .map(|s| s == "b true")
        );
    }
    if reply["ok"] == true {
        let api = reply["core"]["ui_api"].as_u64().unwrap_or_default();
        let ui = crate::release::installed_ui_api();
        let matched = api == u64::from(ipc::UI_API)
            && ipc::REVISION
                .is_none_or(|rev| reply["core"]["revision"] == rev && ui == Some(ipc::UI_API));
        reply["compatibility"] = json!({"cli_api":ipc::UI_API,"core_api":api,
            "ui_api":ui,"cli_revision":ipc::REVISION,"matched":matched});
    }
    reply["environment"] = json!({"wayland":std::env::var("WAYLAND_DISPLAY").ok(),"tools":tools,"services":services,
       "screencast_portal":screencast_portal(),
       "quickshell":version("quickshell"),"managed_quickshell":managed.as_ref().and_then(|p|p.to_str()).map(version)});
    reply
}

pub fn manage(action: &str, target: Option<&str>) -> Result<Value> {
    let units: &[&str] = match (action, target) {
        ("reload", None | Some("ui")) => &["hoshira-ui.service"],
        ("reload", _) => return Err(Error::new("usage", "Only the UI supports reload")),
        (_, None) => &["hoshira-core.service", "hoshira-ui.service"],
        (_, Some("core")) => &["hoshira-core.service"],
        (_, Some("ui")) => &["hoshira-ui.service"],
        _ => return Err(Error::new("usage", "Expected core or ui")),
    };
    let mut reply = json!({"ok":true,"v":1,"action":action,"units":units});
    match action {
        "logs" => {
            let mut args = vec!["--user", "--no-pager", "-n", "50", "-o", "short-iso"];
            for unit in units {
                args.extend(["-u", unit]);
            }
            reply["lines"] = json!(run("journalctl", &args)?.lines().collect::<Vec<_>>());
        }
        "status" => {
            let mut states = json!({});
            for unit in units {
                let data = run(
                    "systemctl",
                    &[
                        "--user",
                        "show",
                        "-p",
                        "LoadState,ActiveState,SubState,MainPID,Result",
                        unit,
                    ],
                )?;
                let mut state = json!({});
                for line in data.lines() {
                    if let Some((key, value)) = line.split_once('=') {
                        state[key] = json!(value);
                    }
                }
                states[unit] = state;
            }
            reply["services"] = states;
            reply["connected"] =
                json!(ipc::call(json!({"v":1,"op":"doctor"})).is_ok_and(|v| v["ok"] == true));
        }
        "start" | "stop" | "restart" | "reload" => {
            if matches!(action, "start" | "restart") {
                crate::release::prepare(action == "restart" && target != Some("ui"))?;
            }
            let mut args = vec!["--user", action];
            args.extend_from_slice(units);
            let transfer = if action == "restart" && target != Some("ui") {
                ipc::Transfer::prepare()?
            } else {
                None
            };
            run("systemctl", &args)?;
            if let Some(transfer) = transfer {
                reply["transferred"] = json!(transfer.deliver()?);
            }
        }
        _ => return Err(Error::new("usage", "Unknown service operation")),
    }
    Ok(reply)
}

fn call_ui(target: &str, method: &str) -> Result<String> {
    let dir = absolute("HOME")
        .ok_or_else(|| Error::new("environment", "Missing HOME"))?
        .join(".local/lib/hoshira");
    let program = dir.join("quickshell");
    let ui = dir.join("ui").canonicalize()?;
    let utf8 = |p: &std::path::Path| {
        p.to_str()
            .map(String::from)
            .ok_or_else(|| Error::new("environment", "Expected UTF-8 session path"))
    };
    run(
        &utf8(&program)?,
        &["ipc", "-p", &utf8(&ui)?, "call", target, method],
    )
}

pub fn open_ui(target: &str, method: &str) -> Result<Value> {
    call_ui(target, method)?;
    Ok(json!({"ok":true,"v":1}))
}

pub fn ngate(action: &str) -> Result<Value> {
    let method = match action {
        "status" | "open" => action,
        "connect" => "connectVpn",
        "disconnect" => "disconnectVpn",
        _ => return Err(Error::new("usage", "ngate status|open|connect|disconnect")),
    };
    let reply: Value = serde_json::from_str(&call_ui("ngate", method)?)
        .map_err(|_| Error::new("session", "Обновите интерфейс Hoshira"))?;
    if reply["ok"] != true {
        return Err(Error::new(
            "ngate",
            "Проверьте состояние графического клиента NGate",
        ));
    }
    Ok(reply)
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn compatibility() {
        assert_eq!(
            qt_version("Qt: 6.12.1 (built against 6.12.0)").unwrap()["compatible"],
            false
        );
        assert_eq!(
            qt_version("Qt: 6.12.1 (built against 6.12.1)").unwrap()["compatible"],
            true
        );
        assert!(qt_version("unknown").is_none());
    }
}
