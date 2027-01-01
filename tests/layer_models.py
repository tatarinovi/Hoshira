"""Offline checks. Run python3 -IB tests/layer_models.py."""
import contextlib
import fcntl
import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import signal
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("models", Path(__file__).resolve().parents[1]
                                             / "ui/services/layer_models.py")
models = importlib.util.module_from_spec(spec)
spec.loader.exec_module(models)


class ModelTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name) / "models"
        self.a, self.b = [self.root / name for name in models.WEIGHTS]
        for name, data in zip(models.WEIGHTS, [b"first", b"second"]):
            self.enterContext(patch.dict(models.SOURCES, {name: (len(data), "https://example.invalid/" + name)}))
            self.enterContext(patch.dict(models.WEIGHTS, {name: hashlib.sha256(data).hexdigest()}))
        self.stream = self.enterContext(patch.object(models.urllib.request, "build_opener")).return_value.open

    def request(self, download=True, expected=0, profile="balanced"):
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            self.assertEqual(models.run(self.root, download, profile), expected)
        self.events = [json.loads(line) for line in buf.getvalue().splitlines()]
        for row in self.events:
            self.assertEqual(set(row), {"ready", "runtime", "progress", "index", "error", "sizes"})
            self.assertIn(row["index"], range(len(models.PROFILES[profile])))
            self.assertEqual(row["sizes"],[models.SOURCES[name][0] for name in models.PROFILES[profile]])
            self.assertTrue(0 <= row["progress"] <= 1)
        return self.events[-1]

    def test_shared_depth_and_external_data(self):
        for profile in ("light", "high"):
            weights = models.PROFILES[profile]
            for name in weights:
                data = b"second" if name == self.b.name else name.encode()
                self.enterContext(patch.dict(models.SOURCES, {name:(len(data),"https://example.invalid/"+name)}))
                self.enterContext(patch.dict(weights, {name:hashlib.sha256(data).hexdigest()}))
        self.stream.side_effect = [io.BytesIO(b"first"), io.BytesIO(b"second"), io.BytesIO(b"u2netp.onnx")]
        self.request()
        self.assertEqual(self.request(False,profile="light")["ready"],[False,True])
        self.assertEqual(self.request(profile="light")["ready"],[True,True])
        self.assertEqual(self.stream.call_count,3)
        names = list(models.PROFILES["high"])
        self.stream.side_effect = [io.BytesIO(n.encode()) for n in names]
        self.assertEqual(self.request(profile="high")["ready"], [True]*3)
        self.assertTrue((self.root / "da3-small/model.onnx_data").is_file())
        (self.root / "da3-small/model.onnx_data").write_bytes(b"invalid")
        self.assertEqual(self.request(False, profile="high")["ready"],[True, True, False])
        self.assertEqual(self.request(False)["ready"], [True,True])

    def test_cache_tokens(self):
        source = self.root.parent / "wall.jpg"
        source.write_bytes(b"wall")
        worker = models.worker
        keys = {p:worker["key"](source,p) for p in models.PROFILES}
        self.assertEqual(len(set(keys.values())),3)
        old = "balanced-v1:" + "".join(models.WEIGHTS.values()) + worker["digest"](source)
        self.assertEqual(keys["balanced"],hashlib.sha256(old.encode()).hexdigest())
        for profile, token in keys.items():
            dst = self.root / token
            dst.mkdir(parents=True)
            (dst / "front.png").touch()
            self.assertEqual(worker["lookup_info"](source,self.root,token),
                             {"token":token,"profile":profile,"manual":False})
        source.write_bytes(b"another")
        for token in [*keys.values(), "../", "", "foo"]:
            with self.assertRaises(ValueError):
                worker["lookup_info"](source,self.root,token)

    def test_no_writes_on_status(self):
        self.assertEqual(self.request(False)["ready"], [False, False])
        self.assertFalse(self.root.exists())
        self.stream.assert_not_called()

    def test_queue_and_skip(self):
        self.stream.side_effect = [io.BytesIO(b"first"), io.BytesIO(b"second")]
        self.assertEqual(self.request()["progress"], 1)
        self.assertEqual([ev["ready"] for ev in self.events], [[False, False], [True, False], [True, False], [True, True]])
        self.assertEqual(self.a.stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.request()["ready"], [True, True])
        self.assertEqual(self.stream.call_count, 2)

    def test_retry_partial(self):
        self.stream.side_effect = [io.BytesIO(b"first"), TimeoutError(), io.BytesIO(b"second")]
        self.assertEqual(self.request(expected=1)["error"], "network")
        self.assertEqual(self.request(False)["ready"], [True, False])
        self.assertEqual(self.request()["ready"], [True, True])
        self.assertEqual(self.stream.call_count, 3)

    def test_bad_hash_truncated_or_oversize_never_replace(self):
        self.root.mkdir()
        self.a.write_bytes(b"stale")
        self.b.write_bytes(b"second")
        for invalid in (b"wrong", b"fir", b"firstmore"):
            self.stream.return_value = io.BytesIO(invalid)
            self.assertEqual(self.request(expected=1)["error"], "integrity")
            self.assertEqual(self.a.read_bytes(), b"stale")
            self.assertEqual(self.request(False)["ready"], [False, True])
            self.assertFalse(list(self.root.glob(".layer-*")))

    def test_locked(self):
        self.root.mkdir()
        with (self.root / ".download.lock").open("a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertEqual(self.request(expected=1)["error"], "busy")
        self.stream.assert_not_called()

    def test_cancel(self):
        old = signal.signal(signal.SIGTERM, models.cancel)
        self.addCleanup(signal.signal, signal.SIGTERM, old)
        self.stream.side_effect = lambda *args, **kwargs: os.kill(os.getpid(), signal.SIGTERM)
        self.assertEqual(self.request(expected=143)["error"], "cancelled")
        self.assertFalse(self.a.exists())
        self.assertFalse(list(self.root.glob(".layer-*")))

    def test_redirect_tls(self):
        with self.assertRaises(models.Failure):
            models.SecureRedirect().redirect_request(None, None, 302, "", {}, "http://example.invalid")


if __name__ == "__main__":
    os.umask(0o077)
    unittest.main()
