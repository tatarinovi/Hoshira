"""Opt-in test of the real Naomi worker against an already running loopback server."""
import argparse
import asyncio
import json
import os
from pathlib import Path
import stat
import subprocess
import sys
import tempfile
import time

SERVICES = Path(__file__).resolve().parents[1] / "ui/services"
PERSONA = dict(enabled=True, integration="system", name="Наоми", user="Собеседник", prompt="")


def require(ok, message):
    if not ok:
        raise RuntimeError(message)


async def exercise(env, ai, persisted=None):
    process = await asyncio.create_subprocess_exec(
        sys.executable, "-I", SERVICES / "naomi_chat.py", stdin=subprocess.PIPE,
        stdout=subprocess.PIPE, env=env, limit=1024 * 1024)

    async def send(op, **options):
        process.stdin.write(json.dumps(dict(op=op, **options)).encode() + b"\n")
        await process.stdin.drain()

    async def receive():
        line = await asyncio.wait_for(process.stdout.readline(), timeout=ai["timeout"] + 5)
        require(line, "worker terminated early")
        event = json.loads(line)
        require(event["event"] != "error", event.get("error", "worker error"))
        return event

    try:
        await send("open", save=True)
        opened = await receive()
        require(opened["event"] == "opened", "missing history")
        if persisted is not None:
            require(opened["rows"] == persisted and opened["draft"] == "Сохранённый черновик 🌙",
                    "restart lost messages, metadata or draft")
            await send("page", query="МаяК", date="", token=9)
            page = await receive()
            require(page["event"] == "page" and page["token"] == 9 and page["rows"], "search failed")
            return
        require(opened["rows"] == [], "test state was not empty")
        rows = []
        streamed = False
        for index, prompt in enumerate((
            "Привет! Придумай четыре коротких названия для маяка. Ответь на русском.",
            "Где лучше поставить маяк? Предложи одно место и кратко объясни почему.",
            "Придумай десять предложений о море и морских птицах.",
            "Напиши длинный рассказ о путешествии на остров, сделай его подробным, не менее 500 слов.",
        )):
            cancel = index == 3
            started = time.monotonic()
            await send("send", ai=ai, persona=PERSONA, text=prompt)
            begin = await receive()
            require(begin["event"] == "started" and begin["user"]["text"] == prompt, "no user row")
            rows.append(begin["user"])
            pieces = []
            first_s = None
            while True:
                event = await receive()
                if event["event"] == "finished":
                    break
                require(event["event"] == "delta", "unexpected worker event")
                if not pieces:
                    first_s = round(time.monotonic() - started, 3)
                    if cancel:
                        await send("stop")
                pieces.append(event["text"])
            answer = event["message"]
            require(answer["status"] == ("cancelled" if cancel else "ok"),
                    "request failed: " + answer["status"] + " " + answer.get("error", ""))
            require(pieces and "".join(pieces) == answer["text"], "missing or repeated chunks")
            streamed |= len(pieces) > 1
            require(answer["id"] == begin["message"]["id"] and answer["model"] == ai["model"],
                    "reply metadata mismatch")
            rows.append(answer)
            print(json.dumps(dict(request=index + 1, chunks=len(pieces), chars=len(answer["text"]),
                                  first_text_s=first_s, status=answer["status"])), flush=True)
        require(streamed, "no incremental text received in any answer")
        require(len({row["id"] for row in rows}) == len(rows), "reused ids")
        await send("draft", text="Сохранённый черновик 🌙")
        return rows
    finally:
        process.stdin.close()
        try:
            await asyncio.wait_for(process.wait(), 5)
        except asyncio.TimeoutError:
            process.terminate()
            await process.wait()
            raise
        require(process.returncode == 0, "worker exit failure")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("model")
    parser.add_argument("--port", type=int, default=8080)
    args = parser.parse_args()
    require(0 < args.port <= 65535, "invalid port")
    ai = dict(enabled=True, provider="openai", base_url=f"http://127.0.0.1:{args.port}/v1",
              model=args.model, stream=True, context=8192, max_tokens=320, temperature=0.4,
              top_p=0.95, timeout=180, use_key=False, thinking="auto")
    with tempfile.TemporaryDirectory(prefix="naomi-local-") as tmp:
        env = dict(HOME=tmp, XDG_STATE_HOME=tmp, DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent",
                   PATH=os.environ["PATH"], LANG="C.UTF-8")
        result = subprocess.run([sys.executable, "-I", SERVICES / "ai_provider.py"],
                                input=json.dumps(dict(op="models", ai=ai)), env=env,
                                capture_output=True, text=True, check=True, timeout=190)
        require(args.model in json.loads(result.stdout).get("models", []), "model not advertised")
        rows = asyncio.run(exercise(env, ai))
        asyncio.run(exercise(env, ai, rows))
        db = Path(tmp) / "hoshira/naomi/chat.sqlite3"
        require(stat.S_IMODE(db.stat().st_mode) & 0o077 == 0, "transcript readable by others")
        print("NAOMI_LOCAL_SERVICE_PASS")


if __name__ == "__main__":
    main()
