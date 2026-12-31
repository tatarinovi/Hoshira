//! One foreground JSONL client, one OpenCode ACP subprocess. No Core state or network listener.
use crate::i18n as tr;
use serde_json::{Value as V, json};
use std::collections::HashMap;
use std::io::{self, BufRead, BufReader, Read, Write};
use std::os::unix::fs::DirBuilderExt;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode, Stdio};
use std::sync::mpsc::{self, SyncSender};
use std::{env, fs, thread, time::Duration};

fn emit(event: V) -> io::Result<()> {
    writeln!(io::stdout().lock(), "{event}")
}

fn error(command: &str, message: impl ToString) -> io::Result<()> {
    emit(json!({"event":"error","command":command,"message":message.to_string()}))
}

pub fn run(resume: bool) -> ExitCode {
    match bridge(resume) {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            let _ = error("connection", format!("OpenCode ACP: {e}"));
            ExitCode::FAILURE
        }
    }
}

#[derive(Clone, Copy)]
enum Input {
    Client,
    Agent,
}
type Frame = (Input, io::Result<Option<V>>);

fn reader(source: Input, pipe: impl Read + Send + 'static, tx: SyncSender<Frame>) {
    thread::spawn(move || {
        let mut reader = BufReader::new(pipe);
        loop {
            let mut line = Vec::new();
            let frame = match reader.by_ref().take(16 << 20).read_until(b'\n', &mut line) {
                Ok(0) => Ok(None),
                Ok(_) if line.last() == Some(&b'\n') => {
                    Ok(Some(serde_json::from_slice(&line).unwrap_or_default()))
                }
                Ok(_) => Err(io::Error::other(tr::ASSISTANT_INVALID_FRAME)),
                Err(e) => Err(e),
            };
            let finished = !matches!(frame, Ok(Some(_)));
            if tx.send((source, frame)).is_err() || finished {
                break;
            }
        }
    });
}

// Keep paths and conversation IDs out of argv and launch diagnostics.
fn initial_request(resume: bool) -> io::Result<V> {
    if !resume {
        return Ok(json!({"command":"new"}));
    }
    let mut line = Vec::new();
    io::stdin()
        .lock()
        .take(65536)
        .read_until(b'\n', &mut line)?;
    let data: V = serde_json::from_slice(&line)?;
    if line.last() != Some(&b'\n')
        || data["command"] != "load"
        || string(&data["id"]).is_empty()
        || !data["directory"].is_string()
    {
        return Err(io::Error::other(tr::ASSISTANT_INVALID_RESUME));
    }
    Ok(data)
}

fn provider_error(err: &V) -> &'static str {
    // Diagnostic payloads from providers may include credentials or request bodies.
    let message = string(&err["message"]).to_lowercase();
    let status = err["data"]["statusCode"]
        .as_i64()
        .or_else(|| err["code"].as_i64());
    let mentions = |items: &[&str]| items.iter().any(|item| message.contains(*item));
    if matches!(status, Some(-32000 | 401))
        || mentions(&[
            "unauthorized",
            "invalid api key",
            "authentication required",
            "invalid_api_key",
            "401 ",
        ])
    {
        tr::ASSISTANT_LOGIN_REQUIRED
    } else if status == Some(403) || mentions(&["forbidden", "access denied"]) {
        tr::ASSISTANT_ACCESS_DENIED
    } else if status == Some(429) || mentions(&["rate limit", "too many requests", "quota", "429 "])
    {
        tr::ASSISTANT_RATE_LIMIT
    } else if mentions(&[
        "model not found",
        "unknown model",
        "model_not_found",
        "model is not available",
    ]) {
        tr::ASSISTANT_MODEL_UNAVAILABLE
    } else if matches!(status, Some(500..=599))
        || mentions(&[
            "timeout",
            "timed out",
            "network",
            "fetch failed",
            "connection",
            "econn",
            "enotfound",
        ])
    {
        tr::ASSISTANT_PROVIDER_TIMEOUT
    } else {
        tr::ASSISTANT_REQUEST_FAILED
    }
}

fn bridge(resume: bool) -> io::Result<()> {
    let initial = initial_request(resume)?;
    let base = env::var_os("XDG_DATA_HOME")
        .map(PathBuf::from)
        .filter(|p| p.is_absolute())
        .or_else(|| {
            env::var_os("HOME")
                .map(PathBuf::from)
                .filter(|p| p.is_absolute())
                .map(|p| p.join(".local/share"))
        })
        .ok_or_else(|| io::Error::other(tr::MISSING_DATA_HOME))?;
    let dir = base.join("hoshira/assistant");
    fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(&dir)?;
    let dir = dir.canonicalize()?;
    let mut child = Command::new("opencode")
        .arg("acp")
        .current_dir(&dir)
        .env("PWD", &dir)
        .env_remove("OLDPWD")
        .env_remove("INIT_CWD")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .map_err(|e| {
            io::Error::other(format!(tr::template!(assistant_acp_launch_failed), e = e))
        })?;
    let (tx, rx) = mpsc::sync_channel(64);
    reader(Input::Client, io::stdin(), tx.clone());
    reader(Input::Agent, child.stdout.take().unwrap(), tx);
    let mut state = Bridge::new(dir, child.stdin.take().unwrap(), initial);
    let result = state.process(rx);
    drop(state);
    // Let ACP terminate its private server before falling back to killing a stuck agent.
    for _ in 0..20 {
        if child.try_wait()?.is_some() {
            return result;
        }
        thread::sleep(Duration::from_millis(25));
    }
    let _ = child.kill();
    let _ = child.wait();
    result
}

#[derive(Default)]
struct Selection {
    config: Option<String>,
    current: String,
    items: Vec<V>,
}

fn string(v: &V) -> &str {
    v.as_str().unwrap_or_default()
}
fn rows(v: &V) -> impl Iterator<Item = &V> + Clone {
    v.as_array().into_iter().flatten()
}

// Locations are untrusted display metadata. Never open a file to describe a step.
fn tool_location(location: &V, cwd: &Path) -> Option<String> {
    let path = Path::new(location["path"].as_str()?);
    let relative = if path.is_absolute() {
        path.strip_prefix(cwd).ok()?
    } else {
        path
    };
    let name = relative.to_str()?;
    if name.is_empty()
        || name.len() > 120
        || name.split('/').any(|part| part.starts_with('.'))
        || !name
            .chars()
            .all(|c| c.is_alphanumeric() || "/ _-.".contains(c))
    {
        return None;
    }
    Some(match location["line"].as_u64() {
        Some(line @ 1..=4_294_967_295) => format!("{name}:{line}"),
        _ => name.to_owned(),
    })
}

fn tool_action(update: &V, cwd: &Path) -> V {
    // Agent titles can include shell arguments, URLs or search strings.
    // Project only known categories, paths and counts into the UI.
    let kind = string(&update["kind"]);
    let title = match kind {
        "read" => tr::ASSISTANT_READ_FILE,
        "edit" => tr::ASSISTANT_EDIT_FILE,
        "delete" => tr::ASSISTANT_DELETE_FILE,
        "move" => tr::ASSISTANT_MOVE_FILE,
        "search" => tr::ASSISTANT_SEARCH,
        "execute" => tr::ASSISTANT_EXECUTE,
        "fetch" => tr::ASSISTANT_FETCH,
        "switch_mode" => tr::ASSISTANT_SWITCH_MODE,
        "think" | "other" => tr::ASSISTANT_TOOL_ACTION,
        _ => "",
    };
    let mut event = json!({"event":"action","id":string(&update["toolCallId"])});
    if !title.is_empty() {
        event["kind"] = json!(kind);
    }
    event["title"] = json!(match (title, string(&update["title"])) {
        ("", name @ ("Read" | "Write" | "Edit" | "Search" | "Bash" | "Glob" | "Grep")) => name,
        ("", _) if update["sessionUpdate"] == "tool_call" => tr::ASSISTANT_TOOL_ACTION,
        _ => title,
    });
    event["status"] = json!(match string(&update["status"]) {
        status @ ("pending" | "in_progress" | "completed" | "failed") => status,
        _ => "",
    });
    if kind == "think" {
        return event;
    }
    let mut details = Vec::new();
    let diffs = rows(&update["content"]).filter(|item| item["type"] == "diff");
    let count = diffs.clone().count();
    for item in rows(&update["locations"]).chain(diffs) {
        if details.len() < 3
            && let Some(path) = tool_location(item, cwd)
            && !details.contains(&path)
        {
            details.push(path);
        }
    }
    if count > 0 {
        details.push(format!(
            tr::template!(assistant_change_count),
            count = count
        ));
    }
    let result = &update["rawOutput"];
    if let Some(code) = [&result["exitCode"], &result["metadata"]["exit"]]
        .into_iter()
        .find_map(|v| v.as_i64())
    {
        details.push(format!(tr::template!(assistant_exit_code), code = code));
    }
    if !details.is_empty() {
        event["detail"] = json!(details.join(" · "));
    }
    event
}

impl Selection {
    fn read(&mut self, data: &V, key: &str) {
        let (group, current, available, id) = match key {
            "mode" => ("modes", "currentModeId", "availableModes", "id"),
            _ => ("models", "currentModelId", "availableModels", "modelId"),
        };
        if let Some(opt) = rows(&data["configOptions"])
            .find(|o| (o["category"] == key || o["id"] == key) && o["type"] == "select")
        {
            self.config = Some(string(&opt["id"]).to_owned());
            self.current = string(&opt["currentValue"]).to_owned();
            self.items.clear();
            for entry in rows(&opt["options"]) {
                if entry["options"].is_array() {
                    for sub in rows(&entry["options"]) {
                        self.add(sub, "value");
                    }
                } else {
                    self.add(entry, "value");
                }
            }
        } else if data[group].is_object() {
            self.config = None;
            self.current = string(&data[group][current]).to_owned();
            self.items.clear();
            for opt in rows(&data[group][available]) {
                self.add(opt, id);
            }
        }
    }
    fn add(&mut self, opt: &V, key: &str) {
        if let Some(id) = opt[key].as_str() {
            self.items
                .push(json!({"id":id,"name":opt["name"].as_str().unwrap_or(id)}));
        }
    }
}

struct Pending {
    id: u64,
    command: String,
    value: String,
    directory: String,
}

struct Bridge<W> {
    out: W,
    base: PathBuf,
    sequence: u64,
    initial: V,
    pending: Option<Pending>,
    session: String,
    directory: String,
    history: bool,
    can_delete: bool,
    sessions: Vec<V>,
    early_commands: Option<(String, V)>,
    cancelling: bool,
    model: Selection,
    mode: Selection,
    permissions: HashMap<String, (V, Vec<String>)>,
}

impl<W: Write> Bridge<W> {
    fn new(base: PathBuf, out: W, initial: V) -> Self {
        Self {
            base,
            out,
            sequence: 0,
            initial,
            pending: None,
            session: String::new(),
            directory: String::new(),
            history: false,
            can_delete: false,
            sessions: vec![],
            early_commands: None,
            cancelling: false,
            model: Selection::default(),
            mode: Selection::default(),
            permissions: HashMap::new(),
        }
    }

    fn process(&mut self, rx: mpsc::Receiver<Frame>) -> io::Result<()> {
        self.request(
            "initialize",
            "initialize",
            json!({
                "protocolVersion":1,"clientCapabilities":{},
                "clientInfo":{"name":"hoshira","version":env!("CARGO_PKG_VERSION")}
            }),
            "",
            "",
        )?;
        for (agent, frame) in rx {
            match (agent, frame?) {
                (Input::Client, None) => break,
                (Input::Agent, None) => {
                    return Err(io::Error::other(tr::ASSISTANT_PROCESS_EXITED));
                }
                (Input::Client, Some(v)) => self.input(&v)?,
                (Input::Agent, Some(v)) => self.receive(&v)?,
            }
        }
        Ok(())
    }

    fn send(&mut self, message: V) -> io::Result<()> {
        writeln!(self.out, "{message}")?;
        self.out.flush()
    }

    fn request(
        &mut self,
        command: &str,
        method: &str,
        params: V,
        value: &str,
        directory: &str,
    ) -> io::Result<()> {
        self.sequence += 1;
        self.pending = Some(Pending {
            id: self.sequence,
            command: command.into(),
            value: value.into(),
            directory: directory.into(),
        });
        self.send(json!({"jsonrpc":"2.0","id":self.sequence,"method":method,"params":params}))
    }

    fn input(&mut self, v: &V) -> io::Result<()> {
        let cmd = string(&v["command"]);
        let id = string(&v["id"]);
        if cmd == "permission" {
            return self.answer(id, string(&v["option"]));
        }
        if cmd == "cancel" && self.pending.as_ref().is_some_and(|p| p.command == "prompt") {
            self.cancelling = true;
            self.send(json!({"jsonrpc":"2.0","method":"session/cancel","params":{"sessionId":self.session}}))?;
            for (_, (rpc_id, _)) in std::mem::take(&mut self.permissions) {
                self.send(json!({"jsonrpc":"2.0","id":rpc_id,"result":{"outcome":{"outcome":"cancelled"}}}))?;
            }
            return Ok(());
        }
        if self.pending.is_some() {
            return error(cmd, tr::ASSISTANT_BUSY);
        }
        if matches!(cmd, "new" | "load") {
            if cmd == "load" && (!self.history || id.is_empty()) {
                return error(cmd, tr::ASSISTANT_LOAD_UNAVAILABLE);
            }
            let directory = string(&v["directory"]);
            let cwd = if directory.is_empty() {
                &self.base
            } else {
                Path::new(directory)
            };
            if !cwd.is_absolute() || !cwd.is_dir() {
                return error(cmd, tr::ASSISTANT_ABSOLUTE_PATH_REQUIRED);
            }
            self.early_commands = None;
            let mut params = json!({"cwd":cwd,"mcpServers":[]});
            if cmd == "load" {
                params["sessionId"] = json!(id);
            }
            return self.request(cmd, &format!("session/{cmd}"), params, id, directory);
        }
        if self.session.is_empty() {
            return error(cmd, tr::ASSISTANT_SESSION_REQUIRED);
        }
        let mut params = json!({"sessionId":self.session});
        match cmd {
            "prompt" => {
                let cwd = if self.directory.is_empty() {
                    &self.base
                } else {
                    Path::new(&self.directory)
                };
                params["prompt"] = match crate::assistant_context::prompt(v, cwd) {
                    Ok(blocks) => blocks,
                    Err(message) => return error(cmd, message),
                };
                self.request(cmd, "session/prompt", params, "", "")
            }
            "mode" | "model" => {
                let choice = if cmd == "mode" {
                    &self.mode
                } else {
                    &self.model
                };
                if !choice.items.iter().any(|o| o["id"] == id) {
                    return error(cmd, tr::ASSISTANT_UNKNOWN_OPTION);
                }
                let method = if let Some(option) = &choice.config {
                    params["configId"] = json!(option);
                    params["value"] = json!(id);
                    "session/set_config_option"
                } else if cmd == "mode" {
                    params["modeId"] = json!(id);
                    "session/set_mode"
                } else {
                    params["modelId"] = json!(id);
                    "session/set_model"
                };
                self.request(cmd, method, params, id, "")
            }
            "history" if self.history => {
                self.sessions.clear();
                self.request(cmd, "session/list", json!({}), "", "")
            }
            "delete"
                if self.can_delete
                    && !id.is_empty()
                    && self.sessions.iter().any(|row| row["id"] == id) =>
            {
                self.request(cmd, "session/delete", json!({"sessionId":id}), id, "")
            }
            _ => error(cmd, tr::ASSISTANT_COMMAND_UNAVAILABLE),
        }
    }

    fn config(&self, event: &str) -> io::Result<()> {
        emit(
            json!({"event":event,"id":self.session,"directory":self.directory,"history":self.history,"canDelete":self.can_delete,
            "model":self.model.current,"models":self.model.items,"mode":self.mode.current,"modes":self.mode.items}),
        )
    }

    fn receive(&mut self, msg: &V) -> io::Result<()> {
        if msg["jsonrpc"] != "2.0" {
            return Err(io::Error::other(tr::ASSISTANT_INVALID_ACP_RESPONSE));
        }
        if let Some(method) = msg["method"].as_str() {
            if msg.get("id").is_some() {
                return self.agent_request(method, &msg["id"], &msg["params"]);
            }
            if method == "session/update" {
                self.update(&msg["params"])?;
            }
            return Ok(());
        }
        if !self.pending.as_ref().is_some_and(|p| msg["id"] == p.id) {
            return Ok(());
        }
        let req = self.pending.take().unwrap();
        self.cancelling = false;
        let cmd = req.command.as_str();
        if let Some(err) = msg.get("error") {
            self.permissions.clear();
            return error(cmd, provider_error(err));
        }
        let data = &msg["result"];
        match cmd {
            "initialize" => {
                if data["protocolVersion"] != 1 {
                    return Err(io::Error::other(tr::ASSISTANT_INCOMPATIBLE_ACP));
                }
                let caps = &data["agentCapabilities"];
                self.can_delete = caps["sessionCapabilities"]["delete"].is_object();
                self.history =
                    caps["loadSession"] == true && caps["sessionCapabilities"]["list"].is_object();
                let initial = self.initial.take();
                return self.input(&initial);
            }
            "new" | "load" => {
                let id = if cmd == "load" {
                    req.value
                } else {
                    string(&data["sessionId"]).to_owned()
                };
                if id.is_empty() {
                    return error(cmd, tr::ASSISTANT_MISSING_SESSION_ID);
                }
                self.session = id;
                self.directory = req.directory;
                self.model = Selection::default();
                self.mode = Selection::default();
            }
            "model" => self.model.current = req.value,
            "mode" => self.mode.current = req.value,
            "prompt" => {
                self.permissions.clear();
                return emit(json!({"event":"done","reason":data["stopReason"]}));
            }
            "delete" => {
                self.sessions.retain(|row| row["id"] != req.value);
                let current = req.value == self.session;
                if current {
                    self.session.clear();
                }
                return emit(json!({"event":"deleted","id":req.value,"current":current}));
            }
            "history" => {
                let sessions: Vec<_> = rows(&data["sessions"])
                    .filter_map(|s| {
                        let id = s["sessionId"].as_str()?;
                        let path = s["cwd"].as_str()?;
                        let directory = if Path::new(path) == self.base {
                            ""
                        } else {
                            path
                        };
                        let title = s["title"].as_str().unwrap_or(tr::ASSISTANT_CONVERSATION);
                        Some(json!({"id": id, "directory": directory, "title": title,"updatedAt":string(&s["updatedAt"])}))
                    })
                    .collect();
                let empty = sessions.is_empty();
                self.sessions.extend(sessions);
                let cursor = string(&data["nextCursor"]);
                if !empty && !cursor.is_empty() && cursor != req.value && self.sessions.len() < 4096
                {
                    return self.request(cmd, "session/list", json!({"cursor":cursor}), cursor, "");
                }
                return emit(json!({"event":"history","sessions":self.sessions}));
            }
            _ => return Ok(()),
        }
        self.model.read(data, "model");
        self.mode.read(data, "mode");
        if matches!(cmd, "new" | "load") {
            self.config("ready")?;
            if let Some((id, event)) = self.early_commands.take()
                && id == self.session
            {
                emit(event)?;
            }
            Ok(())
        } else {
            self.config("config")
        }
    }

    fn update(&mut self, params: &V) -> io::Result<()> {
        let session = string(&params["sessionId"]);
        let update = &params["update"];
        if update["sessionUpdate"] == "available_commands_update" && !session.is_empty() {
            let commands: Vec<_> = rows(&update["availableCommands"])
                .filter_map(|item| {
                    let name = item["name"].as_str()?;
                    if name.is_empty()
                        || name.contains(char::is_whitespace)
                        || name.starts_with('/')
                    {
                        return None;
                    }
                    Some(
                        json!({"name":name, "description":string(&item["description"]),
                    "hint":string(&item["input"]["hint"])}),
                    )
                })
                .collect();
            let event = json!({"event":"commands","commands":commands});
            // Some agents advertise commands before the session response.
            if self
                .pending
                .as_ref()
                .is_some_and(|p| p.command == "new" || (p.command == "load" && p.value == session))
            {
                if session != self.session
                    || self.pending.as_ref().is_some_and(|p| p.command == "load")
                {
                    self.early_commands = Some((session.to_owned(), event));
                }
            } else if session == self.session {
                return emit(event);
            }
            return Ok(());
        }
        let loading = self.pending.as_ref().filter(|p| p.command == "load");
        let expected = loading.map_or(self.session.as_str(), |p| p.value.as_str());
        if expected.is_empty() || session != expected {
            return Ok(());
        }
        match string(&update["sessionUpdate"]) {
            "agent_message_chunk" | "user_message_chunk" if update["content"]["type"] == "text" => {
                let user = update["sessionUpdate"] == "user_message_chunk";
                if !user || loading.is_some() {
                    emit(
                        json!({"event":if user {"user"} else {"text"},"text":string(&update["content"]["text"])}),
                    )?;
                }
            }
            "tool_call" | "tool_call_update" => {
                let directory = loading.map_or(self.directory.as_str(), |p| p.directory.as_str());
                let cwd = if directory.is_empty() {
                    self.base.as_path()
                } else {
                    Path::new(directory)
                };
                emit(tool_action(update, cwd))?;
            }
            "config_option_update" if loading.is_none() => {
                self.model.read(update, "model");
                self.mode.read(update, "mode");
                self.config("config")?;
            }
            "current_mode_update" if loading.is_none() => {
                self.mode.current = string(&update["currentModeId"]).to_owned();
                self.config("config")?;
            }
            _ => (),
        }
        Ok(())
    }

    fn agent_request(&mut self, method: &str, rpc_id: &V, params: &V) -> io::Result<()> {
        if method != "session/request_permission" {
            return self.send(json!({"jsonrpc":"2.0","id":rpc_id,"error":{"code":-32601,"message":"Unsupported method"}}));
        }
        let options: Vec<_> = rows(&params["options"])
            .filter_map(|o| {
                let id = o["optionId"].as_str()?;
                Some(json!({
                    "id": id, "name": o["name"].as_str().unwrap_or(id), "kind": string(&o["kind"])
                }))
            })
            .collect();
        if self.cancelling
            || params["sessionId"] != self.session
            || !self.pending.as_ref().is_some_and(|p| p.command == "prompt")
            || options.is_empty()
        {
            return self.send(
                json!({"jsonrpc":"2.0","id":rpc_id,"result":{"outcome":{"outcome":"cancelled"}}}),
            );
        }
        self.sequence += 1;
        let id = self.sequence.to_string();
        let valid = options
            .iter()
            .map(|o| string(&o["id"]).to_owned())
            .collect();
        self.permissions.insert(id.clone(), (rpc_id.clone(), valid));
        let tool = &params["toolCall"];
        let title = tool["title"].as_str().unwrap_or(tr::ASSISTANT_ALLOW_ACTION);
        emit(json!({"event":"permission","id":id,"title":title,"options":options}))
    }

    fn answer(&mut self, id: &str, option: &str) -> io::Result<()> {
        if !self
            .permissions
            .get(id)
            .is_some_and(|(_, options)| options.iter().any(|o| o == option))
        {
            return error("permission", tr::ASSISTANT_STALE_REQUEST);
        }
        let (rpc_id, _) = self.permissions.remove(id).unwrap();
        self.send(json!({"jsonrpc":"2.0","id":rpc_id,
            "result":{"outcome":{"outcome":"selected","optionId":option}}}))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn provider_errors_are_actionable_and_do_not_echo_payloads() {
        for (code, needle) in [
            (401, "auth login"),
            (403, "Доступ"),
            (429, "Лимит"),
            (503, "соединение"),
        ] {
            let reason =
                provider_error(&json!({"data":{"statusCode":code},"message":"secret-token"}));
            assert!(reason.contains(needle));
            assert!(!reason.contains("secret-token"));
        }
        assert!(provider_error(&json!({"message":"unknown model"})).contains("/models"));
        assert!(
            !provider_error(&json!({"message":"Bearer secret-token"})).contains("secret-token")
        );
    }
}
