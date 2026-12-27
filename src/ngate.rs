// NGate owns the tunnel. Only the transient user unit started by Sorae is controlled here.
use crate::config::{self, Error, Result};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    fs::{self, OpenOptions},
    io::{BufRead, Read, Seek, Write},
    os::unix::{fs::OpenOptionsExt, process::CommandExt},
    path::PathBuf,
    process::{Command, Stdio},
};

const UNIT: &str = "sorae-ngate.service";
#[derive(Default, Deserialize, Serialize)]
struct Profile {
    url: String,
    login: String,
    #[serde(default, skip_serializing)]
    password: String,
}
fn invalid() -> Error {
    Error::new(
        "invalid_value",
        "Проверьте HTTPS-адрес шлюза, логин и пароль NGate",
    )
}
fn key_error() -> Error {
    Error::new(
        "secret_service",
        "Откройте хранилище паролей и сохраните данные NGate заново",
    )
}
fn client() -> Result<PathBuf> {
    Ok(config::absolute("HOME")
        .ok_or_else(invalid)?
        .join(".local/lib/sorae/ngate/ngateconsoleclient"))
}
fn runtime() -> Result<PathBuf> {
    config::absolute("XDG_RUNTIME_DIR")
        .ok_or_else(|| Error::new("environment", "Нет XDG_RUNTIME_DIR"))
}
fn profile() -> Result<Profile> {
    let path = config::config_path()?.with_file_name("ngate.json");
    if !path.try_exists()? {
        return Ok(Profile::default());
    }
    let mut p: Profile = serde_json::from_slice(&fs::read(path)?).map_err(|_| invalid())?;
    p.password.clear();
    p.validate()?;
    Ok(p)
}
impl Profile {
    fn validate(&self) -> Result<()> {
        let host = self.url.strip_prefix("https://").ok_or_else(invalid)?;
        if host.is_empty()
            || host.len() > 253
            || !host.split('.').all(|part| {
                !part.is_empty()
                    && part.len() <= 63
                    && part.bytes().all(|c| c.is_ascii_alphanumeric() || c == b'-')
            })
            || self.login.len() > 512
            || self.password.len() > 4096
            || self
                .login
                .chars()
                .chain(self.password.chars())
                .any(char::is_control)
        {
            return Err(invalid());
        }
        Ok(())
    }
    fn secret(&self, save: bool) -> Result<String> {
        if self.login.is_empty() {
            return Err(invalid());
        }
        // KDE may advertise only its activation alias until the first wallet request.
        let _ = Command::new("busctl")
            .args([
                "--user",
                "--timeout=5s",
                "call",
                "org.freedesktop.DBus",
                "/org/freedesktop/DBus",
                "org.freedesktop.DBus",
                "StartServiceByName",
                "su",
                "org.kde.secretservicecompat",
                "0",
            ])
            .output();
        let mut cmd = Command::new("timeout");
        cmd.args(["45", "secret-tool"]);
        if save {
            cmd.args(["store", "--label=Sorae NGate"]);
        } else {
            cmd.arg("lookup");
        }
        let mut child = cmd
            .args([
                "application",
                "sorae-ngate",
                "gateway",
                &self.url,
                "account",
                &self.login,
            ])
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
            .map_err(|_| key_error())?;
        if save {
            child
                .stdin
                .take()
                .unwrap()
                .write_all(self.password.as_bytes())?;
        }
        let result = child.wait_with_output()?;
        if !result.status.success() {
            return Err(key_error());
        }
        let value = String::from_utf8(result.stdout).map_err(|_| key_error())?;
        let value = value.strip_suffix('\n').unwrap_or(&value).to_owned();
        if !save && (value.is_empty() || value.chars().any(char::is_control)) {
            return Err(key_error());
        }
        Ok(value)
    }
}
fn save() -> Result<()> {
    let mut line = String::new();
    std::io::stdin().lock().take(16384).read_line(&mut line)?;
    let mut p: Profile = serde_json::from_str(&line).map_err(|_| invalid())?;
    p.url = p.url.trim().trim_end_matches('/').to_ascii_lowercase();
    p.login = p.login.trim().to_owned();
    p.validate()?;
    let path = config::config_path()?.with_file_name("ngate.json");
    fs::create_dir_all(path.parent().unwrap())?;
    if !p.password.is_empty() {
        p.secret(true)?;
    } else if !p.login.is_empty() {
        return Err(invalid());
    }
    config::replace(&path, &serde_json::to_vec(&p).unwrap())
}
fn quote(value: &str) -> String {
    format!("\"{}\"", value.replace('\\', "\\\\").replace('"', "\\\""))
}
fn tunnels() -> Result<Vec<String>> {
    let output = Command::new("ip")
        .args(["-j", "address", "show", "up"])
        .output()?;
    let links: Vec<Value> = serde_json::from_slice(&output.stdout)
        .map_err(|_| Error::new("network", "Не удалось проверить интерфейсы"))?;
    Ok(links
        .iter()
        .filter_map(|link| {
            let name = link["ifname"].as_str()?;
            (name.starts_with("tun")
                && link["addr_info"]
                    .as_array()?
                    .iter()
                    .any(|a| a["scope"] == "global"))
            .then(|| name.to_owned())
        })
        .collect())
}
fn launch(p: &Profile) -> Result<Value> {
    let password = p.secret(false)?;
    let dir = runtime()?;
    // Unlink before writing. The NGate INI is read through inherited stdin only.
    let path = dir.join(format!("sorae-ngate-{}.ini", std::process::id()));
    let mut input = OpenOptions::new()
        .read(true)
        .write(true)
        .create_new(true)
        .mode(0o600)
        .open(&path)?;
    fs::remove_file(&path)?;
    writeln!(
        input,
        "url={}\nusername={}\npassword={}",
        p.url,
        quote(&p.login),
        quote(&password)
    )?;
    input.rewind()?;
    let before = tunnels()?;
    config::replace(
        &dir.join("sorae-ngate.json"),
        &serde_json::to_vec(&before).unwrap(),
    )?;
    Err(Command::new(client()?)
        .env("LD_LIBRARY_PATH", "/opt/cprocsp/lib/amd64")
        .args(["-N", "-c", "/proc/self/fd/0", "-l", "/dev/null"])
        .stdin(input)
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .exec()
        .into())
}
pub fn run(action: &str) -> Result<Value> {
    if action == "save" {
        save()?;
    }
    let p = profile()?;
    let available = client()?.is_file();
    match action {
        "worker" => return launch(&p),
        "connect" => {
            if !available || p.login.is_empty() {
                return Err(invalid());
            }
            let result = Command::new("systemd-run")
                .args([
                    "--user",
                    "--quiet",
                    "--collect",
                    "--unit",
                    UNIT,
                    "--property=KillSignal=SIGINT",
                    "--property=TimeoutStopSec=6",
                    "--property=LimitCORE=0",
                ])
                .arg(std::env::current_exe()?)
                .args(["ngate", "worker"])
                .output()?;
            if !result.status.success() {
                return Err(Error::new("start", "Не удалось запустить NGate"));
            }
        }
        "disconnect" => {
            if !Command::new("systemctl")
                .args(["--user", "stop", UNIT])
                .output()?
                .status
                .success()
            {
                return Err(Error::new("stop", "Не удалось остановить NGate"));
            }
        }
        "save" | "status" => {}
        _ => return Err(Error::new("usage", "ngate save|status|connect|disconnect")),
    }
    let running = available
        && Command::new("systemctl")
            .args(["--user", "is-active", "--quiet", UNIT])
            .status()?
            .success();
    let active = if running {
        let before: Vec<String> = fs::read(runtime()?.join("sorae-ngate.json"))
            .ok()
            .and_then(|b| serde_json::from_slice(&b).ok())
            .unwrap_or_default();
        tunnels()?.iter().any(|name| !before.contains(name))
    } else {
        false
    };
    Ok(
        json!({"v":1,"ok":true,"available":available,"url":p.url,"login":p.login,"running":running,"active":active}),
    )
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn ngate_profile() {
        let mut p = Profile {
            url: "https://vpn.example.org".into(),
            login: "user".into(),
            password: "a;b".into(),
        };
        assert!(p.validate().is_ok());
        assert_eq!(
            serde_json::to_value(&p).unwrap(),
            json!({"url":p.url,"login":p.login})
        );
        assert_eq!(quote(r#"a\b"c;"#), r#""a\\b\"c;""#);
        for bad in [
            "http://vpn",
            "https://a@b",
            "https://a\npassword=x",
            "https://a/b",
        ] {
            p.url = bad.into();
            assert!(p.validate().is_err());
        }
    }
}
