//! Isolated socket and HOME. No session, systemd unit or desktop notification service.
use serde_json::{Value, json};
use std::{
    fs,
    io::{BufRead, BufReader, Write},
    os::unix::{
        fs::{DirBuilderExt, PermissionsExt},
        net::{UnixListener, UnixStream},
    },
    path::PathBuf,
    process::{Child, Command},
    thread,
    time::{Duration, SystemTime, UNIX_EPOCH},
};

struct Fixture {
    dir: PathBuf,
    core: Option<Child>,
}
impl Fixture {
    fn new() -> Self {
        let dir = PathBuf::from(format!(
            "/tmp/hoshira-notice-{}-{}",
            std::process::id(),
            thread::current().name().unwrap()
        ));
        fs::DirBuilder::new().mode(0o700).create(&dir).unwrap();
        let mut f = Self { dir, core: None };
        f.start();
        f
    }
    fn start(&mut self) {
        self.core = Some(
            Command::new(env!("CARGO_BIN_EXE_hoshira"))
                .env_clear()
                .env("PATH", "/usr/bin")
                .env("HOME", &self.dir)
                .env("TZ", "UTC")
                .env("XDG_RUNTIME_DIR", &self.dir)
                .env("XDG_STATE_HOME", self.dir.join("state"))
                .env(
                    "DBUS_SESSION_BUS_ADDRESS",
                    "unix:path=/nonexistent/hoshira-test",
                )
                .env(
                    "DBUS_SYSTEM_BUS_ADDRESS",
                    "unix:path=/nonexistent/hoshira-test",
                )
                .arg("core")
                .spawn()
                .unwrap(),
        );
        for _ in 0..150 {
            if UnixStream::connect(self.dir.join("hoshira.sock")).is_ok() {
                return;
            }
            thread::sleep(Duration::from_millis(10));
        }
        panic!("startup timeout");
    }
    fn stop(&mut self) {
        if let Some(mut child) = self.core.take() {
            let _ = child.kill();
            child.wait().unwrap();
        }
    }
    fn send(&self, mut msg: Value) -> Value {
        msg["v"] = json!(1);
        let mut socket = UnixStream::connect(self.dir.join("hoshira.sock")).unwrap();
        socket
            .set_read_timeout(Some(Duration::from_secs(2)))
            .unwrap();
        writeln!(socket, "{msg}").unwrap();
        let mut line = String::new();
        BufReader::new(socket).read_line(&mut line).unwrap();
        serde_json::from_str(&line).unwrap()
    }
    fn call(&self, msg: Value) -> Value {
        let reply = self.send(msg);
        assert_eq!(reply["ok"], true, "{reply}");
        reply
    }
    fn prefs(&self, options: Value) {
        self.call(json!({"op":"set","key":"preferences","value":options}));
    }
    fn list(&self) -> Value {
        self.call(json!({"op":"notifications"}))
    }
    fn notify(&self, key: &str, app: &str) {
        self.call(json!({"op":"notify","key":key,"app":app,"summary":"Title","body":"Text","icon":"file:///private"}));
    }
    fn file(&self) -> PathBuf {
        self.dir.join("state/hoshira/notifications/history.json")
    }
    fn disk(&self) -> Value {
        serde_json::from_slice(&fs::read(self.file()).unwrap()).unwrap()
    }
    fn snooze(&self, key: &str, delay: &str) {
        self.call(json!({"op":"snooze_notification","key":key,"delay":delay}));
    }
}
impl Drop for Fixture {
    fn drop(&mut self) {
        self.stop();
        fs::remove_dir_all(&self.dir).unwrap();
    }
}
fn now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_millis() as u64
}

#[test]
fn persistence() {
    let mut f = Fixture::new();
    f.notify("first", "Чат");
    assert!(!f.file().exists());
    f.prefs(json!({"persist_notifications":true}));
    assert_eq!(
        fs::metadata(f.file()).unwrap().permissions().mode() & 0o777,
        0o600
    );
    assert_eq!(
        fs::metadata(f.file().parent().unwrap())
            .unwrap()
            .permissions()
            .mode()
            & 0o777,
        0o700
    );
    assert_eq!(f.disk()["notifications"][0]["icon"], "");
    f.call(json!({"op":"read_notifications"}));
    f.notify("other", "Mail");
    f.snooze("other", "1h");
    f.notify("third", "Other");
    let expected = f.list();
    f.stop();
    f.start();
    assert_eq!(f.list(), expected);
    assert_eq!(f.list()["unread_count"], 1);
    f.prefs(json!({"notice_rules":{"Mail":{"banner":true,"history":false,"sound":false}}}));
    f.notify("banned", "Mail");
    f.call(json!({"op":"notify","key":"third","app":"Other","summary":"transient","body":"private","transient":true}));
    let stored = f.disk().to_string();
    assert!(!stored.contains("Mail") && !stored.contains("third") && !stored.contains("private"));
    assert_eq!(f.list()["unread_count"], 0);
    f.prefs(json!({"persist_notifications":false}));
    assert!(!f.file().exists() && !f.file().with_extension("tmp").exists());
    assert_eq!(f.list()["notifications"].as_array().unwrap().len(), 1);
    f.stop();
    f.start();
    assert_eq!(f.list()["notifications"], json!([]));
}

#[test]
fn snooze_deadlines() {
    let mut f = Fixture::new();
    f.prefs(json!({"persist_notifications":true}));
    f.notify("a", "Chat");
    f.snooze("a", "tomorrow");
    assert_eq!(f.list()["unread_count"], 0);
    assert_eq!(
        f.list()["snoozed"][0]["remind_ms"],
        (now() / 86_400_000 + 1) * 86_400_000 + 9 * 3_600_000
    );
    f.snooze("a", "off");
    assert_eq!(f.list()["unread_count"], 1);
    f.snooze("a", "15m");
    let due = f.list()["snoozed"][0]["remind_ms"].as_u64().unwrap();
    assert!((899_000..=900_000).contains(&(due - now())));
    assert_eq!(
        f.send(json!({"op":"snooze_notification","key":"a","delay":"15m"}))["ok"],
        false
    );
    f.stop();
    let mut stored = f.disk();
    stored["snoozed"][0]["remind_ms"] = json!(now() + 300);
    fs::write(f.file(), stored.to_string()).unwrap();
    f.start();
    for _ in 0..60 {
        if f.list()["unread_count"] == 1 {
            break;
        }
        thread::sleep(Duration::from_millis(20));
    }
    assert_eq!(f.list()["notifications"][0]["reminder_pending"], true);
    assert_eq!(f.list()["snoozed"], json!([]));
    assert_eq!(
        f.call(json!({"op":"take_notification_reminders"}))["reminders"],
        json!(["a"])
    );
    f.stop();
    f.start();
    assert_eq!(
        f.call(json!({"op":"take_notification_reminders"}))["reminders"],
        json!([])
    );
    f.snooze("a", "1h");
    f.call(json!({"op":"clear_notifications"}));
    assert!(!f.file().exists());
    assert_eq!(f.list()["snoozed"], json!([]));
}

#[test]
fn managed_handover() {
    let mut f = Fixture::new();
    f.notify("a", "Chat");
    f.snooze("a", "15m");
    for i in 0..51 {
        f.notify(&i.to_string(), "Chat");
    }
    let expected = f.list();
    assert_eq!(expected["unread_count"], 51);
    assert_eq!(expected["snoozed"][0]["key"], "a");
    assert_eq!(expected["notifications"][50]["key"], "0");
    restart_with_handover(&mut f, expected.clone());
    assert_eq!(f.list(), expected);
    assert!(!f.file().exists());
}

fn restart_with_handover(f: &mut Fixture, mut saved: Value) {
    saved["performance"] = Value::Null;
    f.stop();
    let listener = UnixListener::bind(f.dir.join("hoshira.handover")).unwrap();
    let worker = thread::spawn(move || {
        let (mut socket, _) = listener.accept().unwrap();
        writeln!(socket, "{saved}").unwrap();
    });
    f.start();
    worker.join().unwrap();
}

#[test]
fn handover_when_archive_is_stale() {
    let mut f = Fixture::new();
    f.prefs(json!({"persist_notifications":true}));
    f.notify("saved", "Chat");
    let temp = f.file().with_extension("tmp");
    fs::create_dir(&temp).unwrap();
    f.snooze("saved", "1h");
    f.notify("recent", "Mail");
    let expected = f.list();
    assert_eq!(expected["notification_storage_error"], true);
    restart_with_handover(&mut f, expected.clone());
    assert_eq!(f.list(), expected);
    fs::remove_dir(temp).unwrap();
    f.notify("latest", "Mail");
    assert_eq!(f.list()["notification_storage_error"], false);
    let recovered = f.list();
    f.stop();
    f.start();
    assert_eq!(f.list(), recovered);
}

#[test]
fn quiet_expiry() {
    let mut f = Fixture::new();
    f.prefs(json!({"quiet_schedule":true}));
    f.call(json!({"op":"set","key":"do_not_disturb","value":true}));
    let get = || json!({"op":"get"});
    f.call(json!({"op":"quiet_notifications","delay":"1h"}));
    let until = f.call(get())["config"]["preferences"]["quiet_until_ms"]
        .as_u64()
        .unwrap();
    assert!((3_599_000..=3_600_000).contains(&(until - now())));
    f.stop();
    f.start();
    assert_eq!(
        f.call(get())["config"]["preferences"]["quiet_until_ms"],
        until
    );
    f.prefs(json!({"quiet_until_ms":now()+180}));
    thread::sleep(Duration::from_millis(420));
    let saved = f.call(get());
    assert_eq!(saved["config"]["preferences"]["quiet_until_ms"], 0);
    assert_eq!(saved["config"]["preferences"]["quiet_schedule"], true);
    assert_eq!(saved["config"]["do_not_disturb"], true);
}

#[test]
fn archive_expiry() {
    let mut f = Fixture::new();
    f.prefs(json!({"persist_notifications":true}));
    f.notify("old", "Chat");
    f.stop();
    let mut stored = f.disk();
    stored["notifications"][0]["received_ms"] = json!(now() - 8 * 86_400_000);
    fs::write(f.file(), stored.to_string()).unwrap();
    f.start();
    assert_eq!(f.list()["notifications"], json!([]));
    assert!(!f.file().exists());
    f.notify("old", "Chat");
    f.stop();
    fs::write(f.file(), b"{").unwrap();
    f.start();
    assert_eq!(f.list()["notification_storage_error"], true);
    assert_eq!(f.list()["notifications"], json!([]));
    f.notify("new", "Chat");
    assert_eq!(f.disk()["notifications"][0]["key"], "new");
}

#[test]
fn storage_failure() {
    let mut f = Fixture::new();
    f.prefs(json!({"persist_notifications":true}));
    f.notify("first", "Chat");
    let file = f.file();
    let original = fs::read(&file).unwrap();
    // A directory cannot be replaced by the atomic writer, even in a root test sandbox.
    fs::create_dir(file.with_extension("tmp")).unwrap();
    f.notify("new", "Mail");
    assert_eq!(f.list()["notification_storage_error"], true);
    assert_eq!(f.list()["unread_count"], 2);
    assert_eq!(fs::read(&file).unwrap(), original);
    f.call(json!({"op":"dismiss_notification","key":"first"}));
    assert!(!file.exists());
    fs::remove_dir(file.with_extension("tmp")).unwrap();
    f.notify("third", "Chat");
    assert_eq!(f.list()["notification_storage_error"], false);
    f.stop();
    fs::set_permissions(&file, fs::Permissions::from_mode(0o644)).unwrap();
    let before = fs::read(&file).unwrap();
    f.start();
    assert_eq!(f.list()["notification_storage_error"], true);
    assert_eq!(f.list()["notifications"], json!([]));
    assert_eq!(fs::read(file).unwrap(), before);
}

#[test]
fn unlimited_history_and_snoozed() {
    let mut f = Fixture::new();
    for i in 0..180 {
        f.notify(&i.to_string(), "Chat");
    }
    for i in 0..64 {
        f.snooze(&i.to_string(), "1h");
    }
    f.prefs(json!({"persist_notifications":true}));
    let before = f.list();
    assert_eq!(before["notifications"].as_array().unwrap().len(), 116);
    assert_eq!(before["snoozed"].as_array().unwrap().len(), 64);
    assert_eq!(before["unread_count"], 116);
    f.stop();
    f.start();
    assert_eq!(f.list(), before);
    let keys: Vec<_> = (0..148).map(|i| i.to_string()).collect();
    f.call(json!({"op":"dismiss_notifications", "keys":keys}));
    assert_eq!(f.list()["unread_count"], 32);
    assert_eq!(f.disk()["snoozed"], json!([]));
    assert_eq!(f.disk()["notifications"][31]["key"], "148");
}

#[test]
fn large_archive_and_cli() {
    let mut f = Fixture::new();
    let text = "a".repeat(60_000);
    for i in 0..145 {
        f.call(
            json!({"op":"notify","key":i.to_string(),"app":"Test","summary":"title","body":text}),
        );
    }
    f.prefs(json!({"persist_notifications":true}));
    assert!(fs::metadata(f.file()).unwrap().len() > 8 * 1024 * 1024);
    f.stop();
    f.start();
    let out = Command::new(env!("CARGO_BIN_EXE_hoshira"))
        .env_clear()
        .env("XDG_RUNTIME_DIR", &f.dir)
        .env("HOME", &f.dir)
        .args(["--json", "notifications", "list"])
        .output()
        .unwrap();
    assert!(out.status.success());
    let data: Value = serde_json::from_slice(&out.stdout).unwrap();
    assert_eq!(data["notifications"].as_array().unwrap().len(), 145);
    assert_eq!(data["unread_count"], 145);
    assert_eq!(data["notifications"][144]["key"], "0");
    assert_eq!(data["notifications"][144]["body"], text);
}
