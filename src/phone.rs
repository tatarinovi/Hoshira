// Local client for Trendorin/yami-connect v4.0.1 src/ipc.rs and hub.rs.
// The daemon alone owns credentials, pairing, LAN traffic and device state.
use serde_json::{Value, json};
use std::io::{self, BufRead, BufReader, Read, Write};
use std::os::unix::{
    fs::{FileTypeExt, MetadataExt},
    net::UnixStream,
};
use std::{env, fs, net::IpAddr, path::PathBuf, process::ExitCode, time::Duration};

fn socket() -> io::Result<UnixStream> {
    let uid = fs::metadata("/proc/self")?.uid();
    let dir = env::var_os("XDG_RUNTIME_DIR")
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from(format!("/run/user/{uid}")));
    let file = dir.join("hoshira-connect.sock");
    let home = fs::symlink_metadata(&dir)?;
    let meta = fs::symlink_metadata(&file)?;
    if !dir.is_absolute()
        || !home.is_dir()
        || home.uid() != uid
        || home.mode() & 0o077 != 0
        || !meta.file_type().is_socket()
        || meta.uid() != uid
        || meta.mode() & 0o077 != 0
    {
        return Err(io::ErrorKind::PermissionDenied.into());
    }
    let socket = UnixStream::connect(file)?;
    socket.set_read_timeout(Some(Duration::from_secs(5)))?;
    socket.set_write_timeout(Some(Duration::from_secs(5)))?;
    Ok(socket)
}

fn read(reader: &mut impl BufRead) -> io::Result<Value> {
    let mut buf = Vec::new();
    reader
        .take(4 * 1024 * 1024 + 1)
        .read_until(b'\n', &mut buf)?;
    if buf.last() != Some(&b'\n') {
        return Err(io::ErrorKind::InvalidData.into());
    }
    Ok(serde_json::from_slice(&buf)?)
}

fn valid(id: &str) -> bool {
    (32..=38).contains(&id.len())
        && id
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, b'-' | b'_'))
}

fn devices(state: &Value) -> Option<Value> {
    if state["v"] != 1 {
        return None;
    }
    let restricted = state["hoshiraRestricted"] == 1;
    let list:Vec<_>=state["devices"].as_array()?.iter().filter_map(|dev|{
        let id=dev["id"].as_str().filter(|id|valid(id))?;
        let name:String=dev["name"].as_str()?.chars().filter(|c|!c.is_control() && !matches!(c,'\u{202a}'..='\u{202e}'|'\u{2066}'..='\u{2069}')).take(64).collect();
        let paired=dev["paired"]==true;
        let online=dev["online"]==true;
        let code=dev["code"].as_str().filter(|v| restricted && !paired && online && dev["pairing"]=="incoming"
            && v.len()==8 && v.bytes().all(|b|b.is_ascii_hexdigit())).unwrap_or_default();
        let capabilities:Vec<_>=["ring","clip","browse","share","media"].into_iter()
            .filter(|k|dev["can"][k]==true).collect();
        let charge=dev["battery"]["charge"].as_u64().filter(|v|paired && online && *v<=100);
        let charging=dev["battery"]["charging"].as_bool().filter(|_|charge.is_some());
        let signal=dev["signal"]["strength"].as_u64().filter(|v|paired && online && *v<=4);
        Some(json!({"id":id,"name":name,"paired":paired,"online":online,"code":code,"can":capabilities,"charge":charge,"charging":charging,"signal":signal}))
    }).take(128).collect();
    Some(json!({"devices":list,"restricted":restricted}))
}

fn action(state: &Value, input: &Value) -> Option<Value> {
    let name = input["cmd"].as_str()?;
    let id = input["dev"].as_str().unwrap_or_default();
    let data = devices(state)?;
    if data["restricted"] != true {
        return None;
    }
    match name {
        "announce" => return Some(json!({"cmd":"announce"})),
        "connect" => {
            let addr: IpAddr = input["addr"].as_str()?.parse().ok()?;
            let local = match addr {
                IpAddr::V4(v) => v.is_private() || v.is_link_local(),
                IpAddr::V6(_) => false, // v4.0.1 announces only over IPv4.
            };
            return local.then(|| json!({"cmd":"connect","addr":addr.to_string()}));
        }
        _ => {}
    }
    let dev = data["devices"].as_array()?.iter().find(|d| d["id"] == id)?;
    let online = dev["online"] == true && dev["paired"] == true;
    match name {
        "poke" if online => {}
        "ring" if online && dev["can"].as_array()?.iter().any(|v| v == "ring") => {}
        "unpair" if dev["paired"] == true => {}
        "reject" if dev["code"] != "" => {}
        "hoshira-confirm" if dev["code"] != "" && dev["code"] == input["code"] => {
            return Some(json!({"cmd":name,"dev":id,"code":dev["code"]}));
        }
        _ => return None,
    }
    Some(json!({"cmd":name,"dev":id}))
}

fn serve(mode: &str) -> io::Result<()> {
    let mut stream = BufReader::new(socket()?);
    if mode == "watch" {
        writeln!(stream.get_mut(), "{}", json!({"cmd":"watch"}))?;
        loop {
            let state = read(&mut stream)?;
            let safe = devices(&state).ok_or(io::ErrorKind::InvalidData)?;
            writeln!(io::stdout(), "{safe}")?;
            stream.get_mut().set_read_timeout(None)?;
        }
    }
    if mode != "action" {
        return Err(io::ErrorKind::InvalidInput.into());
    }
    let input = read(&mut io::stdin().lock())?;
    writeln!(stream.get_mut(), "{}", json!({"cmd":"state"}))?;
    let reply = read(&mut stream)?;
    let request = action(&reply["state"], &input).ok_or(io::ErrorKind::PermissionDenied)?;
    writeln!(stream.get_mut(), "{request}")?;
    if read(&mut stream)?["ok"] != true {
        return Err(io::ErrorKind::InvalidData.into());
    }
    Ok(())
}

pub fn run(mode: &str) -> ExitCode {
    match serve(mode) {
        Ok(()) => ExitCode::SUCCESS,
        Err(_) => ExitCode::FAILURE,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn only_confirm_current_request_on_restricted_service() {
        let id = "abcdef0123456789abcdef0123456789";
        let mut state = json!({"v":1,"devices":[{"id":id,"online":true,"name":"Phone","pairing":"incoming","code":"1234ABCD","notes":["PRIVATE"]}]});
        let mut req = json!({"cmd":"hoshira-confirm","dev":id,"code":"1234ABCD"});
        assert!(action(&state, &req).is_none());
        assert!(!devices(&state).unwrap().to_string().contains("PRIVATE"));
        state["hoshiraRestricted"] = json!(1);
        assert_eq!(action(&state, &req), Some(req.clone()));
        req["code"] = json!("1234FFFF");
        assert!(action(&state, &req).is_none());
        state["devices"][0]["battery"] = json!({"charge":0,"charging":true});
        state["devices"][0]["signal"] = json!({"strength":3});
        let hidden = devices(&state).unwrap();
        for key in ["charge", "charging", "signal"] {
            assert!(hidden["devices"][0][key].is_null());
        }
        state["devices"][0]["paired"] = json!(true);
        let trusted = devices(&state).unwrap();
        assert_eq!(trusted["devices"][0]["charging"], true);
        assert_eq!(trusted["devices"][0]["signal"], 3);
        for cmd in [
            "send",
            "text",
            "clip",
            "accept",
            "pair",
            "reload",
            "quit",
            "ring",
            "notes-clear",
        ] {
            assert!(action(&state, &json!({"cmd":cmd,"dev":id})).is_none());
        }
        assert!(action(&state, &json!({"cmd":"poke","dev":id})).is_some());
        assert!(action(&state, &json!({"cmd":"connect","addr":"8.8.8.8"})).is_none());
    }
}
