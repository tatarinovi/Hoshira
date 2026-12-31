"""One OpenAI-compatible request. Only JSON lines on private pipes, never argv."""
import http.client
import json
from pathlib import Path
import resource
import signal
import subprocess
import sys
from urllib.parse import urlsplit

# Under -I only import siblings from this installation, never the working directory.
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from service_text import TEXT

LIMIT = 4 * 1024 * 1024


class Problem(Exception):
    """Only fixed messages may cross the provider boundary."""


def emit(**event):
    print(json.dumps(event, ensure_ascii=False), flush=True)


def deadline(*_):
    raise TimeoutError()


def secret(url, op, key=None):
    args = ["secret-tool", op]
    if op == "store":
        args += ["--label=Hoshira AI"]
    args += ["application", "hoshira-ai", "endpoint", url]
    try:
        result = subprocess.run(args, input=(key or "").encode(), capture_output=True,
                                timeout=20, check=True)
    except (OSError, subprocess.SubprocessError):
        raise Problem(TEXT["ai.credential_store"]) from None
    return result.stdout.decode().strip()


def valid_key(value):
    if not value or not value.isascii() or not value.isprintable() or " " in value:
        raise Problem(TEXT["ai.invalid_key"])
    return value


def events(response):
    data = []
    total = 0
    while True:
        line = response.readline(LIMIT + 1)
        if not line:
            raise Problem(TEXT["ai.stream_ended"])
        total += len(line)
        if total > LIMIT * 4:
            raise Problem(TEXT["ai.response_too_large"])
        line = line.decode().rstrip("\r\n")
        if line.startswith("data:"):
            data.append(line[5:].lstrip(" "))
        elif not line and data:
            payload = "\n".join(data)
            data.clear()
            if payload.strip() == "[DONE]":
                return
            yield json.loads(payload)


def content(item, stream):
    if "error" in item:
        raise Problem(TEXT["ai.generation_error"])
    choices = item["choices"]
    if not choices and stream:
        return ""
    choice = choices[0]
    text = choice["delta" if stream else "message"].get("content") or ""
    if not isinstance(text, str):
        raise Problem(TEXT["ai.missing_text"])
    return text


def read_json(response):
    raw = response.read(LIMIT + 1)
    if len(raw) > LIMIT:
        raise Problem(TEXT["ai.response_too_large"])
    return json.loads(raw)


def request(job):
    ai = job["ai"]
    action = job["op"]
    if ai["provider"] != "openai":
        raise Problem(TEXT["ai.unknown_provider"])
    url = ai["base_url"].rstrip("/")
    try:
        parsed = urlsplit(url)
        port = parsed.port
        if (parsed.scheme not in ("http", "https") or not parsed.hostname or port == 0
                or not url.isascii() or any(c in "@?#\\" or c.isspace() or not c.isprintable() for c in url)):
            raise ValueError()
    except ValueError:
        raise Problem(TEXT["ai.invalid_url"]) from None
    if action in ("store", "clear"):
        secret(url, action, valid_key(job["key"]) if action == "store" else None)
        emit(stored=action == "store")
        return
    if not ai["enabled"]:
        raise Problem(TEXT["ai.disabled"])
    timeout = ai["timeout"]
    signal.signal(signal.SIGALRM, deadline)
    signal.alarm(timeout)
    headers = {"Content-Type": "application/json"}
    if ai["use_key"]:
        headers["Authorization"] = "Bearer " + valid_key(secret(url, "lookup"))
    chat = action == "chat"
    path = parsed.path + ("/chat/completions" if chat else "/models")
    body = None
    if chat:
        if not ai["model"]:
            raise Problem(TEXT["ai.select_model"])
        params = {k: ai[k] for k in ("model", "stream", "temperature", "top_p", "max_tokens")}
        params["messages"] = job["messages"]
        mode = ai.get("thinking", "auto")
        if mode in ("on", "off"):
            params["chat_template_kwargs"] = {"enable_thinking": mode == "on"}
        elif mode in ("low", "medium", "high"):
            params["reasoning_effort"] = mode
        body = json.dumps(params, ensure_ascii=False).encode()
    # Direct connection, with no redirects, proxy environment or ambient credentials.
    kind = http.client.HTTPSConnection if parsed.scheme == "https" else http.client.HTTPConnection
    client = kind(parsed.hostname, port, timeout=timeout)
    try:
        client.request("POST" if chat else "GET", path, body, headers)
        with client.getresponse() as response:
            if response.status in (401, 403):
                raise Problem(TEXT["ai.access_denied"])
            if not 200 <= response.status < 300:
                raise Problem(TEXT["ai.http_error"].format(status=response.status))
            if not chat:
                rows = read_json(response)["data"]
                ids = list(dict.fromkeys(row["id"] for row in rows
                           if isinstance(row.get("id"), str) and row["id"].strip()
                           and row["id"].isprintable() and len(row["id"].encode()) <= 320))
                thinking = {}
                for row in rows:
                    capabilities = row.get("capabilities") or {}
                    if row.get("supports_thinking") is True or (
                            isinstance(capabilities, dict) and capabilities.get("thinking") is True):
                        thinking[row["id"]] = "toggle"
                    elif "reasoning_effort" in (row.get("supported_parameters") or []):
                        thinking[row["id"]] = "effort"
                emit(models=ids, thinking=thinking)
                return
            length = 0
            for item in events(response) if ai["stream"] else [read_json(response)]:
                text = content(item, ai["stream"])
                length += len(text.encode())
                if length > LIMIT:
                    raise Problem(TEXT["ai.message_too_long"])
                if text:
                    emit(delta=text)
            if not length:
                raise Problem(TEXT["ai.empty_response"])
            emit(done=True)
    finally:
        client.close()


if __name__ == "__main__":
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    try:
        request(json.loads(sys.stdin.readline()))
    except Problem as exc:
        emit(error=str(exc))
    except TimeoutError:
        emit(error=TEXT["ai.timeout"])
    except http.client.IncompleteRead:
        emit(error=TEXT["ai.stream_ended"])
    except (OSError, http.client.HTTPException):
        emit(error=TEXT["ai.unavailable"])
    except Exception:
        emit(error=TEXT["ai.invalid_response"])
