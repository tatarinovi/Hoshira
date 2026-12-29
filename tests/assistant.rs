use serde_json::{Value, json};
use std::fs;
use std::io::{BufRead, BufReader, Write};
use std::os::unix::fs::PermissionsExt;
use std::process::{Command, Stdio};

#[test]
fn isolated_acp_roundtrip() {
    let dir = std::env::temp_dir().join(format!("hoshira-assistant-{}", std::process::id()));
    fs::create_dir(&dir).unwrap();
    let script = dir.join("opencode");
    // Pure sh. The child has an empty environment and no real opencode in PATH.
    fs::write(&script,r#"#!/bin/sh
set -eu
[ "$1" = acp ]
read_frame() { IFS= read -r line; printf '%s\n' "$line" >> "$HOME/requests"; }
send() { printf '%s\n' "{\"jsonrpc\":\"2.0\",$1}"; }
read_frame
send '"id":1,"result":{"protocolVersion":1,"agentCapabilities":{"loadSession":true,"sessionCapabilities":{"list":{},"delete":{}}}}'
read_frame
send '"method":"session/update","params":{"sessionId":"a","update":{"sessionUpdate":"available_commands_update","availableCommands":[{"name":"review","description":"Review","input":{"hint":"branch"}}]}}'
send '"id":2,"result":{"sessionId":"a","modes":{"currentModeId":"plan","availableModes":[{"id":"plan","name":"Plan"},{"id":"build","name":"Build"}]},"configOptions":[{"type":"select","category":"model","id":"provider","currentValue":"x","options":[{"group":"test","options":[{"value":"x","name":"X"},{"value":"y","name":"Y"}]}]}]}'
read_frame
send '"id":3,"result":{}'
read_frame
send '"id":4,"result":{}'
read_frame
send '"method":"session/update","params":{"sessionId":"other","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"unrelated"}}}'
send '"method":"session/update","params":{"sessionId":"a","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"one"}}}'
send '"method":"session/update","params":{"sessionId":"a","update":{"sessionUpdate":"tool_call","toolCallId":"tool","title":"Read","status":"pending"}}'
send '"method":"session/update","params":{"sessionId":"a","update":{"sessionUpdate":"tool_call_update","toolCallId":"tool","kind":"read","title":"Read secret-input","status":"in_progress","locations":[{"path":"src/lib.rs","line":12},{"path":"../../secret-input"},{"path":"/etc/secret-input"},{"path":".env"}],"rawInput":{"filePath":"secret-input"}}}'
send '"method":"session/update","params":{"sessionId":"a","update":{"sessionUpdate":"tool_call_update","toolCallId":"tool","status":"completed","content":[{"type":"content","content":{"type":"text","text":"secret-output"}}],"rawOutput":{"metadata":{"exit":0,"output":"secret-output"}}}}'
send '"method":"session/update","params":{"sessionId":"a","update":{"sessionUpdate":"agent_thought_chunk","content":{"type":"text","text":"secret-thought"}}}'
send '"method":"session/update","params":{"sessionId":"a","update":{"sessionUpdate":"tool_call","toolCallId":"other","kind":"think","title":"secret-thought","content":[{"type":"diff","path":"secret-thought"}]}}'
send '"id":"ask","method":"session/request_permission","params":{"sessionId":"a","toolCall":{"title":"Read?"},"options":[{"optionId":"deny","kind":"reject_once","name":"No"}]}'
read_frame
send '"id":5,"result":{"stopReason":"end_turn"}'
read_frame
send '"id":91,"method":"session/request_permission","params":{"sessionId":"a","toolCall":{"title":"Write?"},"options":[{"optionId":"yes","kind":"allow_once","name":"Yes"}]}'
read_frame
read_frame
send '"id":7,"result":{"stopReason":"cancelled"}'
read_frame
send '"id":9,"result":{"sessions":[{"sessionId":"b","cwd":"/tmp","title":"Saved"}]}'
read_frame
send '"method":"session/update","params":{"sessionId":"b","update":{"sessionUpdate":"user_message_chunk","content":{"type":"text","text":"replay"}}}'
send '"method":"session/update","params":{"sessionId":"b","update":{"sessionUpdate":"tool_call","toolCallId":"edit","title":"secret-command","kind":"edit","status":"completed","content":[{"type":"diff","path":"/tmp/src/main.rs","oldText":"secret-original","newText":"secret-edit"}]}}'
send '"id":10,"result":{"models":{"currentModelId":"b","availableModels":[{"modelId":"b","name":"B"}]}}'
read_frame
send '"id":11,"error":{"code":-32000,"message":"auth"}'
read_frame
send '"id":12,"result":{}'
IFS= read -r line || :
"#).unwrap();
    fs::set_permissions(&script, fs::Permissions::from_mode(0o700)).unwrap();
    let mut child = Command::new("/usr/bin/timeout")
        .args(["10", env!("CARGO_BIN_EXE_hoshira"), "assistant"])
        .env_clear()
        .env("PATH", &dir)
        .env("HOME", &dir)
        .current_dir(&dir)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let mut lines = BufReader::new(child.stdout.take().unwrap()).lines();
    let mut input = child.stdin.take().unwrap();
    let mut send = |command: Value| writeln!(input, "{command}").unwrap();
    let mut read = |kind: &str| {
        let v: Value =
            serde_json::from_str(&lines.next().expect("bridge closed").unwrap()).unwrap();
        assert_eq!(v["event"], kind, "{v}");
        v
    };
    let ready = read("ready");
    assert_eq!(
        read("commands")["commands"],
        json!([{"name":"review","description":"Review","hint":"branch"}])
    );
    assert_eq!(ready["mode"], "plan");
    assert_eq!(ready["directory"], "");
    assert_eq!(ready["models"][1]["id"], "y");
    assert_eq!(ready["history"], true);
    send(json!({"command":"model","id":"bogus"}));
    assert_eq!(read("error")["command"], "model");
    send(json!({"command":"mode","id":"build"}));
    assert_eq!(read("config")["mode"], "build");
    send(json!({"command":"model","id":"y"}));
    assert_eq!(read("config")["model"], "y");
    send(json!({"command":"prompt","text":"test\nline"}));
    assert_eq!(read("text")["text"], "one");
    assert_eq!(read("action")["title"], "Read");
    let step = read("action");
    assert_eq!(step["id"], "tool");
    assert_eq!(step["kind"], "read");
    assert_eq!(step["detail"], "src/lib.rs:12");
    assert!(!step.to_string().contains("secret"));
    let result = read("action");
    assert_eq!(result["detail"], "Код выхода: 0");
    assert_eq!(result["title"], "");
    assert_eq!(result["status"], "completed");
    assert!(result.get("kind").is_none());
    assert!(!result.to_string().contains("secret"));
    let private = read("action");
    assert!(private.get("detail").is_none());
    assert!(!private.to_string().contains("secret"));
    let permission = read("permission");
    send(json!({"command":"permission","id":permission["id"],"option":"yes"}));
    assert_eq!(read("error")["command"], "permission");
    send(json!({"command":"permission","id":permission["id"],"option":"deny"}));
    assert_eq!(read("done")["reason"], "end_turn");
    send(json!({"command":"prompt","text":"cancel"}));
    read("permission");
    send(json!({"command":"cancel"}));
    assert_eq!(read("done")["reason"], "cancelled");
    send(json!({"command":"history"}));
    assert_eq!(read("history")["sessions"][0]["id"], "b");
    send(json!({"command":"load","id":"b","directory":"/tmp"}));
    assert_eq!(read("user")["text"], "replay");
    let edit = read("action");
    assert_eq!(edit["detail"], "src/main.rs · Изменений: 1");
    assert!(!edit.to_string().contains("secret"));
    assert_eq!(read("ready")["model"], "b");
    send(json!({"command":"new","directory":"relative"}));
    assert_eq!(read("error")["command"], "new");
    send(json!({"command":"new"}));
    assert!(
        read("error")["message"]
            .as_str()
            .unwrap()
            .contains("auth login")
    );
    send(json!({"command":"delete","id":"other"}));
    read("error");
    send(json!({"command":"delete","id":"b"}));
    assert_eq!(read("deleted")["current"], true);
    drop(input);
    assert!(child.wait().unwrap().success());
    let wire: Vec<Value> = fs::read_to_string(dir.join("requests"))
        .unwrap()
        .lines()
        .map(|line| serde_json::from_str(line).unwrap())
        .collect();
    assert_eq!(
        wire[1]["params"]["cwd"],
        json!(dir.join(".local/share/hoshira/assistant"))
    );
    assert_eq!(wire[2]["method"], "session/set_mode");
    assert_eq!(wire[3]["params"]["configId"], "provider");
    assert_eq!(wire[4]["params"]["prompt"][0]["text"], "test\nline");
    assert_eq!(wire[5]["id"], "ask");
    assert_eq!(wire[5]["result"]["outcome"]["optionId"], "deny");
    assert_eq!(wire[7]["method"], "session/cancel");
    assert_eq!(wire[8]["id"], 91);
    assert_eq!(wire[8]["result"]["outcome"]["outcome"], "cancelled");
    assert_eq!(wire.last().unwrap()["method"], "session/delete");
    assert_eq!(wire[10]["params"]["cwd"], "/tmp");
    fs::remove_dir_all(dir).unwrap();
}

#[test]
fn isolated_acp_resume_without_creating_a_session() {
    let dir = std::env::temp_dir().join(format!("hoshira-resume-{}", std::process::id()));
    fs::create_dir(&dir).unwrap();
    let script = dir.join("opencode");
    fs::write(&script,r#"#!/bin/sh
set -eu
[ "$#" = 1 ] && [ "$1" = acp ]
IFS= read -r line
echo '{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1,"agentCapabilities":{"loadSession":true,"sessionCapabilities":{"list":{}}}}}'
IFS= read -r line
printf '%s\n' "$line" > "$HOME/request"
echo '{"jsonrpc":"2.0","id":2,"result":{}}'
IFS= read -r line || :
"#).unwrap();
    fs::set_permissions(&script, fs::Permissions::from_mode(0o700)).unwrap();
    let mut child = Command::new("/usr/bin/timeout")
        .args(["10", env!("CARGO_BIN_EXE_hoshira"), "assistant", "resume"])
        .env_clear()
        .env("PATH", &dir)
        .env("HOME", &dir)
        .current_dir(&dir)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .unwrap();
    let mut input = child.stdin.take().unwrap();
    writeln!(
        input,
        "{}",
        json!({"command":"load","id":"saved","directory":"/tmp"})
    )
    .unwrap();
    let line = BufReader::new(child.stdout.take().unwrap())
        .lines()
        .next()
        .unwrap()
        .unwrap();
    let ready: Value = serde_json::from_str(&line).unwrap();
    assert_eq!(ready["event"], "ready");
    assert_eq!(ready["id"], "saved");
    assert_eq!(ready["directory"], "/tmp");
    drop(input);
    assert!(child.wait().unwrap().success());
    let req: Value = serde_json::from_slice(&fs::read(dir.join("request")).unwrap()).unwrap();
    assert_eq!(req["method"], "session/load");
    assert_eq!(req["params"]["sessionId"], "saved");
    fs::remove_dir_all(dir).unwrap();
}
