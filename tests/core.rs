use serde_json::{Value, json};
use std::{
    fs,
    io::{BufRead, BufReader, Write},
    os::unix::{
        fs::{DirBuilderExt, PermissionsExt},
        net::UnixStream,
    },
    path::PathBuf,
    process::{Child, Command},
    thread,
    time::Duration,
};

struct Session {
    root: PathBuf,
    child: Option<Child>,
}

impl Session {
    fn new() -> Self {
        let root = PathBuf::from(format!(
            "/tmp/hoshira-{}-{}",
            std::process::id(),
            thread::current().name().unwrap()
        ));
        fs::DirBuilder::new().mode(0o700).create(&root).unwrap();
        Self { root, child: None }
    }
    fn cmd(&self) -> Command {
        self.command_for(env!("CARGO_BIN_EXE_hoshira"))
    }
    fn command_for(&self, program: impl AsRef<std::ffi::OsStr>) -> Command {
        let mut cmd = Command::new(program);
        cmd.env("HOME", &self.root)
            .env_remove("XDG_STATE_HOME")
            .env_remove("WAYLAND_DISPLAY")
            .env_remove("NIRI_SOCKET")
            .env_remove("UMBRIEL_SOCKET")
            .env_remove("XDG_CURRENT_DESKTOP")
            .env_remove("XDG_SESSION_DESKTOP")
            .env(
                "DBUS_SESSION_BUS_ADDRESS",
                "unix:path=/nonexistent/hoshira-test",
            )
            .env(
                "DBUS_SYSTEM_BUS_ADDRESS",
                "unix:path=/nonexistent/hoshira-test",
            )
            .env("XDG_RUNTIME_DIR", &self.root)
            .env("XDG_CONFIG_HOME", "relative");
        cmd
    }
    fn call(&self, args: &[&str]) -> Value {
        let out = self.cmd().args(args).output().unwrap();
        let v: Value = serde_json::from_slice(&out.stdout).unwrap();
        assert_eq!(v["ok"], out.status.success());
        v
    }
    fn start(&mut self) {
        self.start_with(self.cmd());
    }
    fn start_with(&mut self, mut cmd: Command) {
        self.child = Some(cmd.arg("core").spawn().unwrap());
        for _ in 0..100 {
            assert!(self.child.as_mut().unwrap().try_wait().unwrap().is_none());
            if self.call(&["doctor"])["ok"] == true {
                return;
            }
            thread::sleep(Duration::from_millis(10));
        }
        panic!("core startup timeout")
    }
    fn stop(&mut self) {
        if let Some(mut child) = self.child.take() {
            let _ = child.kill();
            child.wait().unwrap();
        }
    }
    fn path(&self) -> PathBuf {
        self.root.join(".config/hoshira/config.json")
    }
    fn connect(&self) -> BufReader<UnixStream> {
        let stream = UnixStream::connect(self.root.join("hoshira.sock")).unwrap();
        stream
            .set_read_timeout(Some(Duration::from_secs(2)))
            .unwrap();
        BufReader::new(stream)
    }
}
impl Drop for Session {
    fn drop(&mut self) {
        self.stop();
        fs::remove_dir_all(&self.root).unwrap();
    }
}

fn recv(client: &mut BufReader<UnixStream>) -> Value {
    let mut line = String::new();
    client.read_line(&mut line).unwrap();
    serde_json::from_str(&line).unwrap()
}

#[test]
fn watch_after_cli_replacement() {
    let mut s = Session::new();
    let installed = s.root.join("hoshira");
    let update = s.root.join("update");
    fs::copy(env!("CARGO_BIN_EXE_hoshira"), &installed).unwrap();
    s.start_with(s.command_for(&installed));
    fs::copy(env!("CARGO_BIN_EXE_hoshira"), &update).unwrap();
    fs::rename(update, &installed).unwrap();

    // A fresh UI subscribes while the original daemon still runs.
    let mut client = s.connect();
    writeln!(
        client.get_mut(),
        "{}",
        json!({"v":1,"op":"watch","notifications":true})
    )
    .unwrap();
    let snapshot = recv(&mut client);
    assert_eq!(snapshot["executable"], json!(installed));
}

#[test]
fn subscriptions() {
    let mut s = Session::new();
    assert_eq!(s.call(&["doctor"])["error"]["code"], "unavailable");
    s.start();
    assert_eq!(s.call(&["core"])["error"]["code"], "locked");
    let mut clients = [s.connect(), s.connect()];
    for c in &mut clients {
        writeln!(c.get_mut(), "{}", json!({"v":1,"op":"watch"})).unwrap();
        let initial = recv(c);
        assert_eq!(initial["event"], "snapshot");
        assert_eq!(initial["ui_api"], 60);
        assert!(include_str!("../ui/services/CoreLink.qml").contains("requiredApi: 60\n"));
        assert_eq!(initial["config"]["show_seconds"], false);
    }
    assert_eq!(
        s.call(&["config", "set", "show_seconds", "1"])["error"]["code"],
        "invalid_value"
    );
    assert_eq!(
        s.call(&["config", "set", "bad", "true"])["error"]["code"],
        "unknown_key"
    );
    assert_eq!(
        s.call(&["config", "set", "show_seconds", "false"])["changed"],
        false
    );
    assert!(!s.path().with_extension("bak").exists());
    assert_eq!(
        s.call(&["config", "set", "show_seconds", "true"])["changed"],
        true
    );
    for c in &mut clients {
        let event = recv(c);
        assert_eq!(event["event"], "changed");
        assert_eq!(event["config"]["show_seconds"], true);
    }
    assert_eq!(
        fs::metadata(s.path()).unwrap().permissions().mode() & 0o777,
        0o600
    );
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"]["show_seconds"], true);
}

#[test]
fn naomi_legacy_controls_do_not_reset_preferences() {
    let mut s = Session::new();
    s.start();
    let mut expected = s.call(&["config", "get"])["config"].clone();
    s.stop();
    expected["preferences"]["naomi_enabled"] = json!(true);
    expected["preferences"]["naomi_scale"] = json!(125);
    expected["preferences"]["primary_output"] = json!("DP-2");
    for key in [
        "naomi_model",
        "naomi_tracking",
        "naomi_glance_seconds",
        "naomi_accent",
    ] {
        assert!(expected["preferences"].get(key).is_none());
    }
    for model in ["pulse", "mist"] {
        let mut old = expected.clone();
        let prefs = old["preferences"].as_object_mut().unwrap();
        prefs.remove("naomi_base");
        prefs.remove("naomi_outfit");
        prefs.remove("naomi_upper");
        prefs.remove("naomi_ears");
        prefs.remove("naomi_headphones");
        old["preferences"]["naomi_accent"] = json!(true);
        old["preferences"]["naomi_model"] = json!(model);
        old["preferences"]["naomi_tracking"] = json!(false);
        old["preferences"]["naomi_glance_seconds"] = json!(15);
        fs::write(s.path(), old.to_string()).unwrap();
        s.start();
        assert_eq!(s.call(&["config", "get"])["config"], expected);
        for patch in [
            json!({"naomi_model":model}),
            json!({"naomi_tracking":false}),
            json!({"naomi_glance_seconds":15,"naomi_upper":"tank"}),
            json!({"naomi_accent":false,"naomi_base":true}),
        ] {
            let reply = s.call(&["config", "set", "preferences", &patch.to_string()]);
            assert_eq!(reply["error"]["code"], "invalid_value");
        }
        assert_eq!(fs::read_to_string(s.path()).unwrap(), old.to_string());
        assert_eq!(
            s.call(&["config", "set", "show_seconds", "true"])["ok"],
            true
        );
        s.stop();
        let saved: Value = serde_json::from_slice(&fs::read(s.path()).unwrap()).unwrap();
        assert_eq!(saved["preferences"], expected["preferences"]);
        let backup: Value =
            serde_json::from_slice(&fs::read(s.path().with_extension("bak")).unwrap()).unwrap();
        assert_eq!(backup, expected);
    }
}

#[test]
fn naomi_3d_wardrobe() {
    let mut s = Session::new();
    s.start();
    let mut profile = s.call(&["config", "get"])["config"].clone();
    s.stop();
    let defaults = json!({
        "enabled": false, "outfit": "eclipse", "accent": "#d592e2", "ears": false,
        "clips": false, "headphones": false, "ornaments": true
    });
    let prefs = profile["preferences"].as_object_mut().unwrap();
    assert_eq!(prefs.remove("naomi_3d").unwrap(), defaults);
    prefs.insert("naomi_outfit".into(), json!("iris"));
    prefs.insert("naomi_base".into(), json!(true));
    prefs.insert("auto_accent".into(), json!(true));
    fs::write(s.path(), profile.to_string()).unwrap();
    s.start();
    let patch = |value: Value| {
        let patch = json!({"naomi_3d": value});
        s.call(&["config", "set", "preferences", &patch.to_string()])
    };
    assert_eq!(patch(json!({}))["changed"], false);
    assert_eq!(fs::read_to_string(s.path()).unwrap(), profile.to_string());
    profile["preferences"]["naomi_3d"] = defaults;
    assert_eq!(s.call(&["config", "get"])["config"], profile);
    for invalid in [
        json!(null),
        json!([]),
        json!({"enabled":1}),
        json!({"enabled":"true"}),
        json!({"enabled":null}),
        json!({"outfit":"iris"}),
        json!({"outfit":{"nova":null}}),
        json!({"accent":"#123456"}),
        json!({"accent":"Wallpaper"}),
        json!({"accent":"auto"}),
        json!({"ears":1}),
        json!({"clips":"true"}),
        json!({"headphones":null}),
        json!({"ornaments":[]}),
        json!({"outfit":"nova", "underwear":false}),
        json!({"shorts":true}),
    ] {
        assert_eq!(patch(invalid)["error"]["code"], "invalid_value");
    }
    assert_eq!(s.call(&["config", "get"])["config"], profile);
    let flags =
        json!({"enabled":true, "ears":true, "clips":true, "headphones":true, "ornaments":false});
    assert_eq!(patch(flags.clone())["changed"], true);
    let wardrobe = &mut profile["preferences"]["naomi_3d"];
    wardrobe
        .as_object_mut()
        .unwrap()
        .extend(flags.as_object().unwrap().clone());
    for (outfit, accent) in [
        ("nova", "#ffa6b9"),
        ("lunaria", "#97ded1"),
        ("afterglow", "#92bfff"),
        ("eclipse", "#ffd68d"),
        ("auto", "#d592e2"),
    ] {
        let choice = json!({"outfit":outfit, "accent":accent});
        let updated = patch(choice.clone());
        profile["preferences"]["naomi_3d"]["outfit"] = json!(outfit);
        profile["preferences"]["naomi_3d"]["accent"] = json!(accent);
        assert_eq!(updated["config"], profile);
        assert_eq!(patch(choice)["changed"], false);
    }
    let wallpaper = json!({"accent":"wallpaper"});
    profile["preferences"]["naomi_3d"]["accent"] = json!("wallpaper");
    assert_eq!(patch(wallpaper.clone())["config"], profile);
    assert_eq!(patch(wallpaper)["changed"], false);
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"], profile);
    let color = json!({"naomi_3d":{"accent":"#97ded1"}});
    profile["preferences"]["naomi_3d"]["accent"] = json!("#97ded1");
    assert_eq!(
        s.call(&["config", "set", "preferences", &color.to_string()])["config"],
        profile
    );
    s.stop();
    profile["preferences"]["naomi_3d"]
        .as_object_mut()
        .unwrap()
        .remove("enabled");
    fs::write(s.path(), profile.to_string()).unwrap();
    s.start();
    profile["preferences"]["naomi_3d"]["enabled"] = json!(false);
    assert_eq!(s.call(&["config", "get"])["config"], profile);
}

#[test]
fn naomi_preferences() {
    let mut s = Session::new();
    s.start();
    let mut old = s.call(&["config", "get"])["config"].clone();
    s.stop();
    let defaults = json!({
        "naomi_enabled": false,
        "naomi_output": "",
        "naomi_dock_left": false,
        "naomi_scale": 100,
        "naomi_base": false,
        "naomi_outfit": "cargo",
        "naomi_upper": "top",
        "naomi_ears": true,
        "naomi_headphones": false,
        "naomi_hide_fullscreen": true
    });
    let prefs = old["preferences"].as_object_mut().unwrap();
    for (key, value) in defaults.as_object().unwrap() {
        assert_eq!(prefs.remove(key).as_ref(), Some(value));
    }
    old["preferences"]["primary_output"] = json!("DP-1");
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    let mut client = s.connect();
    writeln!(client.get_mut(), "{}", json!({"v":1,"op":"watch"})).unwrap();
    let initial = recv(&mut client);
    for (key, value) in defaults.as_object().unwrap() {
        assert_eq!(&initial["config"]["preferences"][key], value);
    }

    let patch = |p: Value| s.call(&["config", "set", "preferences", &p.to_string()]);
    for invalid in [
        json!({"naomi_output":" "}),
        json!({"naomi_dock_left":"left"}),
        json!({"naomi_output":"DP-3\n"}),
        json!({"naomi_output":"a".repeat(321)}),
        json!({"naomi_scale":59, "naomi_enabled":true}),
        json!({"naomi_scale":151}),
        json!({"naomi_scale":90.5}),
        json!({"naomi_base":"true","naomi_upper":"tank"}),
        json!({"naomi_base":1}),
        json!({"naomi_base":null}),
        json!({"naomi_outfit":"Iris","naomi_upper":"tank"}),
        json!({"naomi_outfit":"top"}),
        json!({"naomi_outfit":null}),
        json!({"naomi_outfit":{"cargo":null}}),
        json!({"naomi_upper":"Tank","naomi_enabled":true}),
        json!({"naomi_upper":"mist"}),
        json!({"naomi_upper":""}),
        json!({"naomi_upper":null}),
        json!({"naomi_upper":{"top":null}}),
        json!({"naomi_ears":"false","naomi_outfit":"iris"}),
        json!({"naomi_ears":0}),
        json!({"naomi_ears":null}),
        json!({"naomi_headphones":"true","naomi_outfit":"iris"}),
        json!({"naomi_headphones":1}),
        json!({"naomi_headphones":null}),
        json!({"naomi_enabled":1}),
        json!({"naomi_hide_fullscreen":null}),
    ] {
        assert_eq!(patch(invalid)["error"]["code"], "invalid_value");
    }
    assert_eq!(fs::read_to_string(s.path()).unwrap(), old.to_string());
    assert!(!s.path().with_extension("bak").exists());

    let options = json!({
        "naomi_enabled": true, "naomi_output": "DP-3", "naomi_scale": 60,
        "naomi_dock_left": true,
        "naomi_upper": "tank", "naomi_hide_fullscreen": false
    });
    assert_eq!(patch(options.clone())["changed"], true);
    let event = recv(&mut client);
    assert_eq!(event["event"], "changed");
    for (key, value) in options.as_object().unwrap() {
        assert_eq!(&event["config"]["preferences"][key], value);
    }
    assert_eq!(event["config"]["preferences"]["primary_output"], "DP-1");
    assert_eq!(patch(json!({"naomi_upper":"tank"}))["changed"], false);
    assert_eq!(patch(json!({"naomi_outfit":"iris"}))["changed"], true);
    let mut expected = event["config"].clone();
    expected["preferences"]["naomi_outfit"] = json!("iris");
    assert_eq!(recv(&mut client)["config"], expected);
    assert_eq!(patch(json!({"naomi_outfit":"iris"}))["changed"], false);
    assert_eq!(patch(json!({"naomi_headphones":true}))["changed"], true);
    expected["preferences"]["naomi_headphones"] = json!(true);
    assert_eq!(recv(&mut client)["config"], expected);
    assert_eq!(patch(json!({"naomi_headphones":true}))["changed"], false);
    assert_eq!(patch(json!({"naomi_ears":false}))["changed"], true);
    expected["preferences"]["naomi_ears"] = json!(false);
    assert_eq!(recv(&mut client)["config"], expected);
    assert_eq!(patch(json!({"naomi_ears":false}))["changed"], false);
    assert_eq!(patch(json!({"naomi_base":true}))["changed"], true);
    expected["preferences"]["naomi_base"] = json!(true);
    assert_eq!(recv(&mut client)["config"], expected);
    assert_eq!(patch(json!({"naomi_base":true}))["changed"], false);
    let next = patch(json!({"naomi_scale":150}));
    assert_eq!(next["changed"], true);
    assert_eq!(next["config"]["preferences"]["naomi_output"], "DP-3");
    assert_eq!(next["config"]["preferences"]["naomi_base"], true);
    assert_eq!(next["config"]["preferences"]["naomi_outfit"], "iris");
    assert_eq!(next["config"]["preferences"]["naomi_upper"], "tank");
    assert_eq!(next["config"]["preferences"]["naomi_headphones"], true);
    assert_eq!(next["config"]["preferences"]["naomi_ears"], false);
    assert_eq!(
        next["config"]["preferences"]["accent"],
        old["preferences"]["accent"]
    );
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"], next["config"]);
    let restored = s.call(&["config", "set", "preferences", r#"{"naomi_base":false}"#]);
    let mut dressed = next["config"].clone();
    dressed["preferences"]["naomi_base"] = json!(false);
    assert_eq!(restored["config"], dressed);
    let cargo = s.call(&[
        "config",
        "set",
        "preferences",
        r#"{"naomi_outfit":"cargo"}"#,
    ]);
    dressed["preferences"]["naomi_outfit"] = json!("cargo");
    assert_eq!(cargo["config"], dressed);
    for (upper, label) in [("top", "Топ"), ("tank", "Майка")] {
        let patch = json!({"naomi_upper":upper}).to_string();
        let out = s
            .cmd()
            .args(["--human", "config", "set", "preferences", &patch])
            .output()
            .unwrap();
        assert!(out.status.success());
        let text = String::from_utf8(out.stdout).unwrap();
        assert!(
            text.contains("Верх Наоми") && text.contains(label),
            "{text}"
        );
        let current = s.call(&["config", "get"]);
        let prefs = &current["config"]["preferences"];
        assert_eq!(prefs["naomi_upper"], upper);
        assert_eq!(prefs["naomi_base"], false);
        assert_eq!(prefs["naomi_ears"], false);
        assert_eq!(prefs["naomi_headphones"], true);
    }
    let out = s.cmd().args(["--human", "config", "get"]).output().unwrap();
    let text = String::from_utf8(out.stdout).unwrap();
    assert!(
        out.status.success()
            && text
                .lines()
                .any(|line| line.contains("Базовый образ Наоми") && line.contains("нет")),
        "{text}"
    );
}

#[test]
fn recovery() {
    let mut s = Session::new();
    s.start();
    for value in ["true", "false"] {
        assert_eq!(
            s.call(&["config", "set", "show_seconds", value])["changed"],
            true
        );
    }
    s.stop();
    fs::write(s.path(), "broken").unwrap();
    s.start();
    let v = s.call(&["doctor"]);
    assert_eq!(v["core"]["startup"], "recovered");
    assert_eq!(v["config"]["show_seconds"], true);
    assert_eq!(
        fs::read_to_string(s.path().with_extension("corrupt")).unwrap(),
        "broken"
    );
    s.stop();
    let future = r#"{"version":15,"new":1}"#;
    fs::write(s.path(), future).unwrap();
    assert_eq!(s.call(&["core"])["error"]["code"], "unsupported_version");
    assert_eq!(fs::read_to_string(s.path()).unwrap(), future);
    fs::write(s.path(), "{}").unwrap();
    fs::write(s.path().with_extension("bak"), "{}").unwrap();
    assert_eq!(s.call(&["core"])["error"]["code"], "invalid_config");
}

#[test]
fn failed_commit() {
    let mut s = Session::new();
    s.start();
    let bytes = fs::read(s.path()).unwrap();
    fs::create_dir(s.path().with_extension("bak")).unwrap();
    assert_eq!(
        s.call(&["config", "set", "show_seconds", "true"])["error"]["code"],
        "io"
    );
    assert_eq!(s.call(&["config", "get"])["config"]["show_seconds"], false);
    assert_eq!(fs::read(s.path()).unwrap(), bytes);
}

#[test]
fn framing() {
    let mut s = Session::new();
    s.start();
    for (payload, code) in [
        ("x\n", "invalid_json"),
        ("{}\n", "protocol"),
        ("{\"v\":1,\"op\":\"bad\"}\n", "invalid_request"),
        (&"x".repeat(65536), "invalid_frame"),
    ] {
        let mut c = s.connect();
        c.get_mut().write_all(payload.as_bytes()).unwrap();
        assert_eq!(recv(&mut c)["error"]["code"], code);
    }
    let mut c = s.connect();
    c.get_mut().write_all(b"{\"v\":").unwrap();
    c.get_mut()
        .write_all(b"1,\"op\":\"get\"}\n{\"v\":1,\"op\":\"doctor\"}\n")
        .unwrap();
    assert_eq!(recv(&mut c)["ok"], true);
    assert_eq!(recv(&mut c)["core"]["startup"], "created");
}

#[test]
fn line_mode_migrates_only_old_defaults_once() {
    let mut s = Session::new();
    s.start();
    let mut config = s.call(&["config", "get"])["config"].take();
    s.stop();
    let standard = config["line_layouts"]["*"].take();
    let preset = json!({
        "top_left":["start","workspaces"],"top_center":["clock"],
        "top_right":["player","tray","keyboard","ai_usage","mic","monitor","wifi","wired","offline","bluetooth","sound","battery","control","notifications","bell"]
    });
    let custom = json!({"top_right":["player","tray"]});
    let old = json!({"*":preset, "DP-2":custom});
    config["line_layouts"] = old.clone();
    fs::write(s.path(), config.to_string()).unwrap();
    s.start();
    let result = s.call(&["config", "get"]);
    assert_eq!(
        result["config"]["line_layouts"],
        json!({"*":standard,"DP-2":custom})
    );
    assert_eq!(fs::read_to_string(s.path()).unwrap(), config.to_string());
    assert_eq!(
        s.call(&["config", "set", "line_layouts", &old.to_string()])["ok"],
        true
    );
    s.stop();
    s.start();
    let result = s.call(&["config", "get"]);
    assert_eq!(
        result["config"]["line_layouts"]["*"]["top_midleft"],
        json!([])
    );
    assert_eq!(
        result["config"]["line_layouts"]["*"]["top_right"],
        preset["top_right"]
    );
}

#[test]
fn line_mode_preserves_dynamic_layouts() {
    let mut s = Session::new();
    s.start();
    let initial = s.call(&["config", "get"]);
    assert_eq!(initial["config"]["panel_mode"], "dynamic");
    assert_eq!(
        initial["config"]["line_layouts"]["*"]["top_center"],
        json!(["clock"])
    );
    assert_eq!(
        initial["config"]["line_layouts"]["*"]["top_midleft"],
        json!(["weather", "activities"])
    );
    assert_eq!(
        initial["config"]["line_layouts"]["*"]["top_midright"],
        json!(["player"])
    );
    let map = json!({"*":{"top_left":["start","player"]},"DP-2":{"top_center":["clock"], "top_midleft":["activities"],"top_midright":["weather"]}});
    for (key, value) in [
        ("panel_mode", json!("line")),
        ("line_layouts", map.clone()),
        ("preferences", json!({"line_favorites":["kitty"]})),
    ] {
        assert_eq!(
            s.call(&["config", "set", key, &value.to_string()])["ok"],
            true
        );
    }
    for (key, value) in [
        ("line_layouts", json!({"*":{"bottom_left":["clock"]}})),
        ("line_layouts", json!({"*":{"top_left":["island"]}})),
        ("line_layouts", json!({"*":{"top_left":["clock","clock"]}})),
        (
            "line_layouts",
            json!({"*":{"top_midleft":["weather"],"top_right":["weather"]}}),
        ),
        ("layouts", json!({"*":{"top_midleft":["tray"]}})),
        ("layouts", json!({"*":{"top_center":["activities"]}})),
        ("layouts", map.clone()),
        ("panel_mode", json!("other")),
        ("preferences", json!({"line_favorites":["kitty","kitty"]})),
    ] {
        assert_eq!(
            s.call(&["config", "set", key, &value.to_string()])["error"]["code"],
            "invalid_value"
        );
    }
    s.stop();
    s.start();
    let saved = s.call(&["config", "get"]);
    assert_eq!(saved["config"]["panel_mode"], "line");
    assert_eq!(
        saved["config"]["preferences"]["line_favorites"],
        json!(["kitty"])
    );
    assert_eq!(saved["config"]["line_layouts"], map);
    assert_eq!(saved["config"]["layouts"], initial["config"]["layouts"]);
}

#[test]
fn layouts() {
    let mut s = Session::new();
    fs::create_dir_all(s.path().parent().unwrap()).unwrap();
    fs::write(s.path(), r#"{"version":1,"show_seconds":true}"#).unwrap();
    s.start();
    let initial = s.call(&["config", "get"]);
    assert_eq!(initial["config"]["version"], 14);
    assert_eq!(initial["config"]["show_seconds"], true);
    assert_eq!(
        initial["config"]["layouts"]["*"]["top_center"],
        json!(["island"])
    );
    for layout in [
        "{}",
        r#"{"*":{"top_left":["indicators","control"]}}"#,
        r#"{"*":{"top_left":["island","island"]}}"#,
        r#"{"*":{"top_left":["tray"],"top_right":["tray"]}}"#,
        r#"{"*":{"top_left":["ai_usage"],"bottom_right":["ai_usage"]}}"#,
        r#"{"*":{"hidden":["tasks"]}}"#,
        r#"{"*":{"top_left":["unknown"]}}"#,
        r#"{"*":{"clock":"top_left","tasks":"hidden","workspaces":"hidden","bottom_right":[]}}"#,
        r#"{"*":{"clock":"top_left","tasks":"top_left","workspaces":"hidden"}}"#,
        r#"{"*":{"clock":"invalid","tasks":"hidden","workspaces":"hidden"}}"#,
    ] {
        assert_eq!(
            s.call(&["config", "set", "layouts", layout])["error"]["code"],
            "invalid_value"
        );
    }
    let value = json!({"*":{"top_right":["island","tray","indicators"]},"DP-1":{"bottom_right":["indicators","tray"],"top_left":["tasks"],"bottom_left":["workspaces"],"top_right":["island"],"bottom_center":[]}, "DP-2":{"top_right":["keyboard","status_icons","notifications","control"]}});
    assert_eq!(
        s.call(&["config", "set", "layouts", &value.to_string()])["changed"],
        true
    );
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"]["layouts"], value);
    assert_eq!(s.call(&["focus", "window", "1"])["error"]["code"], "niri");
    assert_eq!(s.call(&["desktop", "get"])["desktop"], Value::Null);
}

#[test]
fn ai_usage_layout_and_percent_migrate_once() {
    let mut s = Session::new();
    s.start();
    let mut old = s.call(&["config", "get"])["config"].clone();
    assert_eq!(old["ai_usage_percent"], true);
    assert_eq!(
        old["layouts"]["*"]["top_right"],
        json!(["tray", "keyboard", "status_icons", "ai_usage", "control"])
    );
    s.stop();
    old["version"] = json!(12);
    old.as_object_mut().unwrap().remove("ai_usage_percent");
    old.as_object_mut().unwrap().remove("ai_usage_minutes");
    old["layouts"] = json!({
        "*":{"top_right":["tray","indicators"]},
        "DP-1":{"bottom_left":["sound","control","notifications"]},
        "DP-2":{"top_left":["workspaces"]}
    });
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    let mut client = s.connect();
    writeln!(client.get_mut(), "{}", json!({"v":1,"op":"watch"})).unwrap();
    let snapshot = recv(&mut client);
    let config = &snapshot["config"];
    assert_eq!(config["version"], 14);
    assert_eq!(config["ai_usage_percent"], true);
    assert_eq!(
        config["layouts"],
        json!({
            "*":{"top_right":["tray","keyboard","status_icons","ai_usage","control"]},
            "DP-1":{"bottom_left":["sound","ai_usage","control","notifications"]},
            "DP-2":{"top_left":["workspaces"]}
        })
    );
    assert_eq!(fs::read_to_string(s.path()).unwrap(), old.to_string());
    assert_eq!(
        s.call(&["config", "set", "ai_usage_percent", "1"])["error"]["code"],
        "invalid_value"
    );
    assert_eq!(
        s.call(&["config", "set", "ai_usage_percent", "false"])["changed"],
        true
    );
    let event = recv(&mut client);
    assert_eq!(event["event"], "changed");
    assert_eq!(event["config"]["ai_usage_percent"], false);
    assert_eq!(config["ai_usage_minutes"], 5);
    for invalid in ["null", "true", "4", "-1", "256", "1.2"] {
        assert_eq!(
            s.call(&["config", "set", "ai_usage_minutes", invalid])["error"]["code"],
            "invalid_value"
        );
    }
    for minutes in [1, 5, 15, 30, 60, 0] {
        assert_eq!(
            s.call(&["config", "set", "ai_usage_minutes", &minutes.to_string()])["changed"],
            true
        );
        assert_eq!(recv(&mut client)["config"]["ai_usage_minutes"], minutes);
    }
    let custom = json!({
        "*":{"top_right":["tray","control"]},
        "DP-1":{"top_left":["ai_usage"],"bottom_left":["sound","control","notifications"]}
    });
    assert_eq!(
        s.call(&["config", "set", "layouts", &custom.to_string()])["changed"],
        true
    );
    s.stop();
    s.start();
    let saved = s.call(&["config", "get"]);
    assert_eq!(saved["config"]["layouts"], custom);
    assert_eq!(saved["config"]["ai_usage_percent"], false);
    assert_eq!(saved["config"]["ai_usage_minutes"], 0);
}

#[test]
fn privacy_options_are_partial_and_persistent() {
    let mut s = Session::new();
    s.start();
    let mut legacy = s.call(&["config", "get"])["config"].clone();
    s.stop();
    legacy["preferences"]
        .as_object_mut()
        .unwrap()
        .remove("privacy");
    fs::write(s.path(), legacy.to_string()).unwrap();
    s.start();
    let expected = json!({"enabled":true,"clipboard":true,"notes":true,"notifications":true,"calendar":true,"naomi":true});
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["privacy"],
        expected
    );
    for value in [json!({"typo":true}), json!({"naomi":"yes"}), Value::Null] {
        assert_eq!(
            s.call(&[
                "config",
                "set",
                "preferences",
                &json!({"privacy":value}).to_string()
            ])["error"]["code"],
            "invalid_value"
        );
    }
    let mut changed = expected;
    for name in [
        "naomi",
        "clipboard",
        "calendar",
        "notifications",
        "notes",
        "enabled",
    ] {
        changed[name] = json!(false);
        assert_eq!(
            s.call(&[
                "config",
                "set",
                "preferences",
                &json!({"privacy":{(name):false}}).to_string()
            ])["config"]["preferences"]["privacy"],
            changed
        );
    }
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["privacy"],
        changed
    );
}

#[test]
fn island_card_settings() {
    let mut s = Session::new();
    s.start();
    let defaults = s.call(&["config", "get"])["config"]["preferences"]["island"].clone();
    assert_eq!(defaults["cycle_seconds"], 5);
    let set = |options: Value| {
        let patch = json!({"island":options});
        s.call(&["config", "set", "preferences", &patch.to_string()])
    };
    for bad in [
        json!({"order":["date"]}),
        json!({"order":["date","date","record","update","assistant","tasks","track"]}),
        json!({"hidden":["record","record"]}),
        json!({"hidden":["assistant"]}),
        json!({"hidden":["invalid"]}),
        json!({"cycle_seconds":1}),
        json!({"cycle_seconds":31}),
        json!({"pause_seconds":121}),
        json!({"meeting_minutes":61}),
        json!({"shelf_middle":"yes"}),
        json!({"unexpected":1}),
    ] {
        assert_eq!(set(bad)["error"]["code"], "invalid_value");
    }
    let order = json!([
        "track",
        "tasks",
        "assistant",
        "update",
        "record",
        "weather",
        "date"
    ]);
    assert_eq!(
        set(json!({"order":order,"hidden":["record"],"compact_player":false,"meeting_minutes":0}))
            ["changed"],
        true
    );
    assert_eq!(
        set(json!({"cycle_seconds":2,"pause_seconds":5,"shelf_middle":false}))["changed"],
        true
    );
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["island"],
        json!({
            "order":order,"hidden":["record"],"cycle_seconds":2,"compact_player":false,"pause_seconds":5,"meeting_minutes":0,"shelf_middle":false
        })
    );
}

#[test]
fn magnifier_settings_round_trip() {
    let mut s = Session::new();
    s.start();
    assert_eq!(
        s.call(&["magnifier", "toggle"])["error"]["code"],
        "unsupported"
    );
    assert_eq!(
        s.call(&["magnifier", "other"])["error"]["code"],
        "invalid_request"
    );
    let mut legacy = s.call(&["config", "get"])["config"].clone();
    s.stop();
    let defaults = json!({"zoom":200,"size":280,"shape":"circle","crisp":false});
    assert_eq!(
        legacy["preferences"]
            .as_object_mut()
            .unwrap()
            .remove("magnifier"),
        Some(defaults.clone())
    );
    fs::write(s.path(), legacy.to_string()).unwrap();
    s.start();
    let mut client = s.connect();
    writeln!(client.get_mut(), "{}", json!({"v":1,"op":"watch"})).unwrap();
    assert_eq!(
        recv(&mut client)["config"]["preferences"]["magnifier"],
        defaults
    );
    let patch = |v: Value| {
        let raw = json!({"magnifier":v});
        s.call(&["config", "set", "preferences", &raw.to_string()])
    };
    let initial = fs::read(s.path()).unwrap();
    for invalid in [
        json!({"zoom":175}),
        json!({"size":100}),
        json!({"size":121}),
        json!({"size":920}),
        json!({"shape":"oval"}),
        json!({"crisp":1}),
        json!({"zoom":300,"unexpected":true}),
        Value::Null,
    ] {
        assert_eq!(patch(invalid)["error"]["code"], "invalid_value");
    }
    assert_eq!(patch(json!({"zoom":200}))["changed"], false);
    assert_eq!(fs::read(s.path()).unwrap(), initial);

    let mut expected = json!({"zoom":200,"size":120,"shape":"square","crisp":true});
    assert_eq!(patch(expected.clone())["changed"], true);
    assert_eq!(
        recv(&mut client)["config"]["preferences"]["magnifier"],
        expected
    );
    for zoom in [150, 200, 300, 400, 600, 800, 1200] {
        expected["zoom"] = json!(zoom);
        expected["size"] = json!(900);
        assert_eq!(patch(json!({"zoom":zoom,"size":900}))["changed"], true);
        let changed = recv(&mut client);
        assert_eq!(changed["event"], "changed");
        assert_eq!(changed["config"]["preferences"]["magnifier"], expected);
    }
    s.stop();
    s.start();
    let saved = s.call(&["config", "get"]);
    assert_eq!(saved["config"]["preferences"]["magnifier"], expected);
}

#[test]
fn umbriel_magnifier_reports_errors_to_desktop_watchers_only() {
    let mut s = Session::new();
    let mut cmd = s.cmd();
    cmd.env("UMBRIEL_SOCKET", s.root.join("missing.sock"));
    s.start_with(cmd);
    let mut desktop = s.connect();
    let mut config = s.connect();
    let off = json!({"active":false,"error":"","options":null});
    for (client, watch) in [(&mut desktop, true), (&mut config, false)] {
        writeln!(
            client.get_mut(),
            "{}",
            json!({"v":1,"op":"watch","desktop":watch})
        )
        .unwrap();
        assert_eq!(recv(client)["magnifier"], off);
    }
    let initial = fs::read(s.path()).unwrap();
    assert_eq!(s.call(&["magnifier", "tap"])["magnifier"], off);
    assert_eq!(s.call(&["magnifier", "off"])["magnifier"], off);
    assert_eq!(s.call(&["magnifier", "tap"])["magnifier"], off);
    let failure = s.call(&["magnifier", "toggle"]);
    assert_eq!(failure["ok"], false);
    let event = recv(&mut desktop);
    assert_eq!(event["event"], "magnifier");
    assert_eq!(event["magnifier"]["active"], false);
    assert_eq!(event["magnifier"]["error"], failure["error"]["message"]);
    assert_eq!(event["magnifier"], s.call(&["config", "get"])["magnifier"]);
    assert_eq!(s.call(&["magnifier", "off"])["magnifier"], off);
    assert_eq!(recv(&mut desktop)["magnifier"], off);
    writeln!(config.get_mut(), "{}", json!({"v":1,"op":"get"})).unwrap();
    assert!(recv(&mut config)["config"].is_object());
    assert_eq!(initial, fs::read(s.path()).unwrap());
}

#[test]
fn ai_usage_preferences_default_and_persist_independently() {
    let mut s = Session::new();
    s.start();
    let mut old = s.call(&["config", "get"])["config"].clone();
    s.stop();
    let keys = ["ai_usage_enabled", "ai_chatgpt", "ai_openrouter"];
    assert_eq!(old["version"], 14);
    let prefs = old["preferences"].as_object_mut().unwrap();
    for key in keys {
        assert_eq!(prefs.remove(key), Some(json!(true)));
    }
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    let loaded = s.call(&["config", "get"]);
    let patch = |v: Value| s.call(&["config", "set", "preferences", &v.to_string()]);
    for key in keys {
        assert_eq!(loaded["config"]["preferences"][key], true);
        assert_eq!(
            patch(json!({(key): "false"}))["error"]["code"],
            "invalid_value"
        );
        assert_eq!(patch(json!({(key): false}))["changed"], true);
    }
    s.stop();
    s.start();
    let saved = s.call(&["config", "get"]);
    for key in keys {
        assert_eq!(saved["config"]["preferences"][key], false);
    }
    let enabled = s.call(&[
        "config",
        "set",
        "preferences",
        r#"{"ai_usage_enabled":true}"#,
    ]);
    assert_eq!(enabled["config"]["preferences"]["ai_usage_enabled"], true);
    assert_eq!(enabled["config"]["preferences"]["ai_chatgpt"], false);
    assert_eq!(enabled["config"]["preferences"]["ai_openrouter"], false);
    assert_eq!(enabled["config"]["ai_usage_percent"], true);
    assert_eq!(enabled["config"]["layouts"], old["layouts"]);
}

#[test]
fn wallpaper_settings() {
    let mut s = Session::new();
    let layouts = json!({"*":{"clock":"bottom_left","workspaces":"top_right","tasks":"hidden"}});
    fs::create_dir_all(s.path().parent().unwrap()).unwrap();
    fs::write(
        s.path(),
        json!({"version":2,"layouts":layouts,"show_seconds":true}).to_string(),
    )
    .unwrap();
    s.start();
    let config = &s.call(&["config", "get"])["config"];
    assert_eq!(config["version"], 14);
    assert_eq!(config["show_seconds"], true);
    assert_eq!(config["layouts"]["*"]["top_right"], json!(["workspaces"]));
    assert_eq!(config["layouts"]["*"]["bottom_left"], json!(["island"]));
    assert_eq!(config["overview_blur"], 40);
    assert_eq!(config["wallpapers"], json!({}));
    for (key, value) in [
        ("wallpapers", r#"{"*":"https://example.org/image.png"}"#),
        ("wallpapers", r#"{"DP-1":"../image.png"}"#),
        ("wallpapers", r#"{"*":"/"}"#),
        ("overview_blur", "-1"),
        ("overview_blur", "65"),
        ("overview_blur", "true"),
    ] {
        assert_eq!(
            s.call(&["config", "set", key, value])["error"]["code"],
            "invalid_value"
        );
    }
    let picture = s.root.join("вечер #1.png");
    fs::copy("ui/assets/dusk.png", &picture).unwrap();
    let paths = json!({"*":picture,"HDMI-A-1":picture});
    assert_eq!(
        s.call(&["config", "set", "wallpapers", &paths.to_string()])["ok"],
        true
    );
    assert_eq!(
        s.call(&["config", "set", "overview_blur", "64"])["ok"],
        true
    );
    s.stop();
    fs::remove_file(&picture).unwrap();
    s.start();
    let saved = &s.call(&["config", "get"])["config"];
    assert_eq!(saved["wallpapers"], paths);
    assert_eq!(saved["overview_blur"], 64);
}

#[test]
fn launcher_usage() {
    let mut s = Session::new();
    s.start();
    let mut c = s.connect();
    let mut watcher = s.connect();
    writeln!(
        watcher.get_mut(),
        "{}",
        json!({"v":1,"op":"watch","launcher":true})
    )
    .unwrap();
    assert_eq!(recv(&mut watcher)["event"], "snapshot");
    let call = |c: &mut BufReader<UnixStream>, request: Value| {
        writeln!(c.get_mut(), "{request}").unwrap();
        recv(c)
    };
    let catalog = json!({"v":1,"op":"catalog","reset":true,"apps":[
        {"id":"a","name":"Firefox","terms":"браузер"},
        {"id":"b","name":"Firefox Nightly","terms":"браузер"},
        {"id":"c","name":"Редактор","terms":"текст"}]});
    let search =
        |q: &str, recent: bool| json!({"v":1,"op":"search","seq":42,"query":q,"recent":recent});
    assert_eq!(call(&mut c, catalog.clone())["ok"], true);
    assert_eq!(
        call(&mut c, search("ffx браузер", false))["rows"],
        json!([0, 1])
    );
    for q in ["РЕДКАТОР", "редоктор", "редакторр", "рдкт"] {
        assert_eq!(call(&mut c, search(q, false))["rows"], json!([2]));
    }
    for id in ["b", "b", "c", "a"] {
        assert_eq!(
            call(&mut c, json!({"v":1,"op":"launched","app":id}))["ok"],
            true
        );
        assert_eq!(recv(&mut watcher)["event"], "usage");
    }
    assert_eq!(call(&mut c, search("fire", false))["rows"], json!([1, 0]));
    assert_eq!(
        call(&mut c, search("firefox", false))["rows"],
        json!([0, 1])
    );
    assert_eq!(call(&mut c, search("", true))["rows"], json!([0, 2, 1]));
    assert_eq!(call(&mut c, search("", false))["rows"], json!([1, 0, 2]));
    assert_eq!(s.call(&["launcher", "forget", "a"])["ok"], true);
    assert_eq!(recv(&mut watcher)["event"], "usage");
    assert_eq!(call(&mut c, search("", true))["rows"], json!([2, 1]));
    assert_eq!(
        s.call(&[
            "config",
            "set",
            "preferences",
            r#"{"record_launches":false}"#
        ])["changed"],
        true
    );
    for id in ["a", "b"] {
        assert_eq!(
            call(&mut c, json!({"v":1,"op":"launched","app":id}))["ok"],
            true
        );
    }
    assert_eq!(call(&mut c, search("", true))["rows"], json!([2, 1]));
    s.stop();
    s.start();
    let saved = s.call(&["launcher", "history"]);
    assert_eq!(saved["history"]["counts"], json!({"b":2,"c":1}));
    assert_eq!(saved["history"]["recent"], json!(["c", "b", "b"]));
    let path = s.root.join(".local/state/hoshira/launcher.json");
    assert_eq!(
        fs::metadata(&path).unwrap().permissions().mode() & 0o777,
        0o600
    );
    fs::write(path, b"broken").unwrap();
    assert_eq!(
        s.call(&["launcher", "history"])["error"]["code"],
        "invalid_history"
    );
    assert_eq!(s.call(&["launcher", "clear"])["ok"], true);
    assert_eq!(
        s.call(&["launcher", "history"])["history"]["counts"],
        json!({})
    );
}

#[test]
fn tray_layout() {
    let mut s = Session::new();
    fs::create_dir_all(s.path().parent().unwrap()).unwrap();
    let mut layouts = json!({"*":{"clock":"top_center","workspaces":"top_left","tasks":"bottom_center"},
    "DP-1":{"clock":"top_right","workspaces":"hidden","tasks":"hidden"}});
    fs::write(s.path(),json!({"version":3,"show_seconds":false,"layouts":layouts,"wallpapers":{},"overview_blur":40}).to_string()).unwrap();
    s.start();
    let config = &s.call(&["config", "get"])["config"];
    assert_eq!(config["version"], 14);
    assert_eq!(
        config["layouts"]["*"]["top_right"],
        json!(["tray", "keyboard", "status_icons", "ai_usage", "control"])
    );
    assert_eq!(config["layouts"]["DP-1"]["top_right"], json!(["island"]));
    layouts["*"]["tray"] = json!("top_center");
    assert_eq!(
        s.call(&["config", "set", "layouts", &layouts.to_string()])["error"]["code"],
        "invalid_value"
    );
    layouts["*"]["tray"] = json!("bottom_left");
    assert_eq!(
        s.call(&["config", "set", "layouts", &layouts.to_string()])["ok"],
        true
    );
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["layouts"]["*"]["bottom_left"],
        json!(["tray", "indicators"])
    );
}

#[test]
fn notifications() {
    let mut s = Session::new();
    fs::create_dir_all(s.path().parent().unwrap()).unwrap();
    fs::write(s.path(),json!({"version":4,"layouts":{"*":{"clock":"top_center","tray":"top_right","workspaces":"top_left","tasks":"bottom_center"}},"show_seconds":false,"wallpapers":{},"overview_blur":40}).to_string()).unwrap();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["do_not_disturb"],
        false
    );
    assert_eq!(
        s.call(&["config", "set", "do_not_disturb", "0"])["ok"],
        false
    );
    assert_eq!(
        s.call(&["config", "set", "do_not_disturb", "true"])["changed"],
        true
    );
    let mut c = s.connect();
    for i in 0..53 {
        writeln!(c.get_mut(),"{}",json!({"v":1,"op":"notify","key":(i.min(51)).to_string(),"app":"demo","summary":i.to_string(),"body":"message"})).unwrap();
        assert_eq!(recv(&mut c)["ok"], true);
    }
    let history = s.call(&["notifications", "list"]);
    assert_eq!(history["notifications"].as_array().unwrap().len(), 52);
    assert_eq!(history["notifications"][51]["key"], "0");
    assert_eq!(history["notifications"][0]["summary"], "52");
    assert_eq!(history["notifications"][1]["summary"], "50");
    assert_eq!(history["unread"], true);
    assert_eq!(history["unread_count"], 52);
    assert!(history["notifications"][0]["received_ms"].is_u64());
    for _ in 0..2 {
        writeln!(
            c.get_mut(),
            "{}",
            json!({"v":1,"op":"dismiss_notification","key":"50"})
        )
        .unwrap();
        assert_eq!(recv(&mut c)["ok"], true);
    }
    assert_eq!(s.call(&["notifications", "list"])["unread_count"], 51);
    writeln!(c.get_mut(), "{}", json!({"v":1,"op":"read_notifications"})).unwrap();
    assert_eq!(recv(&mut c)["ok"], true);
    for _ in 0..2 {
        writeln!(
            c.get_mut(),
            "{}",
            json!({"v":1,"op":"notify","key":"51","app":"demo","icon":"org.demo.App","summary":"updated","body":""})
        )
        .unwrap();
        assert_eq!(recv(&mut c)["ok"], true);
    }
    assert_eq!(s.call(&["notifications", "list"])["unread_count"], 1);
    assert_eq!(
        s.call(&["notifications", "list"])["notifications"][0]["icon"],
        "org.demo.App"
    );
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["notifications", "list"])["notifications"],
        json!([])
    );
    assert_eq!(s.call(&["config", "get"])["config"]["do_not_disturb"], true);
}

#[test]
fn panel_style() {
    let mut s = Session::new();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["panel_style"],
        "capsules"
    );
    for value in ["null", "false", r#""gradient""#] {
        assert_eq!(
            s.call(&["config", "set", "panel_style", value])["error"]["code"],
            "invalid_value"
        );
    }
    assert_eq!(
        s.call(&["config", "set", "panel_style", r#""solid""#])["changed"],
        true
    );
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"]["panel_style"], "solid");
}

#[test]
fn local_diagnostics() {
    let s = Session::new();
    let report = s.call(&["doctor"]);
    assert_eq!(report["error"]["code"], "unavailable");
    assert!(report["environment"]["tools"]["quickshell"].is_boolean());
    assert!(report["environment"]["services"]["org.bluez"].is_null());
    assert_eq!(
        report["environment"].get("screencast_portal"),
        Some(&Value::Null)
    );
    for args in [
        ["reload", "core"],
        ["stop", "other.service"],
        ["start", "--all"],
    ] {
        assert_eq!(s.call(&args)["error"]["code"], "usage");
    }
}

#[test]
fn opacity_migration() {
    let mut s = Session::new();
    fs::create_dir_all(s.path().parent().unwrap()).unwrap();
    fs::write(s.path(),json!({"version":5,"layouts":{"*":{"clock":"top_center","tray":"top_right","workspaces":"top_left","tasks":"bottom_center"}},"do_not_disturb":true,"show_seconds":false,"wallpapers":{},"overview_blur":40}).to_string()).unwrap();
    s.start();
    let v = s.call(&["config", "get"]);
    assert_eq!(v["config"]["surface_opacity"], 62);
    assert_eq!(v["config"]["do_not_disturb"], true);
    assert_eq!(
        v["config"]["layouts"]["*"]["bottom_right"],
        json!(["notifications"])
    );
    for invalid in ["-1", "101", "0.5", "true", "null", "\"75\""] {
        assert_eq!(
            s.call(&["config", "set", "surface_opacity", invalid])["error"]["code"],
            "invalid_value"
        );
    }
    for value in ["0", "100", "47"] {
        assert_eq!(
            s.call(&["config", "set", "surface_opacity", value])["changed"],
            true
        );
    }
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"]["surface_opacity"], 47);
}

#[test]
fn modular_layout_migration() {
    let mut s = Session::new();
    fs::create_dir_all(s.path().parent().unwrap()).unwrap();
    let old = json!({
        "version":6,"surface_opacity":43,"do_not_disturb":true,
        "show_seconds":false,"wallpapers":{},"overview_blur":40,"panel_style":"solid",
        "layouts":{"*":{"clock":"top_center","tasks":"hidden","tray":"bottom_left",
            "notifications":"top_left","workspaces":"hidden"}}
    });
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    let current = &s.call(&["config", "get"])["config"];
    assert_eq!(current["version"], 14);
    assert_eq!(current["surface_opacity"], 43);
    assert_eq!(
        current["fonts"],
        json!({"ui":"Onest","heading":null,"numbers":"Inter","mono":null})
    );
    assert_eq!(current["panel_style"], "solid");
    assert_eq!(
        current["layouts"],
        json!({"*":{"top_center":["island"],"bottom_left":["tray","keyboard","status_icons","ai_usage","control"],"top_left":["notifications"]}})
    );
}

#[test]
fn fonts() {
    let mut s = Session::new();
    s.start();
    let custom =
        json!({"ui":"Inter","heading":"Golos Text","numbers":"Onest","mono":"JetBrains Mono"});
    assert_eq!(
        s.call(&["config", "set", "fonts", &custom.to_string()])["config"]["fonts"],
        custom
    );
    for invalid in [
        json!({}),
        json!({"ui":""}),
        json!({"ui":"Inter","extra":false}),
        json!({"ui":null}),
        json!({"ui":"Inter","numbers":3}),
        json!({"ui":"Inter","mono":"Bad\nFont"}),
        json!({"ui":"Inter","mono":"  "}),
        json!({"ui":"Inter","mono":true}),
        json!({"ui":"Inter","heading":"Foo\nBar"}),
        json!({"ui":" Inter"}),
        json!({"ui":"Inter","numbers":"Onest "}),
        json!({"ui":"А".repeat(65)}),
    ] {
        assert_eq!(
            s.call(&["config", "set", "fonts", &invalid.to_string()])["error"]["code"],
            "invalid_value",
            "{invalid}"
        );
    }
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"]["fonts"], custom);
    s.stop();
    let mut previous: Value = serde_json::from_slice(&fs::read(s.path()).unwrap()).unwrap();
    previous["fonts"].as_object_mut().unwrap().remove("mono");
    fs::write(s.path(), previous.to_string()).unwrap();
    s.start();
    let restored = s.call(&["config", "get"]);
    assert_eq!(restored["config"]["fonts"]["heading"], "Golos Text");
    assert!(restored["config"]["fonts"]["mono"].is_null());
    let inherited = json!({"ui":"Inter","heading":null,"numbers":null,"mono":null});
    assert_eq!(
        s.call(&["config", "set", "fonts", r#"{"ui":"Inter"}"#])["config"]["fonts"],
        inherited
    );
    assert_eq!(
        s.call(&["config", "set", "fonts", &inherited.to_string()])["changed"],
        false
    );
}

#[test]
fn recording_defaults_merge_validate_and_persist() {
    let mut s = Session::new();
    s.start();
    let mut config = s.call(&["config", "get"])["config"].clone();
    s.stop();
    let defaults = json!({"format":"mkv","fps":30});
    let prefs = config["preferences"].as_object_mut().unwrap();
    assert_eq!(prefs.remove("recording"), Some(defaults.clone()));
    prefs.insert("attachment_limit_mb".into(), json!(42));
    fs::write(s.path(), config.to_string()).unwrap();
    s.start();
    let read = |s: &Session| s.call(&["config", "get"])["config"].clone();
    let set = |s: &Session, recording: Value| {
        s.call(&[
            "config",
            "set",
            "preferences",
            &json!({"recording":recording}).to_string(),
        ])
    };
    config["preferences"]["recording"] = defaults.clone();
    assert_eq!(read(&s), config);
    assert_eq!(set(&s, json!({"format":"mp4","fps":24}))["changed"], true);
    assert_eq!(
        set(&s, json!({"fps":60}))["config"]["preferences"]["recording"],
        json!({"format":"mp4","fps":60})
    );
    assert_eq!(set(&s, json!({"format":"webm"}))["changed"], true);
    s.stop();
    s.start();
    let mut saved = config.clone();
    saved["preferences"]["recording"] = json!({"format":"webm","fps":60});
    assert_eq!(read(&s), saved);
    for invalid in [
        json!({"fps":25,"format":"mkv"}),
        json!({"fps":"30"}),
        json!({"fps":24.5}),
        json!({"fps":0}),
        json!({"format":"avi"}),
        json!({"format":null}),
        json!({"codec":"vp9"}),
        json!(["mp4", 24]),
        json!([]),
        Value::Null,
    ] {
        assert_eq!(set(&s, invalid)["error"]["code"], "invalid_value");
    }
    assert_eq!(read(&s), saved);
    assert_eq!(set(&s, defaults)["changed"], true);
    assert_eq!(read(&s), config);
}

#[test]
fn shot_defaults_migrate_validate_and_persist() {
    let mut s = Session::new();
    s.start();
    let mut config = s.call(&["config", "get"])["config"].clone();
    s.stop();
    let prefs = config["preferences"].as_object_mut().unwrap();
    assert_eq!(prefs.remove("shot_weight"), Some(json!(3)));
    assert_eq!(prefs.remove("shot_color"), Some(json!("")));
    prefs.insert("auto_accent".into(), json!(true));
    fs::write(s.path(), config.to_string()).unwrap();
    s.start();
    let read = |s: &Session| s.call(&["config", "get"])["config"]["preferences"].clone();
    let set =
        |s: &Session, patch: Value| s.call(&["config", "set", "preferences", &patch.to_string()]);
    let old = read(&s);
    assert_eq!(old["shot_weight"], 3);
    assert_eq!(old["shot_color"], "");
    assert_eq!(old["auto_accent"], true);
    let update = set(&s, json!({"shot_weight":5,"shot_color":"#A1b2C3"}));
    assert_eq!(update["changed"], true);
    assert_eq!(set(&s, json!({"shot_weight":8}))["changed"], true);
    s.stop();
    s.start();
    let saved = read(&s);
    assert_eq!(saved["shot_weight"], 8);
    assert_eq!(saved["shot_color"], "#A1b2C3");
    assert_eq!(saved["auto_accent"], true);
    for invalid in [
        json!({"shot_weight":4,"shot_color":""}),
        json!({"shot_weight":5.5}),
        json!({"shot_weight":"3"}),
        json!({"shot_weight":3,"shot_color":"#abc"}),
        json!({"shot_color":"#ff00ff80"}),
        json!({"shot_color":"#12g456"}),
        json!({"shot_color":"112233"}),
        json!({"shot_color":null}),
    ] {
        assert_eq!(set(&s, invalid)["error"]["code"], "invalid_value");
    }
    assert_eq!(read(&s), saved);
    assert_eq!(
        set(&s, json!({"shot_weight":3,"shot_color":""}))["changed"],
        true
    );
    assert_eq!(read(&s), old);
}

#[test]
fn preferences_migrate_and_merge() {
    let mut s = Session::new();
    s.start();
    let mut old = s.call(&["config", "get"])["config"].clone();
    s.stop();
    old["version"] = json!(7);
    old["fonts"]["ui"] = json!("Inter");
    old.as_object_mut().unwrap().remove("preferences");
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"]["fonts"]["ui"], "Inter");
    let patch = |v: Value| s.call(&["config", "set", "preferences", &v.to_string()]);
    assert_eq!(
        patch(json!({"text_size":16,"tray_all":true}))["changed"],
        true
    );
    assert_eq!(
        patch(json!({"accent":"#ffccaa"}))["config"]["preferences"]["text_size"],
        16
    );
    for invalid in [
        json!({"radius":21}),
        json!({"motion":201}),
        json!({"rotation_minutes":5}),
        json!({"accent":"#ffaa"}),
        json!({"unknown":1}),
        json!({"rotation_folder":"../tmp"}),
        json!({"gallery_folder":"../tmp"}),
        json!({"gallery_folder":"/dev/null"}),
    ] {
        assert_eq!(patch(invalid)["error"]["code"], "invalid_value");
    }
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["accent"],
        "#ffccaa"
    );
    let reset = s.call(&["config", "set", "reset_appearance", "true"]);
    assert_eq!(reset["config"]["preferences"]["tray_all"], true);
    assert_eq!(reset["config"]["preferences"]["text_size"], 14);
}

#[test]
fn automatic_colors() {
    let mut s = Session::new();
    s.start();
    let mut config = s.call(&[
        "config",
        "set",
        "preferences",
        r##"{"accent":"#ffbb99","tint":"#112233"}"##,
    ])["config"]
        .clone();
    s.stop();
    config["version"] = json!(8);
    let prefs = config["preferences"].as_object_mut().unwrap();
    prefs.remove("auto_accent");
    prefs.remove("auto_tint");
    fs::write(s.path(), config.to_string()).unwrap();
    s.start();
    let migrated = s.call(&["config", "get"]);
    assert_eq!(migrated["config"]["preferences"]["auto_tint"], false);
    assert_eq!(migrated["config"]["preferences"]["accent"], "#ffbb99");
    assert_eq!(
        s.call(&["config", "set", "preferences", r#"{"auto_accent":1}"#])["ok"],
        false
    );
    assert_eq!(
        s.call(&[
            "config",
            "set",
            "preferences",
            r#"{"auto_accent":true,"auto_tint":true}"#
        ])["changed"],
        true
    );
    s.stop();
    s.start();
    let manual = s.call(&["config", "set", "preferences", r##"{"accent":"#ffbb99"}"##]);
    let prefs = &manual["config"]["preferences"];
    assert_eq!(prefs["auto_accent"], false);
    assert_eq!(prefs["auto_tint"], true);
    assert_eq!(prefs["tint"], "#112233");
    let reset = s.call(&["config", "set", "reset_appearance", "true"]);
    assert_eq!(reset["config"]["preferences"]["auto_tint"], false);
}

fn notify(client: &mut BufReader<UnixStream>, app: &str) {
    let request =
        json!({"v":1,"op":"notify","key":app,"app":app,"summary":"Тест","body":"message"});
    writeln!(client.get_mut(), "{request}").unwrap();
    assert_eq!(recv(client)["ok"], true);
}

#[test]
#[ignore = "uses the real one-minute retention timer"]
fn notification_retention() {
    let mut s = Session::new();
    s.start();
    notify(&mut s.connect(), "demo");
    assert_eq!(
        s.call(&["config", "set", "preferences", r#"{"retention_minutes":1}"#])["changed"],
        true
    );
    let mut watcher = s.connect();
    writeln!(
        watcher.get_mut(),
        "{}",
        json!({"v":1,"op":"watch","notifications":true})
    )
    .unwrap();
    let snapshot = recv(&mut watcher);
    assert_eq!(snapshot["unread_count"], 1);
    watcher
        .get_ref()
        .set_read_timeout(Some(Duration::from_secs(70)))
        .unwrap();
    let event = recv(&mut watcher);
    assert_eq!(event["event"], "notifications");
    assert_eq!(event["notifications"], json!([]));
    assert_eq!(event["unread_count"], 0);
    assert_eq!(event["unread"], false);
    assert_eq!(
        s.call(&["notifications", "list"])["notifications"],
        json!([])
    );
}

#[test]
fn migrate_v9_module_preferences() {
    let mut s = Session::new();
    s.start();
    let expected = s.call(&[
        "config",
        "set",
        "preferences",
        r#"{"auto_accent":true,"task_width":209,"rotation_minutes":0}"#,
    ])["config"]
        .clone();
    s.stop();
    let mut old = expected.clone();
    old["version"] = json!(9);
    for key in [
        "primary_output",
        "wireguard_uuid",
        "cursor_motion_blur",
        "clock_12h",
        "date_format",
        "current_workspace_only",
        "record_launches",
        "indicator_order",
        "hidden_indicators",
        "hidden_tray",
        "notice_rules",
        "notice_sound",
        "retention_minutes",
        "quiet_schedule",
        "quiet_start",
        "quiet_end",
    ] {
        old["preferences"]
            .as_object_mut()
            .unwrap()
            .remove(key)
            .unwrap();
    }
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"], expected);
    let patch = |p: Value| s.call(&["config", "set", "preferences", &p.to_string()]);
    let settings = json!({"wireguard_uuid":"85124dcd-14ba-42ac-9b1d-789ebbeec934","primary_output":"DP-1","cursor_motion_blur":false,"clock_12h":true,"date_format":"iso","current_workspace_only":true,"record_launches":false,"indicator_order":["sound","mic"],"hidden_indicators":["keyboard","battery","wifi","network","monitor","hex"],"hidden_tray":["Почта"],"notice_sound":true,"retention_minutes":10080,"quiet_schedule":true,"quiet_start":1439,"quiet_end":0});
    let next = patch(settings.clone());
    assert_eq!(next["changed"], true);
    for (key, value) in settings.as_object().unwrap() {
        assert_eq!(&next["config"]["preferences"][key], value);
    }
    for invalid in [
        json!({"primary_output":"DP-1\n"}),
        json!({"cursor_motion_blur":"false"}),
        json!({"date_format":"invalid"}),
        json!({"wireguard_uuid":"wg0"}),
        json!({"wireguard_uuid":"85124dcd-14ba-42ac-9b1d-789ebbeec93z"}),
        json!({"record_launches":1}),
        json!({"indicator_order":["sound","sound"]}),
        json!({"indicator_order":["keyboard"]}),
        json!({"hidden_indicators":["mic","mic"]}),
        json!({"hidden_indicators":["unknown"]}),
        json!({"hidden_tray":["a","a"]}),
        json!({"hidden_tray":[" "]}),
        json!({"hidden_tray":(0..65).map(|i|i.to_string()).collect::<Vec<_>>()}),
        json!({"notice_rules":{"x":{"banner":true,"history":false}}}),
        json!({"notice_rules":{"":{"banner":true,"sound":true,"history":true}}}),
        json!({"retention_minutes":10081}),
        json!({"quiet_start":1440}),
        json!({"quiet_end":1439}),
        json!({"quiet_end":-1,"primary_output":"DP-2"}),
    ] {
        assert_eq!(
            patch(invalid.clone())["error"]["code"],
            "invalid_value",
            "{invalid}"
        );
    }
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"], next["config"]);
}

#[test]
fn notification_history_rules() {
    let mut s = Session::new();
    s.start();
    assert_eq!(s.call(&["config","set","preferences",r#"{"notice_rules":{"Личное":{"banner":true,"sound":true,"history":false},"Почта":{"banner":false,"sound":false,"history":true}},"retention_minutes":1}"#])["changed"],true);
    let mut client = s.connect();
    for app in ["Почта", "other", "Личное"] {
        notify(&mut client, app);
    }
    let history = s.call(&["notifications", "list"]);
    assert_eq!(history["unread_count"], 2);
    assert_eq!(history["notifications"].as_array().unwrap().len(), 2);
    assert_eq!(history["notifications"][0]["app"], "other");
    assert_eq!(history["notifications"][1]["app"], "Почта");
}

#[test]
fn desktop_widgets_migrate_and_validate() {
    let mut s = Session::new();
    s.start();
    let mut old = s.call(&["config", "get"])["config"].clone();
    s.stop();
    old["version"] = json!(10);
    for key in ["widgets", "weather_city"] {
        old["preferences"].as_object_mut().unwrap().remove(key);
    }
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["widgets"],
        json!({})
    );
    let card = json!({"kind":"note","x":400,"y":500,"width":260,"height":135,"text":"Купить кофе","opacity":60});
    let wave =
        json!({"kind":"visualizer","x":0,"y":0,"width":376,"height":132,"text":"","opacity":0});
    let mut bars = wave.clone();
    let wide = json!({"kind":"visualizer","x":500,"y":1000,"width":2560,"height":605,
        "opacity":0,"text":"","visualizer_style":"curtain","full_width":true,"angle":-45,
        "smoothing":60,"gain":115,"gradient":true,"idle_wave":false});
    let update = json!({"widgets":{"DP-1":[wide]},"opencode_model":"provider/test","opencode_activity":false,"pinned_models":["a/b"],"recent_models":["x/y"],"pinned_sessions":["ses_1"]});
    let reply = s.call(&["config", "set", "preferences", &update.to_string()]);
    assert_eq!(reply["config"]["preferences"]["widgets"]["DP-1"][0], wide);
    assert_eq!(
        reply["config"]["preferences"]["pinned_models"],
        json!(["a/b"])
    );
    for patch in [
        json!({"pinned_sessions":["id","id"]}),
        json!({"pinned_models":["dup","dup"]}),
        json!({"recent_models":[""]}),
        json!({"opencode_model":" bad"}),
        json!({"opencode_model":"a\nb"}),
        json!({"opencode_model":"x".repeat(321)}),
        json!({"opencode_activity":1}),
    ] {
        assert_eq!(
            s.call(&["config", "set", "preferences", &patch.to_string()])["ok"],
            false
        );
    }
    bars["visualizer_style"] = json!("bars");
    bars["hidden"] = json!(true);
    let mut pixel = bars.clone();
    pixel["visualizer_style"] = json!("pixel");
    let saved = json!({"widgets":{"DP-1":[card.clone(),wave,bars,pixel],"DP-2":[]},"weather_city":"Казань"});
    assert_eq!(
        s.call(&["config", "set", "preferences", &saved.to_string()])["changed"],
        true
    );
    for (key, value) in [
        ("show_date", json!(true)),
        ("visualizer_style", json!("bad")),
        ("gain", json!(301)),
        ("angle", json!(-181)),
        ("smoothing", json!(101)),
        ("height", json!(16385)),
        ("face", json!("analog")),
        ("hidden", json!("yes")),
    ] {
        let mut bad = wave.clone();
        bad[key] = value;
        let patch = json!({"widgets":{"DP-1":[bad]}});
        assert_eq!(
            s.call(&["config", "set", "preferences", &patch.to_string()])["ok"],
            false
        );
    }
    for (field, val) in [
        ("visualizer_style", json!("bars")),
        ("x", json!(1001)),
        ("width", json!(1)),
        ("kind", json!("unknown")),
        ("text", json!("a".repeat(2049))),
        ("opacity", json!(101)),
    ] {
        let mut bad = card.clone();
        bad[field] = val;
        let patch = json!({"widgets":{"DP-1":[bad]}});
        assert_eq!(
            s.call(&["config", "set", "preferences", &patch.to_string()])["error"]["code"],
            "invalid_value"
        );
    }
    s.stop();
    s.start();
    let prefs = &s.call(&["config", "get"])["config"]["preferences"];
    assert_eq!(prefs["pinned_models"], json!(["a/b"]));
    assert_eq!(prefs["pinned_sessions"], json!(["ses_1"]));
    assert_eq!(prefs["recent_models"], json!(["x/y"]));
    assert_eq!(prefs["opencode_model"], "provider/test");
    assert_eq!(prefs["opencode_activity"], false);
    assert_eq!(prefs["widgets"], saved["widgets"]);
}

#[test]
fn dismiss_notification_group() {
    let mut s = Session::new();
    s.start();
    let mut client = s.connect();
    notify(&mut client, "read");
    writeln!(
        client.get_mut(),
        "{}",
        json!({"v":1,"op":"read_notifications"})
    )
    .unwrap();
    assert_eq!(recv(&mut client)["ok"], true);
    notify(&mut client, "unread");
    notify(&mut client, "keep");

    writeln!(
        client.get_mut(),
        "{}",
        json!({"v":1,"op":"watch","notifications":true})
    )
    .unwrap();
    assert_eq!(recv(&mut client)["unread_count"], 2);
    for keys in [json!(["keep", ""]), json!(["keep", "x".repeat(129)])] {
        writeln!(
            client.get_mut(),
            "{}",
            json!({"v":1,"op":"dismiss_notifications","keys":keys})
        )
        .unwrap();
        assert_eq!(recv(&mut client)["error"]["code"], "invalid_value");
    }
    writeln!(
        client.get_mut(),
        "{}",
        json!({"v":1,"op":"dismiss_notifications","keys":["read","unread","unread","unknown"]})
    )
    .unwrap();
    let event = recv(&mut client);
    assert_eq!(event["event"], "notifications");
    assert_eq!(event["unread_count"], 1);
    assert_eq!(event["notifications"].as_array().unwrap().len(), 1);
    assert_eq!(event["notifications"][0]["key"], "keep");
    assert_eq!(recv(&mut client)["ok"], true);
}

#[test]
fn widget_appearance_round_trip() {
    let mut s = Session::new();
    s.start();
    let mut cards = Vec::new();
    for (kind, options) in [
        (
            "music",
            json!({"face":"poster","cover":"disc","widget_color":"cover"}),
        ),
        (
            "music",
            json!({"face":"strip","cover":"cubes","plate_shape":"round"}),
        ),
        ("scene", json!({"cover":"vinyl","spectrum_color":"cover"})),
        (
            "network",
            json!({"graph_style":"blocks","graph_animation":"scroll"}),
        ),
        (
            "graph",
            json!({"graph_style":"wave","graph_animation":"rise","widget_color":"wall"}),
        ),
        ("visualizer", json!({"spectrum_color":"hue"})),
        (
            "clock",
            json!({"content_align":"right","plate_shadow":"soft","plate_tone":"clear","widget_color":"#1fa2CD"}),
        ),
        ("clock", json!({})),
    ] {
        let mut card =
            json!({"kind":kind,"width":360,"height":160,"x":0,"y":0,"opacity":80,"text":""});
        card.as_object_mut()
            .unwrap()
            .extend(options.as_object().unwrap().clone());
        cards.push(card);
    }
    let patch = json!({"widgets":{"DP-1": cards}});
    assert_eq!(
        s.call(&["config", "set", "preferences", &patch.to_string()])["changed"],
        true
    );
    for (key, value) in [
        ("widget_color", "cover"),
        ("widget_color", "#12345G"),
        ("content_align", "justify"),
        ("plate_shadow", "blur"),
        ("plate_shape", "point"),
        ("plate_tone", ""),
        ("graph_style", "dots"),
        ("graph_animation", "none"),
        ("spectrum_color", "theme"),
        ("cover", "sharp"),
        ("face", "poster"),
    ] {
        let mut card = cards.last().unwrap().clone();
        card[key] = json!(value);
        let bad = json!({"widgets":{"DP-1":[card]}});
        assert_eq!(
            s.call(&["config", "set", "preferences", &bad.to_string()])["ok"],
            false,
            "{key}"
        );
    }
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["widgets"],
        patch["widgets"]
    );
}

#[test]
fn music_scene_widgets_round_trip() {
    let mut s = Session::new();
    s.start();
    let plain =
        json!({"kind":"scene", "width":320, "height":112, "x":0, "y":0, "opacity":0, "text":""});
    let mut scenes = vec![plain.clone()];
    let mut spectra = Vec::new();
    for (i, style) in [
        "line", "dots", "flame", "fall", "ring", "stars", "city", "rain",
    ]
    .iter()
    .enumerate()
    {
        let mut scene = json!({"kind":"scene", "width":920, "height":300, "x":0, "y":0,
            "opacity":75, "text":"", "visualizer_style":style, "gradient":true,
            "idle_wave":false, "gain":300, "smoothing":100, "angle":-180});
        scene["behind_object"] = json!(i % 2 == 0);
        let mut viz = scene.clone();
        viz["kind"] = json!("visualizer");
        spectra.push(viz);
        scene["face"] = json!(["stage", "turntable", "lyrics", "city"][i % 4]);
        scenes.push(scene);
    }
    let patch = json!({"widgets":{"DP-1": scenes,"DP-2": spectra}});
    assert_eq!(
        s.call(&["config", "set", "preferences", &patch.to_string()])["changed"],
        true
    );
    for (key, value) in [
        ("behind_object", json!("yes")),
        ("face", json!("vinyl")),
        ("width", json!(319)),
        ("height", json!(111)),
        ("width", json!(16385)),
        ("full_width", json!(true)),
        ("show_seconds", json!(true)),
        ("gain", json!(301)),
        ("visualizer_style", json!("unknown")),
    ] {
        let mut invalid = plain.clone();
        invalid[key] = value;
        let bad = json!({"widgets":{"DP-1":[invalid]}});
        assert_eq!(
            s.call(&["config", "set", "preferences", &bad.to_string()])["ok"],
            false,
            "{key}"
        );
    }
    let mut wrong_kind = plain;
    wrong_kind["kind"] = json!("music");
    wrong_kind["face"] = json!("stage");
    let bad = json!({"widgets":{"DP-1":[wrong_kind]}});
    assert_eq!(
        s.call(&["config", "set", "preferences", &bad.to_string()])["ok"],
        false
    );
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["widgets"],
        patch["widgets"]
    );
}

#[test]
fn widget_clock_fields_survive_restart() {
    let mut s = Session::new();
    s.start();
    let mut old = s.call(&["config", "get"])["config"].clone();
    s.stop();
    old["version"] = json!(11);
    let mut clock =
        json!({"kind":"clock","width":260,"height":158,"x":0,"y":0,"opacity":70,"text":""});
    old["preferences"]["widgets"] = json!({"DP-1":[clock.clone()]});
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["widgets"]["DP-1"][0],
        clock
    );
    clock["material_background"] = json!(false);
    clock["face"] = json!("arc");
    clock["show_date"] = json!(false);
    clock["show_weekday"] = json!(true);
    clock["show_seconds"] = json!(false);
    let patch = |item: &Value| json!({"widgets":{"DP-1":[item]}}).to_string();
    assert_eq!(
        s.call(&["config", "set", "preferences", &patch(&clock)])["changed"],
        true
    );
    for (field, val) in [
        ("material_background", json!(1)),
        ("face", json!("month")),
        ("face", json!("forecast")),
        ("face", json!("cpu")),
        ("face", json!("vinyl")),
        ("face", json!("unknown")),
        ("show_date", json!(0)),
        ("show_weekday", json!("yes")),
        ("show_seconds", json!(1)),
        ("kind", json!("note")),
    ] {
        let mut bad = clock.clone();
        bad[field] = val;
        assert_eq!(
            s.call(&["config", "set", "preferences", &patch(&bad)])["error"]["code"],
            "invalid_value"
        );
    }
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["widgets"]["DP-1"][0],
        clock
    );
}

#[test]
fn desktop_services_survive_upgrade_and_restart() {
    let mut s = Session::new();
    s.start();
    let mut old = s.call(&["config", "get"])["config"].clone();
    s.stop();
    let prefs = old["preferences"].as_object_mut().unwrap();
    for key in ["calendar", "clipboard_history", "gallery_folder", "theme"] {
        prefs.remove(key);
    }
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    let fresh = s.call(&["config", "get"]);
    assert_eq!(fresh["config"]["preferences"]["clipboard_history"], false);
    assert_eq!(fresh["config"]["preferences"]["calendar"], Value::Null);
    assert_eq!(fresh["config"]["preferences"]["theme"], "dark");
    assert_eq!(
        s.call(&["config", "set", "preferences", r#"{"theme":"blue"}"#])["ok"],
        false
    );
    let account = json!({"url":"https://example.org/dav/","user":"demo"});
    let patch = json!({"calendar":account,"clipboard_history":true,"gallery_folder":s.root,"theme":"light"});
    assert_eq!(
        s.call(&["config", "set", "preferences", &patch.to_string()])["changed"],
        true
    );
    s.stop();
    s.start();
    let config = s.call(&["config", "get"]);
    for key in ["calendar", "clipboard_history", "gallery_folder", "theme"] {
        assert_eq!(config["config"]["preferences"][key], patch[key]);
    }
    assert_eq!(
        s.call(&["config", "set", "preferences", r#"{"calendar":null}"#])["changed"],
        true
    );
    let config = s.call(&["config", "get"]);
    assert_eq!(config["config"]["preferences"]["calendar"], Value::Null);
    assert_eq!(config["config"]["preferences"]["clipboard_history"], true);
}

#[test]
fn rawline_key_is_private() {
    let session = Session::new();
    let path = session.path().with_file_name("throne.key");
    let submit = |key: &str, ok: bool| {
        let mut child = session
            .cmd()
            .args(["rawline", "key"])
            .stdin(std::process::Stdio::piped())
            .stdout(std::process::Stdio::piped())
            .stderr(std::process::Stdio::piped())
            .spawn()
            .unwrap();
        writeln!(child.stdin.take().unwrap(), "{key}").unwrap();
        let reply = child.wait_with_output().unwrap();
        assert_eq!(reply.status.success(), ok);
        assert!(!String::from_utf8_lossy(&reply.stdout).contains(key));
        assert!(!String::from_utf8_lossy(&reply.stderr).contains(key));
    };
    let valid = "a".repeat(43);
    submit(&valid, true);
    assert_eq!(
        fs::metadata(&path).unwrap().permissions().mode() & 0o777,
        0o600
    );
    submit(&"x".repeat(44), false);
    submit(&"=".repeat(43), false);
    assert_eq!(fs::read_to_string(path).unwrap(), valid);
    assert!(!session.path().exists());
}

#[test]
fn profile_v13_keeps_usage_and_explicit_logo_on_next_write() {
    let mut s = Session::new();
    s.start();
    let mut profile = s.call(&["config", "get"])["config"].clone();
    s.stop();
    assert_eq!(profile["preferences"]["integrations"]["logo"], "hoshira");
    profile["version"] = json!(13);
    profile["ai_usage_percent"] = json!(false);
    profile["ai_usage_minutes"] = json!(15);
    profile["preferences"]["integrations"]["logo"] = json!("system");
    fs::write(s.path(), profile.to_string()).unwrap();
    s.start();
    profile["version"] = json!(14);
    assert_eq!(s.call(&["config", "get"])["config"], profile);
    assert_eq!(
        s.call(&["config", "set", "show_seconds", "true"])["changed"],
        true
    );
    profile["show_seconds"] = json!(true);
    assert_eq!(
        serde_json::from_slice::<Value>(&fs::read(s.path()).unwrap()).unwrap(),
        profile
    );
}

#[test]
fn integration_profiles_are_opt_in_and_reversible() {
    let mut s = Session::new();
    let home = s.root.join(".config/kitty");
    fs::create_dir_all(&home).unwrap();
    let original = "# example\nmap ctrl+shift+v paste_from_clipboard\n";
    let conf = home.join("kitty.conf");
    let palette = home.join("hoshira.conf");
    fs::write(&conf, original).unwrap();
    let bin = s.root.join("kitty");
    fs::write(&bin, "#!/bin/sh\nexit 1\n").unwrap();
    fs::set_permissions(&bin, fs::Permissions::from_mode(0o700)).unwrap();
    s.start();
    let sync = |s: &Session| -> Value {
        let out = s
            .cmd()
            .env("PATH", &s.root)
            .env_remove("WAYLAND_DISPLAY")
            .args(["integrations", "sync"])
            .output()
            .unwrap();
        serde_json::from_slice(&out.stdout).unwrap()
    };
    let default = s.call(&["config", "get"]);
    assert_eq!(default["config"]["preferences"]["auto_width"], false);
    assert_eq!(
        default["config"]["preferences"]["integrations"]["kitty"],
        false
    );
    assert_eq!(
        s.call(&["integrations", "preview", "kitty"])["files"]
            .as_array()
            .unwrap()
            .len(),
        2
    );
    assert!(!palette.exists());
    for invalid in [
        json!({"opacity":3}),
        json!({"cursor":"../bad"}),
        json!({"logo":"oops"}),
        json!({"cursor_size":4}),
        json!({"foo":true}),
    ] {
        assert_eq!(
            s.call(&[
                "config",
                "set",
                "preferences",
                &json!({"integrations":invalid}).to_string()
            ])["ok"],
            false
        );
    }
    assert_eq!(
        s.call(&[
            "config",
            "set",
            "preferences",
            r#"{"auto_width":true,"integrations":{"kitty":true}}"#
        ])["ok"],
        true
    );
    assert_eq!(sync(&s)["ok"], true);
    let generated = fs::read_to_string(&conf).unwrap();
    assert!(generated.contains(original));
    assert!(palette.exists());
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["auto_width"],
        true
    );
    assert_eq!(sync(&s)["ok"], true);
    assert_eq!(fs::read_to_string(&conf).unwrap(), generated);
    fs::write(&conf, "my edits").unwrap();
    assert_eq!(sync(&s)["ok"], false);
    assert_eq!(fs::read_to_string(&conf).unwrap(), "my edits");
    fs::write(&conf, generated).unwrap();
    assert_eq!(
        s.call(&[
            "config",
            "set",
            "preferences",
            r#"{"integrations":{"kitty":false}}"#
        ])["ok"],
        true
    );
    assert_eq!(sync(&s)["ok"], true);
    assert_eq!(fs::read_to_string(&conf).unwrap(), original);
    assert!(!palette.exists());
}

#[test]
fn game_scope_and_sound_migrate_and_persist() {
    let mut s = Session::new();
    s.start();
    let mut config = s.call(&["config", "get"])["config"].clone();
    s.stop();
    let prefs = config["preferences"].as_object_mut().unwrap();
    assert_eq!(prefs.remove("game_scope"), Some(json!("all")));
    assert_eq!(prefs.remove("game_pause_sound"), Some(json!(true)));
    prefs.insert("game_pause_notifications".into(), json!(false));
    fs::write(s.path(), config.to_string()).unwrap();
    s.start();
    let loaded = s.call(&["config", "get"]);
    assert_eq!(loaded["config"]["preferences"]["game_pause_sound"], false);
    assert_eq!(loaded["config"]["preferences"]["game_scope"], "all");
    let updated = s.call(&[
        "config",
        "set",
        "preferences",
        r#"{"game_scope":"game","game_pause_notifications":true}"#,
    ]);
    assert_eq!(updated["ok"], true);
    s.stop();
    s.start();
    let saved = s.call(&["config", "get"]);
    let prefs = &saved["config"]["preferences"];
    assert_eq!(prefs["game_pause_sound"], false);
    assert_eq!(prefs["game_pause_notifications"], true);
    assert_eq!(prefs["game_scope"], "game");
}

#[test]
fn game_mode_settings() {
    let mut s = Session::new();
    s.start();
    let off = s.call(&["game"]);
    assert_eq!(
        off,
        json!({"v":1,"ok":true,"mode":"off","active":false,"sources":[],"returning":false})
    );
    for invalid in [
        json!({"game_mode":"maybe"}),
        json!({"game_scope":"unknown"}),
        json!({"game_pause_sound":"false"}),
        json!({"game_apps":["id"]}),
        json!({"game_apps":{"":"auto"}}),
        json!({"game_apps":{" bad":"never"}}),
        json!({"game_apps":{"id":"sometimes"}}),
        json!({"game_apps":{"UPPER":"always"}}),
        json!({"game_apps":{"x".repeat(257):"auto"}}),
        json!({"game_apps":(0..65).map(|x|(x.to_string(),"always")).collect::<std::collections::BTreeMap<_,_>>()}),
        json!({"game_pause_motion":0}),
    ] {
        assert_eq!(
            s.call(&["config", "set", "preferences", &invalid.to_string()])["error"]["code"],
            "invalid_value"
        );
    }
    assert_eq!(s.call(&["game"]), off);
    let before = s.call(&["config", "get"])["config"].clone();
    let mut clients = [s.connect(), s.connect()];
    for c in &mut clients {
        writeln!(
            c.get_mut(),
            "{}",
            json!({"v":1,"op":"watch","desktop":true})
        )
        .unwrap();
        assert_eq!(recv(c)["game_active"], false);
    }
    let on = s.call(&["game", "on"]);
    assert_eq!(on["active"], true);
    for c in &mut clients {
        let event = recv(c);
        assert_eq!(event["event"], "changed");
        assert_eq!(event["game_active"], true);
    }
    s.stop();
    s.start();
    assert_eq!(s.call(&["game"]), on);
    assert_eq!(s.call(&["game", "auto"])["active"], false);
    assert_eq!(s.call(&["game", "off"]), off);
    assert_eq!(s.call(&["config", "get"])["config"], before);
}

fn game_session() -> (Session, BufReader<UnixStream>, BufReader<UnixStream>) {
    use std::os::unix::net::UnixListener;
    let mut s = Session::new();
    let socket = s.root.join("niri.sock");
    let listener = UnixListener::bind(&socket).unwrap();
    listener.set_nonblocking(true).unwrap();
    let mut cmd = s.cmd();
    cmd.env("NIRI_SOCKET", &socket);
    s.start_with(cmd);
    let mut stream = (0..100)
        .find_map(|_| {
            if let Ok((stream, _)) = listener.accept() {
                return Some(BufReader::new(stream));
            }
            thread::sleep(Duration::from_millis(10));
            None
        })
        .expect("Niri subscription");
    stream
        .get_ref()
        .set_read_timeout(Some(Duration::from_secs(2)))
        .unwrap();
    assert_eq!(recv(&mut stream), "EventStream");
    writeln!(stream.get_mut(), "{}", json!({"Ok":"Handled"})).unwrap();
    let mut ui = s.connect();
    writeln!(
        ui.get_mut(),
        "{}",
        json!({"v":1,"op":"watch","desktop":true})
    )
    .unwrap();
    assert_eq!(recv(&mut ui)["game_active"], false);
    drop(listener);
    (s, stream, ui)
}

#[test]
fn game_mode_follows_active_windows() {
    let (mut s, mut stream, mut ui) = game_session();
    let mut event = |data: Value, expect: bool| {
        writeln!(stream.get_mut(), "{data}").unwrap();
        let reply = recv(&mut ui);
        assert_eq!(reply["event"], "desktop");
        assert_eq!(reply["game_active"], expect);
    };
    event(
        json!({"WorkspacesChanged":{"workspaces":[
            {"id":1,"idx":1,"output":"A","is_focused":true,"is_active":true,"active_window_id":1},
            {"id":2,"idx":1,"output":"B","is_focused":false,"is_active":true,"active_window_id":2},
            {"id":3,"idx":2,"output":"B","is_focused":false,"is_active":false}
        ]}}),
        false,
    );
    event(
        json!({"WindowsChanged":{"windows":[
            {"id":1,"workspace_id":1,"app_id":"steam","is_focused":true},
            {"id":2,"workspace_id":2,"app_id":"steam_app_123","is_focused":false},
            {"id":3,"workspace_id":2,"app_id":"steam_app_123_helper","is_focused":false}
        ]}}),
        false,
    );
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["game_apps"],
        json!({})
    );
    assert_eq!(s.call(&["game", "auto"])["active"], true);
    let enabled = recv(&mut ui);
    assert_eq!(enabled["game_sources"], json!(["steam_app_123"]));
    assert_eq!(enabled["game_outputs"], json!(["B"]));
    assert_eq!(
        enabled["config"]["preferences"]["game_apps"],
        json!({"steam_app_123":"auto"})
    );
    let mut event = |ui: &mut BufReader<UnixStream>, data: Value| {
        writeln!(stream.get_mut(), "{data}").unwrap();
        recv(ui)
    };
    let rule = |ui: &mut BufReader<UnixStream>, id: &str, rule: &str| {
        let reply = s.call(&[
            "config",
            "set",
            "game_rule",
            &json!({"app_id":id,"rule":rule}).to_string(),
        ]);
        assert_eq!(reply["changed"], true);
        let msg = recv(ui);
        assert_eq!(msg["event"], "changed");
        msg
    };
    let focus =
        |id| json!({"WorkspaceActiveWindowChanged":{"workspace_id":2,"active_window_id":id}});
    assert_eq!(
        event(
            &mut ui,
            json!({"WorkspaceActivated":{"id":3,"focused":false}})
        )["game_active"],
        false
    );
    assert_eq!(
        event(
            &mut ui,
            json!({"WorkspaceActivated":{"id":2,"focused":false}})
        )["game_active"],
        true
    );
    assert_eq!(event(&mut ui, focus(3))["game_returning"], true);
    assert_eq!(
        rule(&mut ui, "Steam_App_123", "never")["game_active"],
        false
    );
    assert_eq!(event(&mut ui, focus(2))["game_active"], false);
    assert_eq!(rule(&mut ui, "steam_app_123", "auto")["game_active"], true);
    assert_eq!(event(&mut ui, focus(3))["game_returning"], true);
    assert_eq!(
        event(&mut ui, json!({"WindowClosed":{"id":2}}))["game_active"],
        false
    );
    assert_eq!(
        event(
            &mut ui,
            json!({"WindowOpenedOrChanged":{"window":{
                "id":2,"workspace_id":2,"app_id":"Custom.Game","is_focused":false,"title":"private title"
            }}})
        )["game_active"],
        false
    );
    assert_eq!(event(&mut ui, focus(2))["game_active"], false);
    let added = rule(&mut ui, " Custom.GAME ", "always");
    assert_eq!(added["game_active"], true);
    assert_eq!(added["game_sources"], json!(["custom.game"]));
    assert!(
        !fs::read_to_string(s.path())
            .unwrap()
            .contains("private title")
    );
    assert_eq!(rule(&mut ui, "custom.game", "auto")["game_active"], false);
    assert_eq!(rule(&mut ui, "custom.game", "forget")["game_active"], false);
    let steam = |title: &str| {
        json!({"WindowOpenedOrChanged":{"window":{
            "id":2,"workspace_id":2,"app_id":"steam_app_456","is_focused":false,"title":title
        }}})
    };
    let remembered = event(&mut ui, steam("A"));
    assert_eq!(remembered["event"], "changed");
    assert_eq!(
        remembered["config"]["preferences"]["game_apps"]["steam_app_456"],
        "auto"
    );
    assert_eq!(recv(&mut ui)["event"], "desktop");
    rule(&mut ui, "steam_app_456", "forget");
    assert_eq!(event(&mut ui, steam("B"))["event"], "desktop");
    assert_eq!(event(&mut ui, focus(3))["game_returning"], true);
    drop(stream);
    let lost = recv(&mut ui);
    assert_eq!(lost["desktop"], Value::Null);
    assert_eq!(lost["game_active"], false);
    assert_eq!(lost["game_outputs"], json!([]));
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["game_apps"],
        json!({"steam_app_123":"auto"})
    );
    assert_eq!(s.call(&["game"])["active"], false);
}

#[test]
#[ignore = "waits for the 10-second game grace period"]
fn game_mode_live_deadline() {
    let (s, mut stream, mut ui) = game_session();
    let app = json!({"app_id":"test.game","rule":"always"});
    assert_eq!(
        s.call(&["config", "set", "game_rule", &app.to_string()])["ok"],
        true
    );
    assert_eq!(recv(&mut ui)["event"], "changed");
    assert_eq!(s.call(&["game", "auto"])["active"], false);
    assert_eq!(recv(&mut ui)["event"], "changed");
    for data in [
        json!({"WorkspacesChanged":{"workspaces":[{"id":1,"idx":1,"output":"A","is_focused":true,"is_active":true,"active_window_id":1}]}}),
        json!({"WindowsChanged":{"windows":[{"id":1,"workspace_id":1,"app_id":"test.game","is_focused":true}]}}),
    ] {
        writeln!(stream.get_mut(), "{data}").unwrap();
        assert_eq!(recv(&mut ui)["event"], "desktop");
    }
    assert_eq!(s.call(&["game"])["active"], true);
    let start = std::time::Instant::now();
    writeln!(
        stream.get_mut(),
        "{}",
        json!({"WorkspaceActiveWindowChanged":{"workspace_id":1,"active_window_id":2}})
    )
    .unwrap();
    assert_eq!(recv(&mut ui)["game_returning"], true);
    ui.get_ref()
        .set_read_timeout(Some(Duration::from_secs(14)))
        .unwrap();
    let expired = recv(&mut ui);
    assert_eq!(expired["event"], "game");
    assert_eq!(expired["game_active"], false);
    assert_eq!(expired["game_outputs"], json!([]));
    assert!(start.elapsed() >= Duration::from_secs(10));
    assert_eq!(s.call(&["game"])["active"], false);
}

#[test]
fn appearance_policy_and_feature_preferences() {
    let mut s = Session::new();
    s.start();
    let prefs =
        |session: &Session| session.call(&["config", "get"])["config"]["preferences"].clone();
    let before = prefs(&s);
    assert_eq!(before["theme_mode"], "manual");
    assert_eq!(before["glass_material"], "classic");
    assert_eq!(before["component_style"], "classic");
    assert_eq!(before["edge_attached"], false);
    let mut old = s.call(&["config", "get"])["config"].clone();
    s.stop();
    for key in ["glass_material", "component_style", "edge_attached"] {
        old["preferences"].as_object_mut().unwrap().remove(key);
    }
    old["surface_opacity"] = json!(47);
    fs::write(s.path(), old.to_string()).unwrap();
    s.start();
    assert_eq!(prefs(&s), before);
    assert_eq!(s.call(&["config", "get"])["config"]["surface_opacity"], 47);
    for patch in [
        json!({"glass_material":"unknown","theme":"light"}),
        json!({"glass_material":1}),
        json!({"component_style":"unknown","radius":0}),
        json!({"edge_attached":"true"}),
        json!({"theme_mode":"random"}),
        json!({"attachment_limit_mb":0}),
        json!({"attachment_limit_mb":2001}),
        json!({"light_start":1440}),
        json!({"dark_start":480}),
        json!({"game_scope":"all_except_current"}),
    ] {
        assert_eq!(
            s.call(&["config", "set", "preferences", &patch.to_string()])["ok"],
            false
        );
        assert_eq!(prefs(&s), before);
    }
    let patch = json!({
        "glass_material":"glow","component_style":"expressive","edge_attached":true,"radius":0,
        "attachment_limit_mb":25,"theme_mode":"schedule","light_start":1230,"dark_start":390,
        "game_scope":"game","game_pause_sound":false,
        "notice_rules":{"Example":{"banner":true,"history":true,"sound":false,"progress":false}},
        "widgets":{"DP-1":[{"kind":"clock","x":0,"y":0,"width":280,"height":128,"text":"","opacity":30,"local_contrast":true}]}
    });
    assert_eq!(
        s.call(&["config", "set", "preferences", &patch.to_string()])["ok"],
        true
    );
    s.stop();
    s.start();
    let after = prefs(&s);
    for (key, value) in patch.as_object().unwrap() {
        assert_eq!(&after[key], value, "{key}");
    }
    assert_eq!(
        s.call(&["config", "set", "reset_appearance", "true"])["ok"],
        true
    );
    let reset = prefs(&s);
    for key in [
        "theme_mode",
        "light_start",
        "dark_start",
        "glass_material",
        "component_style",
        "edge_attached",
        "radius",
    ] {
        assert_eq!(reset[key], before[key]);
    }
    assert_eq!(reset["widgets"], after["widgets"]);
}

#[test]
fn idle_intervals() {
    let mut s = Session::new();
    s.start();
    for key in [
        "idle_lock_minutes",
        "idle_screen_minutes",
        "idle_sleep_minutes",
    ] {
        assert_eq!(s.call(&["config", "get"])["config"]["preferences"][key], 0);
        let set = |n| json!({(key):n}).to_string();
        assert_eq!(
            s.call(&["config", "set", "preferences", &set(1440)])["ok"],
            true
        );
        assert_eq!(
            s.call(&["config", "set", "preferences", &set(1441)])["error"]["code"],
            "invalid_value"
        );
        assert_eq!(
            s.call(&["config", "get"])["config"]["preferences"][key],
            1440
        );
    }
}

#[test]
fn update_checks_are_opt_in() {
    let mut s = Session::new();
    s.start();
    let prefs = &s.call(&["config", "get"])["config"]["preferences"];
    assert_eq!(prefs["update_interval_hours"], 0);
    assert_eq!(prefs["update_aur"], false);
    for n in [6, 12, 24, 0, 1, 255] {
        let patch = json!({"update_interval_hours":n,"update_aur":true});
        assert_eq!(
            s.call(&["config", "set", "preferences", &patch.to_string()])["ok"],
            matches!(n, 0 | 6 | 12 | 24)
        );
    }
}

#[test]
fn osd_settings_round_trip() {
    let mut s = Session::new();
    s.start();
    let config = || s.call(&["config", "get"])["config"]["preferences"]["osd"].clone();
    assert_eq!(
        config(),
        json!({"keyboard":true,"mic":true,"brightness":true,"sound":true,"position":4,"output":"","duration_ms":950})
    );
    let patch = |v: Value| {
        s.call(&[
            "config",
            "set",
            "preferences",
            &json!({"osd":v}).to_string(),
        ])
    };
    assert_eq!(
        patch(json!({"duration_ms":1250,"position":8,"output":"DP-3"}))["ok"],
        true
    );
    assert_eq!(patch(json!({"mic":false}))["ok"], true);
    let expected = config();
    assert_eq!(expected["duration_ms"], 1250);
    assert_eq!(expected["mic"], false);
    for invalid in [
        json!({"position":9}),
        json!({"duration_ms":299}),
        json!({"duration_ms":3001}),
        json!({"output":"a\nb"}),
        json!({"bad":true}),
    ] {
        assert_eq!(patch(invalid)["ok"], false);
    }
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["osd"],
        expected
    );
}

#[test]
fn switcher_settings_round_trip() {
    let mut s = Session::new();
    s.start();
    let mut legacy = s.call(&["config", "get"])["config"].clone();
    s.stop();
    legacy["preferences"]
        .as_object_mut()
        .unwrap()
        .remove("switcher");
    fs::write(s.path(), legacy.to_string()).unwrap();
    s.start();
    let prefs = || s.call(&["config", "get"])["config"]["preferences"].clone();
    assert_eq!(
        prefs()["switcher"],
        json!({"thumbnail_scale":100,"current_workspace_only":false})
    );
    let patch = |v: Value| {
        s.call(&[
            "config",
            "set",
            "preferences",
            &json!({"switcher":v}).to_string(),
        ])
    };
    for scale in [75, 125] {
        assert_eq!(patch(json!({"thumbnail_scale":scale}))["ok"], true);
    }
    assert_eq!(patch(json!({"current_workspace_only":true}))["ok"], true);
    let expected = json!({"thumbnail_scale":125,"current_workspace_only":true});
    assert_eq!(prefs()["switcher"], expected);
    assert_eq!(prefs()["current_workspace_only"], false);
    for invalid in [
        json!({"thumbnail_scale":101}),
        json!({"current_workspace_only":1}),
        json!({"other":true}),
    ] {
        assert_eq!(patch(invalid)["ok"], false);
    }
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["switcher"],
        expected
    );
}

#[test]
fn activity_requires_opt_in_and_stops_when_idle() {
    let (mut s, mut stream, mut ui) = game_session();
    writeln!(
        stream.get_mut(),
        "{}",
        json!({"WindowsChanged":{"windows":[
            {"id":1,"app_id":"kitty","title":"private","is_focused":true}
        ]}})
    )
    .unwrap();
    assert_eq!(recv(&mut ui)["event"], "desktop");
    let sync = |ui: &mut BufReader<UnixStream>, active: bool| {
        writeln!(
            ui.get_mut(),
            "{}",
            json!({"v":1,"op":"activity_state","active":active,"offset":0})
        )
        .unwrap();
        assert_eq!(recv(ui)["ok"], true);
    };
    sync(&mut ui, true);
    assert_eq!(s.call(&["activity", "get"])["days"], json!([]));
    let file = s.root.join(".local/state/hoshira/activity.json");
    assert!(!file.exists());
    assert_eq!(
        s.call(&[
            "config",
            "set",
            "preferences",
            r#"{"activity_tracking":true,"mic_ducking":true}"#
        ])["ok"],
        true
    );
    assert_eq!(recv(&mut ui)["event"], "changed");
    sync(&mut ui, true);
    thread::sleep(Duration::from_millis(1100));
    sync(&mut ui, false);
    let response = s.call(&["activity", "get"]);
    assert!(response["days"][0]["apps"]["kitty"].as_u64().unwrap() >= 1);
    assert!(!fs::read_to_string(&file).unwrap().contains("private"));
    assert_eq!(
        fs::metadata(&file).unwrap().permissions().mode() & 0o777,
        0o600
    );
    s.stop();
    s.start();
    assert_eq!(s.call(&["activity", "get"]), response);
    assert_eq!(s.call(&["activity", "clear"])["ok"], true);
    assert!(!file.exists());
    assert_eq!(s.call(&["activity", "get"])["days"], json!([]));
}

#[test]
fn naomi_chat_configuration() {
    let mut s = Session::new();
    s.start();
    let mut existing = s.call(&["config", "get"])["config"].clone();
    s.stop();
    let prefs = &mut existing["preferences"];
    assert_eq!(prefs["naomi_fit_area"], true);
    for key in ["naomi_fit_area", "naomi_chat", "ai", "naomi_hidden_until"] {
        prefs.as_object_mut().unwrap().remove(key);
    }
    prefs["naomi_scale"] = json!(94);
    fs::write(s.path(), existing.to_string()).unwrap();
    s.start();
    let patch = |p: Value| s.call(&["config", "set", "preferences", &p.to_string()]);
    let cfg = s.call(&["config", "get"]);
    let prefs = &cfg["config"]["preferences"];
    assert_eq!(prefs["naomi_fit_area"], false);
    assert_eq!(prefs["naomi_scale"], 94);
    assert_eq!(prefs["ai"]["enabled"], false);
    assert_eq!(prefs["ai"]["base_url"], "http://127.0.0.1:8080/v1");
    assert_eq!(prefs["naomi_chat"]["count"], 5);
    for p in [
        json!({"ai":{"api_key":"forbidden"}}),
        json!({"ai":{"provider":"other"}}),
        json!({"ai":{"thinking":"full"}}),
        json!({"ai":{"timeout":0}}),
        json!({"ai":{"top_p":0.0}}),
        json!({"ai":{"context":1024}}),
        json!({"naomi_hidden_until":-2}),
        json!({"naomi_chat":{"name":" ","enabled":true}}),
        json!({"naomi_chat":{"count":11}}),
    ] {
        assert_eq!(patch(p)["error"]["code"], "invalid_value");
    }
    for url in [
        "not-url",
        "file:///tmp",
        "http://",
        "http://host:0",
        "http://bad:port",
        "https://user:key@host",
        "https://host/?key=x",
        "http://host\n",
    ] {
        assert_eq!(
            patch(json!({"ai":{"base_url":url}}))["error"]["code"],
            "invalid_value"
        );
    }
    assert_eq!(
        patch(
            json!({"naomi_chat":{"enabled":true,"name":"空"},"ai":{"enabled":true,"base_url":"http://[::1]:8080/v1","model":"Лиса","thinking":"on"},"naomi_hidden_until":-1})
        )["ok"],
        true
    );
    let next = patch(json!({"naomi_chat":{"count":3},"ai":{"model":"другая"}}));
    let prefs = &next["config"]["preferences"];
    assert_eq!(prefs["ai"]["base_url"], "http://[::1]:8080/v1");
    assert_eq!(prefs["naomi_chat"]["name"], "空");
    assert_eq!(prefs["ai"]["thinking"], "auto");
    assert_eq!(prefs["naomi_hidden_until"], -1);
    s.stop();
    s.start();
    assert_eq!(s.call(&["config", "get"])["config"], next["config"]);
}

#[path = "core/umbriel.rs"]
mod umbriel;

#[path = "core/night_light.rs"]
mod night_light;

#[test]
fn common_profile_glass_migration() {
    let mut s = Session::new();
    s.start();
    s.stop();
    let mut profile: Value = serde_json::from_slice(&fs::read(s.path()).unwrap()).unwrap();
    profile["preferences"]
        .as_object_mut()
        .unwrap()
        .remove("glass_material");
    profile["show_seconds"] = true.into();
    let old = serde_json::to_vec(&profile).unwrap();
    fs::write(s.path(), &old).unwrap();
    s.start();
    let loaded = s.call(&["config", "get"]);
    assert_eq!(loaded["config"]["preferences"]["glass_material"], "classic");
    assert_eq!(loaded["config"]["show_seconds"], true);
    assert_eq!(fs::read(s.path()).unwrap(), old);
    assert_eq!(
        s.call(&[
            "config",
            "set",
            "preferences",
            r#"{"glass_material":"prism"}"#
        ])["ok"],
        true
    );
    s.stop();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["glass_material"],
        "prism"
    );
}

#[test]
fn desktop_effects_are_opt_in() {
    let mut s = Session::new();
    s.start();
    assert_eq!(
        s.call(&["config", "get"])["config"]["preferences"]["desktop_effect"],
        ""
    );
    for value in ["snow", "rain", "sakura", "fireflies", ""] {
        let patch = json!({"desktop_effect":value}).to_string();
        assert_eq!(
            s.call(&["config", "set", "preferences", &patch])["ok"],
            true
        );
    }
    assert_eq!(
        s.call(&[
            "config",
            "set",
            "preferences",
            r#"{"desktop_effect":"unknown"}"#
        ])["error"]["code"],
        "invalid_value"
    );
}

#[test]
fn layer_cache_keys_are_not_paths() {
    let mut s = Session::new();
    s.start();
    let token = "b".repeat(64);
    for (file, key, ok) in [
        ("*", "../unsafe", false),
        ("relative", &token, false),
        ("/a #1.png", &token, true),
        ("*", &token, true),
    ] {
        let patch = json!({"wall_layers":{(file):key}}).to_string();
        assert_eq!(s.call(&["config", "set", "preferences", &patch])["ok"], ok);
    }
}
