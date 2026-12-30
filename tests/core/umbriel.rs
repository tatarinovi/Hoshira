//! Настоящие процессы Core и CLI. Вместо графического сеанса — два локальных
//! сокета, чтобы заметить и ошибочное обращение к унаследованному Niri.
use super::*;
use std::os::unix::net::UnixListener;

fn connection(listener: &UnixListener) -> BufReader<UnixStream> {
    for _ in 0..400 {
        match listener.accept() {
            Ok((socket, _)) => {
                socket.set_nonblocking(false).unwrap();
                socket
                    .set_read_timeout(Some(Duration::from_secs(2)))
                    .unwrap();
                return BufReader::new(socket);
            }
            Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                thread::sleep(Duration::from_millis(5))
            }
            Err(e) => panic!("{e}"),
        }
    }
    panic!("Umbriel IPC timeout")
}

fn answer(listener: &UnixListener, expected: Value, response: Value) {
    let mut c = connection(listener);
    assert_eq!(recv(&mut c), expected);
    writeln!(c.get_mut(), "{response}").unwrap();
}

fn exchange(
    listener: &UnixListener,
    pairs: Vec<(Value, Value)>,
    call: impl FnOnce() -> Value,
) -> Value {
    thread::scope(|scope| {
        scope.spawn(move || {
            for (request, response) in pairs {
                answer(listener, request, response);
            }
        });
        call()
    })
}

fn cli(s: &Session, args: &[&str]) -> Value {
    let out = s
        .cmd()
        .env("XDG_CURRENT_DESKTOP", "hoshira:Umbriel")
        .env("WAYLAND_DISPLAY", "test")
        .env("NIRI_SOCKET", s.root.join("old.sock"))
        .env("PATH", &s.root)
        .args(args)
        .output()
        .unwrap();
    let reply: Value = serde_json::from_slice(&out.stdout).unwrap();
    assert_eq!(out.status.success(), reply["ok"]);
    reply
}

fn ipc(s: &Session, request: Value) -> Value {
    let mut c = s.connect();
    writeln!(c.get_mut(), "{request}").unwrap();
    recv(&mut c)
}

fn exercise(newer: bool) {
    let mut s = Session::new();
    let old = UnixListener::bind(s.root.join("old.sock")).unwrap();
    old.set_nonblocking(true).unwrap();
    let addr = s.root.join("umbriel-test.sock");
    let listener = UnixListener::bind(&addr).unwrap();
    listener.set_nonblocking(true).unwrap();
    let mut cmd = s.cmd();
    cmd.env("NIRI_SOCKET", s.root.join("old.sock"));
    if newer {
        cmd.env("XDG_CURRENT_DESKTOP", "hoshira:Umbriel")
            .env("WAYLAND_DISPLAY", "test");
    } else {
        cmd.env("UMBRIEL_SOCKET", &addr);
    }
    s.start_with(cmd);
    let mut watch = s.connect();
    writeln!(
        watch.get_mut(),
        "{}",
        json!({"v":1,"op":"watch","desktop":true})
    )
    .unwrap();
    let start = recv(&mut watch);
    assert_eq!(start["compositor"], "umbriel");
    assert!(start["desktop"].is_null());

    let outputs = json!([{"name":"DP-1","model":"Test","position":{"x":-1280,"y":80},
        "logical_size":{"width":1280,"height":720},"active_workspace":"ws-1",
        "scale":1.5,"enabled":true,"powered":false,"adaptive_sync":null,"transform":"normal",
        "modes":[{"width":1920,"height":1080,"refresh_mhz":59940,"current":true}]}]);
    let spaces = json!([
        {"id":"ws-1","index":1,"output":"DP-1","active":true,"focused":true,"focused_window":"A:B"},
        {"id":"ws-2","index":2,"output":"DP-1","active":false,"focused":false,"name":"3","named":true}
    ]);
    let keyboard = json!({"names":["us","ru","de"],"current_index":0});
    let subscribe = || {
        answer(
            &listener,
            json!({"cmd":"actions"}),
            if newer {
                json!({"ok":[{"name":"keyboard-layout-set"}]})
            } else {
                json!({"err":"unknown command"})
            },
        );
        let mut stream = connection(&listener);
        let sub = recv(&mut stream);
        assert_eq!(sub["cmd"], "subscribe");
        for (event, data) in [
            ("overview", json!({"open":false})),
            ("keyboard_layout", keyboard.clone()),
            (
                "windows",
                json!([{"id":"A:B","app_id":"test","workspace":"ws-1","active":true,
                "output":"DP-1","title":"☾","x":-1200,"y":100,"w":340,"h":220}]),
            ),
            ("workspaces", spaces.clone()),
            ("layers", json!([])),
            ("outputs", outputs.clone()),
        ] {
            assert!(sub["events"].as_array().unwrap().contains(&json!(event)));
            writeln!(stream.get_mut(), "{}", json!({"event":event,"data":data})).unwrap();
        }
        if newer {
            answer(
                &listener,
                json!({"cmd":"effects"}),
                json!({"ok":{"cursor":{}}}),
            );
            answer(
                &listener,
                json!({"cmd":"global-shortcuts"}),
                json!({"ok":[]}),
            );
        } else {
            answer(
                &listener,
                json!({"cmd":"effects"}),
                json!({"err":"unknown command"}),
            );
        }
        stream
    };
    let events = subscribe();
    let d = loop {
        let msg = recv(&mut watch);
        assert_eq!(msg["event"], "desktop");
        if !msg["desktop"]["perches"]["DP-1"].is_null() {
            break msg["desktop"].clone();
        }
    };
    assert_eq!(d["perches"]["DP-1"]["x"], 80);
    assert_eq!(d["windows"][0]["native_id"], "A:B");
    assert_eq!(d["windows"][0]["focused"], true);
    assert_eq!(d["keyboard_can_set"], newer);
    assert_eq!(d["casts_ready"], false);
    assert_eq!(d["workspaces"][1]["name"], "3");
    let core = s.call(&["doctor"]);
    assert_eq!(core["core"]["compositor"], "umbriel");
    assert_eq!(core["core"]["desktop_connected"], true);
    assert_eq!(core["core"]["niri"], false);
    assert_eq!(core["core"]["capabilities"]["magnifier"], newer);
    assert_eq!(core["core"]["capabilities"]["biri_effects"], false);
    let id = d["windows"][0]["id"].as_str().unwrap();
    let space = d["workspaces"][1]["id"].as_str().unwrap();
    let focus = json!({"cmd":"action","action":"window-focus","window":"A:B"});
    let ok = json!({"ok":null});
    assert_eq!(
        exchange(&listener, vec![(focus.clone(), ok.clone())], || s
            .call(&["focus", "window", id]))["ok"],
        true
    );
    assert_eq!(
        exchange(&listener, vec![(focus, ok.clone())], || cli(
            &s,
            &["open-app", "TEST", "--focus"]
        ))["window"],
        id
    );
    let activate = if newer {
        json!({"cmd":"workspace-activate","args":["ws-2","DP-1"]})
    } else {
        json!({"cmd":"action","action":"workspace-switch","workspace":2,"output":"DP-1"})
    };
    assert_eq!(
        exchange(
            &listener,
            vec![
                (json!({"cmd":"workspaces"}), json!({"ok":spaces})),
                (activate, ok.clone())
            ],
            || s.call(&["focus", "workspace", space])
        )["ok"],
        true
    );
    let action = if newer {
        json!({"cmd":"action","action":"keyboard-layout-set","index":3})
    } else {
        json!({"cmd":"action","action":"keyboard-layout-next"})
    };
    assert_eq!(
        exchange(
            &listener,
            vec![
                (json!({"cmd":"keyboard-layouts"}), json!({"ok":keyboard})),
                (action, ok.clone())
            ],
            || ipc(
                &s,
                json!({"v":1,"op":"switch_layout","index":if newer {2} else {1}})
            )
        )["ok"],
        true
    );
    assert_eq!(
        exchange(
            &listener,
            vec![(json!({"cmd":"action","action":"dpms-off"}), ok)],
            || ipc(&s, json!({"v":1,"op":"power_monitors","on":false}))
        )["monitors_on"],
        false
    );
    let failed = exchange(
        &listener,
        vec![(
            json!({"cmd":"action","action":"dpms-on"}),
            json!({"err":"busy"}),
        )],
        || ipc(&s, json!({"v":1,"op":"power_monitors","on":true})),
    );
    assert_eq!(failed["ok"], false);
    assert_eq!(failed.get("monitors_on"), Some(&Value::Null));
    let displays = exchange(
        &listener,
        vec![(json!({"cmd":"outputs"}), json!({"ok":outputs}))],
        || cli(&s, &["displays", "list"]),
    );
    assert_eq!(displays["plan"]["DP-1"]["mode"]["refresh_rate"], 59940);
    assert_eq!(displays["outputs"]["DP-1"]["powered"], false);
    assert_eq!(displays["plan"]["DP-1"]["x"], -1280);
    assert_eq!(displays["plan"]["DP-1"]["scale"], 1.5);
    drop(events);
    assert!(recv(&mut watch)["desktop"].is_null());
    let _again = subscribe();
    let fresh = recv(&mut watch);
    assert_eq!(fresh["capabilities"]["magnifier"], newer);
    assert_ne!(fresh["desktop"]["windows"][0]["id"], id);
    assert_eq!(s.call(&["focus", "window", id])["ok"], false);
    assert!(old.accept().is_err());
}

#[test]
fn stable() {
    exercise(false);
}

#[test]
fn main_capabilities() {
    exercise(true);
}

#[test]
fn no_kdl_or_window_capture() {
    let mut s = Session::new();
    let mut cmd = s.cmd();
    cmd.env("XDG_SESSION_DESKTOP", "umbriel");
    s.start_with(cmd);
    assert_eq!(s.call(&["desktop", "get"])["compositor"], "umbriel");
    for args in [
        &["preset", "get"][..],
        &["effects", "get"],
        &["startup", "{}"],
        &["displays", "preview", "{}"],
        &["displays", "profiles", "delete", "one"],
        &["open-app", "test", "--workspace", "main"],
        &["capture", "record", "@window", "false"],
        &["integrations", "preview", "system"],
        &["integrations", "preview", "frame"],
    ] {
        assert_eq!(cli(&s, args)["error"]["code"], "unsupported", "{args:?}");
    }
    assert_eq!(cli(&s, &["effects", "detect"])["biri"], false);
    assert_eq!(
        s.call(&[
            "config",
            "set",
            "preferences",
            r#"{"integrations":{"system":true,"frame":true}}"#
        ])["ok"],
        true
    );
    assert_eq!(cli(&s, &["integrations", "sync"])["ok"], true);
    let magnifier = s
        .command_for(env!("CARGO_BIN_EXE_hoshira-magnifier"))
        .env("XDG_CURRENT_DESKTOP", "umbriel")
        .arg("tap")
        .output()
        .unwrap();
    assert!(!magnifier.status.success());
    assert!(!s.root.join("hoshira-magnifier-state").exists());
    assert!(!s.root.join(".config/niri").exists());
}
