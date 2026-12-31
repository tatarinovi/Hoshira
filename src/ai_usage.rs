//! One-shot snapshots. Provider errors never contain subprocess output or account data.
use crate::i18n as tr;
use serde_json::{Value, json};
use std::{
    env,
    io::{BufRead, BufReader, Read, Write},
    path::PathBuf,
    process::{Command, Stdio},
};

type Snapshot = Result<Value, &'static str>;
const CODEX_FAILED: &str = tr::USAGE_CHATGPT_TIMEOUT;
const ROUTER_FAILED: &str = tr::USAGE_OPENROUTER_UNREACHABLE;
const BAD_DATA: &str = tr::USAGE_UNEXPECTED_RESPONSE;

pub enum Providers {
    Both,
    ChatGpt,
    OpenRouter,
}

pub fn read(providers: Providers) -> Value {
    let error = |message: &str| json!({"error": message});
    if matches!(providers, Providers::OpenRouter) {
        return json!({"ok":true, "openrouter": openrouter().unwrap_or_else(error)});
    }
    let router = matches!(providers, Providers::Both).then(|| std::thread::spawn(openrouter));
    let mut result = json!({"ok":true, "codex":codex().unwrap_or_else(error)});
    if let Some(router) = router {
        result["openrouter"] = router
            .join()
            .unwrap_or(Err(ROUTER_FAILED))
            .unwrap_or_else(error);
    }
    result
}

fn codex() -> Snapshot {
    let home = env::var_os("HOME").map(PathBuf::from);
    let config = env::var_os("CODEX_HOME")
        .map(PathBuf::from)
        .or_else(|| home.as_ref().map(|h| h.join(".codex")));
    if !config.is_some_and(|path| path.is_dir()) {
        return Err(tr::USAGE_CHATGPT_LOGIN);
    }
    let executable = env::split_paths(&env::var_os("PATH").unwrap_or_default())
        .filter(|dir| dir.is_absolute())
        .map(|dir| dir.join("codex"))
        .chain([PathBuf::from("/usr/lib/chatgpt/resources/codex")])
        .find(|path| path.is_file())
        .ok_or(tr::USAGE_CHATGPT_NOT_FOUND)?;
    // Do not inherit the shell's project directory or start a conversation.
    let mut child = Command::new("timeout")
        .args(["-k", "1", "8"])
        .arg(executable)
        .args([
            "app-server",
            "-c",
            "mcp_servers={}",
            "-c",
            "plugins={}",
            "-c",
            "analytics.enabled=false",
        ])
        .current_dir(home.unwrap_or_else(|| PathBuf::from("/")))
        .env_remove("OPENROUTER_API_KEY")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .map_err(|_| CODEX_FAILED)?;
    let result = exchange(
        child.stdin.take().unwrap(),
        BufReader::new(child.stdout.take().unwrap().take(1024 * 1024)),
    );
    // EOF tells app-server to shut down, even if parsing failed.
    let _ = child.wait();
    result
}

fn exchange(mut input: impl Write, output: impl BufRead) -> Snapshot {
    writeln!(
        input,
        "{}",
        json!({"id":1, "method":"initialize", "params":{
            "clientInfo":{"name":"hoshira","version":env!("CARGO_PKG_VERSION")}
        }})
    )
    .map_err(|_| CODEX_FAILED)?;
    let mut expected = 1;
    for line in output.lines() {
        let reply: Value =
            serde_json::from_str(&line.map_err(|_| CODEX_FAILED)?).map_err(|_| BAD_DATA)?;
        if reply["id"] != expected || reply.get("method").is_some() {
            continue;
        }
        if reply.get("error").is_some() {
            return Err(tr::USAGE_CHATGPT_UNAUTHORIZED);
        }
        let result = reply.get("result").ok_or(BAD_DATA)?;
        if expected == 2 {
            let limits = result
                .pointer("/rateLimitsByLimitId/codex")
                .unwrap_or(&result["rateLimits"]);
            let primary = window(&limits["primary"]);
            let secondary = window(&limits["secondary"]);
            if primary.is_none() && secondary.is_none() {
                return Err(tr::USAGE_CHATGPT_LIMITS_UNAVAILABLE);
            }
            return Ok(json!({"primary":primary,"secondary":secondary}));
        }
        writeln!(input, "{}", json!({"method":"initialized"})).map_err(|_| CODEX_FAILED)?;
        writeln!(
            input,
            "{}",
            json!({"id":2,"method":"account/rateLimits/read",
            "params":{"excludeResetCreditDetails":true}})
        )
        .map_err(|_| CODEX_FAILED)?;
        expected = 2;
    }
    Err(CODEX_FAILED)
}

fn window(value: &Value) -> Option<Value> {
    let used = value["usedPercent"].as_u64()?;
    Some(json!({
        "remaining":100_u64.saturating_sub(used),
        "minutes":value["windowDurationMins"].as_u64().filter(|n| *n > 0),
        "reset":value["resetsAt"].as_u64().filter(|n| *n > 0),
    }))
}

fn key() -> Option<String> {
    let secret = env::var("OPENROUTER_API_KEY")
        .ok()
        .filter(|s| !s.trim().is_empty())
        .or_else(|| {
            let out = Command::new("timeout")
                .args([
                    "-k",
                    "1",
                    "4",
                    "secret-tool",
                    "lookup",
                    "service",
                    "hoshira",
                    "account",
                    "openrouter",
                ])
                .stdin(Stdio::null())
                .stderr(Stdio::null())
                .output()
                .ok()?;
            if !out.status.success() {
                return None;
            }
            String::from_utf8(out.stdout).ok()
        })?;
    let token = secret.trim();
    (!token.is_empty() && token.len() <= 1024 && token.bytes().all(|b| b.is_ascii_graphic()))
        .then(|| token.to_owned())
}

fn openrouter() -> Snapshot {
    let token = key().ok_or(tr::USAGE_OPENROUTER_KEY_REQUIRED)?;
    let mut data = usage(&request(&token, "https://openrouter.ai/api/v1/key")?)?;
    match request(&token, "https://openrouter.ai/api/v1/credits").and_then(|body| balance(&body)) {
        Ok(value) => data["balance"] = json!(value),
        Err(reason) => data["balance_error"] = json!(reason),
    }
    Ok(data)
}

fn request(token: &str, endpoint: &'static str) -> Result<String, &'static str> {
    // -q disables user curlrc. Send a single header through stdin, never argv.
    let mut child = Command::new("curl")
        .args([
            "-q",
            "--silent",
            "--proto",
            "=https",
            "--connect-timeout",
            "4",
            "--max-time",
            "8",
            "--max-filesize",
            "65536",
            "--header",
            "@-",
            "--write-out",
            "\n%{response_code}",
            endpoint,
        ])
        .env_remove("OPENROUTER_API_KEY")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .map_err(|_| tr::USAGE_CURL_UNAVAILABLE)?;
    let sent = writeln!(child.stdin.take().unwrap(), "Authorization: Bearer {token}");
    let out = child.wait_with_output().map_err(|_| ROUTER_FAILED)?;
    if sent.is_err() || !out.status.success() {
        return Err(ROUTER_FAILED);
    }
    String::from_utf8(out.stdout).map_err(|_| BAD_DATA)
}

fn balance(response: &str) -> Result<f64, &'static str> {
    let (body, status) = response.rsplit_once('\n').ok_or(BAD_DATA)?;
    match status {
        "200" => (),
        "401" | "403" => return Err(tr::USAGE_BALANCE_FORBIDDEN),
        _ => return Err(tr::USAGE_BALANCE_UNAVAILABLE),
    }
    let reply: Value = serde_json::from_str(body).map_err(|_| BAD_DATA)?;
    let credits = reply["data"]["total_credits"].as_f64().ok_or(BAD_DATA)?;
    let spent = reply["data"]["total_usage"].as_f64().ok_or(BAD_DATA)?;
    Ok(credits - spent)
}

fn usage(response: &str) -> Snapshot {
    let (body, status) = response.rsplit_once('\n').ok_or(BAD_DATA)?;
    match status {
        "200" => (),
        "401" | "403" => return Err(tr::USAGE_INVALID_OPENROUTER_KEY),
        "429" => return Err(tr::USAGE_OPENROUTER_RETRY_LATER),
        _ => return Err(ROUTER_FAILED),
    }
    let reply: Value = serde_json::from_str(body).map_err(|_| BAD_DATA)?;
    let data = &reply["data"];
    let cost = |name: &str| data[name].as_f64().filter(|n| *n >= 0.).ok_or(BAD_DATA);
    let limit = cost("limit").ok();
    let remaining = limit
        .and_then(|_| data["limit_remaining"].as_f64())
        .map(|n| n.max(0.));
    Ok(json!({
        "daily":cost("usage_daily")?, "weekly":cost("usage_weekly")?,
        "monthly":cost("usage_monthly")?, "limit":limit, "remaining":remaining,
    }))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn credits_are_separate_from_key_limit() {
        assert_eq!(
            balance("{\"data\":{\"total_credits\":20,\"total_usage\":4.5}}\n200"),
            Ok(15.5)
        );
        assert_eq!(balance("private\n403"), Err("Ключ без доступа к балансу"));
        assert!(balance("{}\n200").is_err());
    }

    #[test]
    fn handles_notifications_and_prefers_the_codex_bucket() {
        let replies = br#"{"id":1,"result":{}}
{"method":"remoteControl/status/changed"}
{"id":2,"result":{"accountId":"private","rateLimits":{"primary":{"usedPercent":1}},"rateLimitsByLimitId":{"codex":{"primary":{"usedPercent":32,"windowDurationMins":300,"resetsAt":1798459000},"secondary":{"usedPercent":58}}}}}"#;
        let mut requests = Vec::new();
        let result = exchange(&mut requests, replies.as_slice()).unwrap();
        assert_eq!(
            result,
            json!({"primary":{"remaining":68,"minutes":300,"reset":1798459000},
            "secondary":{"remaining":42,"minutes":null,"reset":null}})
        );
        let methods: Vec<_> = requests
            .lines()
            .map(|line| serde_json::from_str::<Value>(&line.unwrap()).unwrap()["method"].clone())
            .collect();
        assert_eq!(
            methods,
            ["initialize", "initialized", "account/rateLimits/read"]
        );
    }

    #[test]
    fn legacy_bucket_and_missing_windows() {
        let response = b"{\"id\":1,\"result\":{}}\n{\"id\":2,\"result\":{\"rateLimits\":{\"secondary\":{\"usedPercent\":101}}}}";
        let result = exchange(Vec::new(), response.as_slice()).unwrap();
        assert_eq!(result["secondary"]["remaining"], 0);
        assert!(result["primary"].is_null());
        assert!(window(&json!({"usedPercent":-1})).is_none());
    }

    #[test]
    fn filters_sensitive_data_and_preserves_uncapped_keys() {
        let result = usage("{\"data\":{\"label\":\"private\",\"usage_daily\":1.24,\"usage_weekly\":7.83,\"usage_monthly\":18.6,\"limit\":null}}\n200").unwrap();
        assert_eq!(
            result,
            json!({"daily":1.24,"weekly":7.83,"monthly":18.6,"limit":null,"remaining":null})
        );
        assert!(usage("{}\n200").is_err());
        assert!(!usage("private\n401").unwrap_err().contains("private"));
        assert!(
            !exchange(
                Vec::new(),
                br#"{"id":1,"error":{"message":"private"}}"#.as_slice()
            )
            .unwrap_err()
            .contains("private")
        );
    }

    #[test]
    fn uses_key_budget_instead_of_inferring_it_from_monthly_spend() {
        let result = usage("{\"data\":{\"usage_daily\":0,\"usage_weekly\":1,\"usage_monthly\":3,\"limit\":50,\"limit_remaining\":31.4}}\n200").unwrap();
        assert_eq!(result["remaining"], 31.4);
    }
}
