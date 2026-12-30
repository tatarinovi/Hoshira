use super::*;

fn patch(s: &Session, data: Value) -> Value {
    s.call(&["config", "set", "preferences", &data.to_string()])
}

fn action(s: &Session, action: &str) -> Value {
    let mut c = s.connect();
    writeln!(
        c.get_mut(),
        "{}",
        json!({"v":1,"op":"night_light","action":action})
    )
    .unwrap();
    recv(&mut c)
}

#[test]
fn migration_validation_and_persistence() {
    let mut s = Session::new();
    s.start();
    let initial = s.call(&["config", "get"]);
    let prefs = &initial["config"]["preferences"];
    assert_eq!(prefs["night_mode"], "off");
    assert_eq!(prefs["night_filter"], "warm");
    assert_eq!(prefs["night_kelvin"], 4500);
    assert_eq!(initial["night_light"]["active"], false);
    let mut old = initial["config"].clone();
    old["preferences"]
        .as_object_mut()
        .unwrap()
        .retain(|key, _| !key.starts_with("night_"));
    s.stop();
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    assert_eq!(s.call(&["config", "get"]), initial);
    for bad in [
        json!({"night_mode":"auto"}),
        json!({"night_filter":"invert"}),
        json!({"night_kelvin":2499}),
        json!({"night_kelvin":6501}),
        json!({"night_kelvin":3000.1}),
        json!({"night_start":1440}),
        json!({"night_end":-1}),
        json!({"night_start":10,"night_end":10}),
        json!({"night_transition":61}),
    ] {
        assert_eq!(patch(&s, bad)["error"]["code"], "invalid_value");
    }
    assert_eq!(action(&s, "oops")["error"]["code"], "invalid_request");
    assert_eq!(fs::read_to_string(s.path()).unwrap(), old.to_string());
    let saved = patch(
        &s,
        json!({"night_filter":"mono","night_kelvin":2500,"night_start":0,"night_end":1439,"night_transition":60}),
    );
    assert_eq!(saved["changed"], true);
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"], saved["config"]);
}

#[test]
fn shared_status_and_temporary_toggle() {
    let mut s = Session::new();
    s.start();
    let mut watcher = s.connect();
    writeln!(
        watcher.get_mut(),
        "{}",
        json!({"v":1,"op":"watch","desktop":true})
    )
    .unwrap();
    let initial = recv(&mut watcher);
    assert_eq!(initial["night_light"]["active"], false);
    assert_eq!(
        action(&s, "toggle")["config"]["preferences"]["night_mode"],
        "on"
    );
    let change = recv(&mut watcher);
    assert_eq!(change["event"], "changed");
    assert_eq!(change["night_light"]["active"], true);
    let failure = recv(&mut watcher);
    assert_eq!(failure["event"], "night_light");
    assert_eq!(failure["night_light"]["applied"], false);
    assert!(!failure["night_light"]["error"].as_str().unwrap().is_empty());
    assert_eq!(
        s.call(&["config", "get"])["night_light"],
        failure["night_light"]
    );
    assert_eq!(action(&s, "toggle")["night_light"], initial["night_light"]);
    assert_eq!(recv(&mut watcher)["night_light"], initial["night_light"]);

    let scheduled = patch(&s, json!({"night_mode":"schedule","night_transition":0}));
    let bytes = fs::read(s.path()).unwrap();
    let active = scheduled["night_light"]["active"].as_bool().unwrap();
    let toggle = action(&s, "toggle");
    assert_eq!(toggle["night_light"]["override"], true);
    assert_eq!(toggle["night_light"]["active"], !active);
    let resume = action(&s, "resume");
    assert_eq!(resume["night_light"]["override"], false);
    assert_eq!(resume["night_light"]["active"], active);
    assert_eq!(fs::read(s.path()).unwrap(), bytes);
}

#[test]
fn biri_does_not_toggle_again_after_a_core_restart() {
    use std::os::unix::net::UnixListener;
    let mut s = Session::new();
    let path = s.root.join(format!("niri.{}.sock", std::process::id()));
    let listener = UnixListener::bind(&path).unwrap();
    listener.set_nonblocking(true).unwrap();
    for (name, response) in [
        ("pacman", "biri"),
        ("niri", r#"{"cli":"test","compositor":"test"}"#),
    ] {
        let bin = s.root.join(name);
        fs::write(&bin, format!("#!/bin/sh\necho '{response}'\n")).unwrap();
        fs::set_permissions(&bin, fs::Permissions::from_mode(0o700)).unwrap();
    }
    let request = |expected: Value| {
        let mut stream = (0..200)
            .find_map(|_| {
                if let Ok((c, _)) = listener.accept() {
                    c.set_read_timeout(Some(Duration::from_secs(2))).unwrap();
                    return Some(BufReader::new(c));
                }
                thread::sleep(Duration::from_millis(10));
                None
            })
            .expect("Нет запроса Niri");
        assert_eq!(recv(&mut stream), expected);
        writeln!(stream.get_mut(), "{}", json!({"Ok":"Handled"})).unwrap();
        stream
    };
    let start = |session: &mut Session| {
        let mut cmd = session.cmd();
        cmd.current_dir(&session.root)
            .env("PATH", ".")
            .env("NIRI_SOCKET", &path);
        session.start_with(cmd);
        request(json!("EventStream"))
    };
    let toggle = json!({"Action":{"ToggleHardwareGrayscale":{}}});
    let events = start(&mut s);
    patch(&s, json!({"night_mode":"on","night_filter":"mono"}));
    request(toggle.clone());
    let applied = |session: &Session| {
        for _ in 0..100 {
            let reply = session.call(&["config", "get"]);
            if reply["night_light"]["backend"] == "ctm" {
                return;
            }
            thread::sleep(Duration::from_millis(10));
        }
        panic!("Не подтверждена команда Biri")
    };
    applied(&s);
    s.stop();
    drop(events);
    let _events = start(&mut s);
    applied(&s);
    assert!(listener.accept().is_err());
    action(&s, "toggle");
    request(toggle);
    for _ in 0..100 {
        if !s.root.join("hoshira-night-biri").exists() {
            return;
        }
        thread::sleep(Duration::from_millis(10));
    }
    panic!("Не сброшен фильтр Biri")
}
