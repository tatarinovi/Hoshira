"""Verify balanced wallpaper models locally, or install missing weights on demand."""
import argparse
import fcntl
import hashlib
import http.client
import importlib.util
import json
import os
from pathlib import Path
import runpy
import signal
import tempfile
import time
import urllib.request
from urllib.parse import urlsplit

# Use exactly the same file names, order and SHA-256 values as inference.
worker = runpy.run_path(str(Path(__file__).with_name("layer_worker.py")))
WEIGHTS = worker["WEIGHTS"]
SOURCES = {
    "birefnet-lite-fp16.onnx": (114538221, "https://huggingface.co/onnx-community/"
        "BiRefNet_lite-ONNX/resolve/de15b22ba131738a16dff04aab8bdf8dc32e3ac1/onnx/model_fp16.onnx"),
    "da2-small-q8.onnx": (27258801, "https://huggingface.co/onnx-community/"
        "depth-anything-v2-small/resolve/4472b7362082ad9968fee890ca0f1e5aca36b93d/onnx/model_quantized.onnx"),
}


class Failure(Exception):
    pass


class SecureRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if urlsplit(newurl).scheme != "https":
            raise Failure("network")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def verified(path):
    return (path.is_file() and path.stat().st_size == SOURCES[path.name][0]
            and worker["digest"](path) == WEIGHTS[path.name])


def fetch(path, progress):
    size, url = SOURCES[path.name]
    opener = urllib.request.build_opener(SecureRedirect)
    received = 0
    digest = hashlib.sha256()
    # Keep the current file untouched until the replacement is complete.
    with (
        tempfile.TemporaryDirectory(dir=path.parent, prefix=".layer-") as tmp,
        (Path(tmp) / "model").open("wb") as out,
    ):
        try:
            stream = opener.open(url, timeout=30)
        except (OSError, http.client.HTTPException, ValueError):
            raise Failure("network")
        with stream:
            while True:
                try:
                    chunk = stream.read(256 * 1024)
                except (OSError, http.client.HTTPException):
                    raise Failure("network")
                if not chunk:
                    break
                received += len(chunk)
                if received > size:
                    raise Failure("integrity")
                digest.update(chunk)
                out.write(chunk)
                if received < size:
                    progress(received)
        if received != size or digest.hexdigest() != WEIGHTS[path.name]:
            raise Failure("integrity")
        out.flush()
        os.fsync(out.fileno())
        os.replace(out.name, path)


def cancel(*_):
    raise Failure("cancelled")


def run(root, download):
    status = dict(ready=[False, False], runtime=all(importlib.util.find_spec(mod) is not None
                  for mod in ("PIL", "numpy", "onnxruntime")), progress=0, index=0, error="")

    def emit():
        print(json.dumps(status), flush=True)

    def scan():
        status["ready"] = [verified(root / name) for name in WEIGHTS]
        status["index"] = 0 if not status["ready"][0] else 1
        status["progress"] = int(all(status["ready"]))

    try:
        if not download:
            scan()
            emit()
            return 0
        root.mkdir(mode=0o700, parents=True, exist_ok=True)
        with (root / ".download.lock").open("a") as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                scan()
                raise Failure("busy")
            scan()
            emit()
            missing = [(i, name) for i, name in enumerate(WEIGHTS) if not status["ready"][i]]
            total = sum(SOURCES[name][0] for _, name in missing)
            completed = 0
            last = 0

            def update(received):
                nonlocal last
                now = time.monotonic()
                if now - last >= .1:
                    last = now
                    status["progress"] = (completed + received) / total
                    emit()

            for i, name in missing:
                if status["index"] != i:
                    status["index"] = i
                    emit()
                fetch(root / name, update)
                completed += SOURCES[name][0]
                status["progress"] = completed / total
                status["ready"][i] = True
                emit()
        return 0
    except (Failure, OSError) as exc:
        status["error"] = str(exc) if isinstance(exc, Failure) else "storage"
        emit()
        return 143 if status["error"] == "cancelled" else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=("status", "download"))
    os.umask(0o077)
    signal.signal(signal.SIGTERM, cancel)
    raise SystemExit(run(Path.home() / ".local/lib/hoshira/layers/models",
                         parser.parse_args().mode == "download"))
