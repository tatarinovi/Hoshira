"""One session per shell. Serialize SQLite mutations and supervise one HTTP child."""
import json
import os
from pathlib import Path
import queue
import resource
import signal
import subprocess
import sys
import threading
import time

# -I deliberately excludes both the current directory and user site packages.
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from naomi_history import History
from naomi_persona import DEFAULT, conversation
from service_text import TEXT


def emit(event, **fields):
    print(json.dumps(dict(event=event, **fields), ensure_ascii=False), flush=True)


def listen(stream, origin, inbox):
    try:
        for line in stream:
            inbox.put((origin, json.loads(line)))
    finally:
        inbox.put((origin, None))


class Session:
    def __init__(self):
        self.history = None
        self.child = None
        self.inbox = queue.Queue()

    def watch(self, stream, origin):
        threading.Thread(target=listen, args=(stream, origin, self.inbox), daemon=True).start()

    def finish(self, status, error=""):
        if not self.child:
            return
        child, self.child = self.child, None
        if child.poll() is None:
            child.kill()
        child.wait()
        child.stdout.close()
        if self.buffer:
            self.flush()
        self.reply.update(status=status, error=error)
        self.history.update(self.reply)
        emit("finished", message=self.reply)

    def flush(self):
        emit("delta", text=self.buffer)
        self.buffer = ""
        self.next_flush = time.monotonic() + 0.045
        if time.monotonic() >= self.checkpoint:
            self.history.update(self.reply)
            self.checkpoint = time.monotonic() + 1

    def start(self, job):
        ai, persona = job["ai"], job["persona"]
        if not (ai["enabled"] and ai["model"] and persona["enabled"]
                and persona["integration"] == "system"):
            emit("error", error=TEXT["naomi.disabled"])
            return
        retry = job["op"] == "retry"
        user, self.reply = self.history.begin(ai, None if retry else job["text"])
        emit("started", user=user, message=self.reply, retry=retry)
        try:
            messages = conversation(ai, persona, self.history, user)
        except ValueError as exc:
            self.reply.update(status="error", error=str(exc))
            self.history.update(self.reply)
            emit("finished", message=self.reply)
            return
        self.next_flush = self.checkpoint = 0
        self.buffer = ""
        self.child = subprocess.Popen(
            [sys.executable, "-I", str(Path(__file__).with_name("ai_provider.py"))],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        self.watch(self.child.stdout, self.child)
        self.child.stdin.write(json.dumps(dict(op="chat", ai=ai, messages=messages)) + "\n")
        self.child.stdin.close()

    def receive(self, data):
        if not data or "error" in data:
            self.finish("error", (data or {}).get("error", TEXT["naomi.stream_ended"]))
        elif "done" in data:
            self.finish("ok")
        elif "delta" in data:
            self.reply["text"] += data["delta"]
            self.buffer += data["delta"]
            if time.monotonic() >= self.next_flush:
                self.flush()

    def handle(self, job):
        op = job["op"]
        if op == "open":
            self.finish("cancelled")
            if self.history:
                self.history.db.close()
            self.history = History(job["save"])
            emit("opened", rows=self.history.page(size=10)[0], draft=self.history.draft(), prompt=DEFAULT)
        elif op == "page":
            rows, more = self.history.page(job["query"], job["date"], job.get("before"))
            emit("page", rows=rows, more=more, token=job["token"], dates=self.history.dates())
        elif op == "draft":
            self.history.edit(job["text"])
        elif op in ("send", "retry") and not self.child:
            self.start(job)
        elif op == "stop":
            self.finish("cancelled")
        elif op == "clear":
            self.finish("cancelled")
            self.history.clear()
            emit("cleared")

    def run(self):
        self.watch(sys.stdin, None)
        while True:
            timeout = max(0, self.next_flush - time.monotonic()) if self.child and self.buffer else None
            try:
                origin, job = self.inbox.get(timeout=timeout)
            except queue.Empty:
                self.flush()
                continue
            if origin is None:
                if job is None:
                    return
                self.handle(job)
            elif origin is self.child:
                self.receive(job)


if __name__ == "__main__":
    os.umask(0o077)
    resource.setrlimit(resource.RLIMIT_CORE, (0, 0))
    session = Session()
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    try:
        session.run()
    except Exception:
        emit("error", error=TEXT["naomi.history_error"])
    finally:
        session.finish("cancelled")
