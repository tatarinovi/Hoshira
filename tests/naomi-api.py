"""Loopback-only OpenAI fixture and end-to-end tests of the private worker protocol."""
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
import unittest

ROOT = Path(__file__).resolve().parents[1] / "ui/services"
TEXT = json.loads((ROOT.parent / "i18n/ru/services.json").read_text(encoding="utf-8"))
AI = dict(enabled=True, provider="openai", model="local", use_key=False,
          context=2048, max_tokens=96, stream=True, timeout=4, temperature=0.4, top_p=0.9)
PERSONA = dict(enabled=True, integration="system", name="Наоми", user="Маша", prompt="Друг")


class Mock(BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_GET(self):
        if self.path.startswith("/auth") and self.headers.get("Authorization") != "Bearer test-only":
            self.send_error(401)
            return
        if self.path.startswith("/bad"):
            self.send_error(400)
            return
        if self.path.startswith("/fail"):
            self.send_error(503)
            return
        self.send_response(200)
        self.end_headers()
        rows = [] if self.path.startswith("/empty") else [{"id": "local", "supports_thinking": True}, {"id": "模型"}]
        self.wfile.write(json.dumps(dict(data=rows)).encode())

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.server.requests.append(body)
        if body["model"] == "bad":
            self.send_error(429)
            return
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream" if body["stream"] else "application/json")
        self.end_headers()
        if body["model"] == "hang":
            time.sleep(3)
            return
        if not body["stream"]:
            self.wfile.write(json.dumps(dict(choices=[dict(message=dict(content="Без потока"))])).encode())
            return
        try:
            self.wfile.write(b": keepalive\r\n\r\n")
            parts = ["Привет, ", "🌙! ", "Как прошёл твой день?"]
            if body["model"] == "long":
                parts = ["<b>Ночное небо</b>\n", "Посмотри на звёзды. " * 160]
            elif body["messages"][-1]["content"] == "Расскажи про звёзды":
                parts = ["Присмотрись к небу. ", "Свет некоторых звёзд шёл до нас сотни лет!"]
            for text in parts:
                chunk = dict(choices=[dict(delta=dict(content=text))])
                self.wfile.write(("data: " + json.dumps(chunk, ensure_ascii=False) + "\r\n\r\n").encode())
                self.wfile.flush()
                if body["model"] == "cut":
                    return
                time.sleep(0.4 if body["model"] == "slow" else 0.02)
            self.wfile.write(b"data: [DONE]\n\n")
        except (BrokenPipeError, ConnectionResetError):
            pass


class Chat(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.env = dict(os.environ, HOME=self.tmp.name, XDG_STATE_HOME=self.tmp.name,
                        DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent", PATH=self.tmp.name + ":/usr/bin")
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Mock)
        self.server.requests = []
        threading.Thread(target=self.server.serve_forever, args=(0.05,), daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.url = "http://127.0.0.1:" + str(self.server.server_port)
        self.ai = dict(AI, base_url=self.url + "/v1")
        self.open()

    def open(self, save=True):
        self.proc = subprocess.Popen([sys.executable, "-I", ROOT / "naomi_chat.py"], text=True,
                                     env=self.env, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.addCleanup(self.close, self.proc)
        self.write("open", save=save)
        return self.read("opened")

    def close(self, proc):
        proc.stdin.close()
        proc.wait(timeout=4)
        proc.stdout.close()

    def write(self, op, **fields):
        self.proc.stdin.write(json.dumps(dict(op=op, **fields)) + "\n")
        self.proc.stdin.flush()

    def read(self, event):
        while True:
            line = self.proc.stdout.readline()
            self.assertTrue(line, "worker exited")
            item = json.loads(line)
            if item["event"] == event:
                return item
            self.assertNotEqual(item["event"], "error", item)

    def send(self, model="local", text="Привет", op="send", **options):
        self.write(op, text=text, ai=dict(self.ai, model=model, **options), persona=PERSONA)

    def result(self):
        return self.read("finished")["message"]

    def provider(self, path, op="models", **options):
        job = dict(op=op, ai=dict(self.ai, base_url=self.url + path, **options), key="test-only")
        result = subprocess.run([sys.executable, "-I", ROOT / "ai_provider.py"], env=self.env,
                                input=json.dumps(job), text=True, capture_output=True, check=True)
        self.assertNotIn("test-only", result.stdout + result.stderr)
        return json.loads(result.stdout)

    def test_provider(self):
        self.assertEqual(self.provider("/v1")["models"], ["local", "模型"])
        self.assertEqual(self.provider("/v1")["thinking"], {"local":"toggle"})
        self.assertEqual(self.provider("/empty")["models"], [])
        self.assertIn("ключ", self.provider("/auth")["error"])
        self.assertEqual(self.provider("/bad")["error"], TEXT["ai.http_error"].format(status=400))
        self.assertIn("503", self.provider("/fail")["error"])
        self.assertEqual(self.provider("/v1", enabled=False)["error"], TEXT["ai.disabled"])
        self.assertIn("адрес", self.provider("/?key=x")["error"])
        self.server.shutdown()
        self.server.server_close()
        self.assertIn("недоступен", self.provider("/v1")["error"])

    def test_key(self):
        helper = Path(self.tmp.name) / "secret-tool"
        helper.write_text('#!/bin/sh\ncase "$1" in\nstore) cat > "$HOME/secret";;\n'
                          'lookup) cat "$HOME/secret";;\nclear) :;; esac\n')
        helper.chmod(0o700)
        self.assertTrue(self.provider("/auth", "store")["stored"])
        self.assertIn("local", self.provider("/auth", use_key=True)["models"])

    def test_cancel_retry_timeout(self):
        self.send("cut")
        self.assertIn("прерван", self.result()["error"])
        self.send("slow", op="retry")
        self.assertTrue(self.read("delta")["text"])
        self.write("stop")
        self.assertEqual(self.result()["status"], "cancelled")
        self.send("hang", op="retry", timeout=1)
        self.assertIn("время", self.result()["error"])
        self.send("bad", op="retry")
        self.assertIn("429", self.result()["error"])
        self.send(op="retry", stream=False)
        self.assertEqual(self.result()["text"], "Без потока")
        self.assertEqual(len(self.server.requests[-1]["messages"]), 2)

    def test_abort_and_resume(self):
        self.send("local")
        self.assertEqual(self.result()["status"], "ok")
        self.close(self.proc)
        # Simulate the state left on disk after a power loss.
        db = sqlite3.connect(next(Path(self.tmp.name).rglob("*.sqlite3")))
        with db:
            db.execute("UPDATE messages SET status='pending' WHERE role='assistant'")
        db.close()
        restored = self.open()
        self.assertEqual(restored["rows"][-1]["status"], "error")
        self.assertEqual(restored["rows"][-1]["error"], TEXT["naomi.interrupted"])
        self.send(op="retry", thinking="low")
        self.assertEqual(self.result()["status"], "ok")
        self.assertEqual(self.server.requests[-1]["reasoning_effort"], "low")

    def test_restart_and_context(self):
        self.send(enabled=False)
        self.read("error")
        self.assertFalse(self.server.requests)
        self.send(text="Привет 🌍", thinking="off")
        msg = self.result()
        self.assertFalse(self.server.requests[-1]["chat_template_kwargs"]["enable_thinking"])
        self.assertEqual(msg["text"], "Привет, 🌙! Как прошёл твой день?")
        self.assertEqual(self.server.requests[-1]["messages"][0]["content"],
                         TEXT["naomi.participants"].format(**PERSONA) + PERSONA["prompt"])
        self.write("draft", text="черновик\n続き")
        self.close(self.proc)
        restored = self.open()
        self.assertEqual(restored["draft"], "черновик\n続き")
        self.assertEqual(restored["rows"][-1], msg)
        self.assertEqual(next(Path(self.tmp.name).rglob("*.sqlite3")).stat().st_mode & 0o777, 0o600)
        self.send("模型", "а" * 120, context=512)
        self.assertEqual(self.result()["model"], "模型")
        body = self.server.requests[-1]
        self.assertEqual(len(body["messages"]), 2)
        self.assertEqual(body["temperature"], 0.4)
        self.assertEqual(body["max_tokens"], 96)
        self.send(text="字" * 50000)
        self.assertIn("контекст", self.result()["error"])
        self.write("page", query="ПРИВЕТ", date="", token=1)
        self.assertEqual(len(self.read("page")["rows"]), 3)
        self.write("open", save=False)
        self.assertEqual(self.read("opened")["rows"], [])
        self.write("clear")
        self.read("cleared")
        self.write("open", save=True)
        self.assertEqual(self.read("opened")["rows"], [])


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "fixture":
        server = ThreadingHTTPServer(("127.0.0.1", 0), Mock)
        server.requests = []
        print(server.server_port, flush=True)
        server.serve_forever()
    else:
        unittest.main()
