"""Black-box paste tests. Both compositor sockets are private test doubles."""
import json
import os
from pathlib import Path
import select
import socket
import struct
import subprocess
import tempfile
import time
import unittest

BIN = Path(os.environ.get("CARGO_TARGET_DIR", "target")) / "debug/hoshira"
DISPLAY, REGISTRY, DISCOVER, DEVICE, INITIAL = 1, 2, 3, 6, 7
OFFER = 0xff000001
CTRL_V = ((29, 1), (47, 1), (47, 0), (29, 0))


def frame(obj, op, *args):
    data = b""
    for arg in args:
        if isinstance(arg, str):
            value = arg.encode() + b"\0"
            data += struct.pack("=I", len(value)) + value + bytes(-len(value) % 4)
        else:
            data += struct.pack("=I", arg)
    return struct.pack("=II", obj, (len(data) + 8) << 16 | op) + data


def receive(conn):
    header = conn.recv(8, socket.MSG_WAITALL)
    obj, code = struct.unpack("=II", header)
    length = (code >> 16) - 8
    return obj, code & 0xffff, conn.recv(length, socket.MSG_WAITALL) if length else b""


class ClipboardCase(unittest.TestCase):
    umbriel = False

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)

        def listen(name):
            server = socket.socket(socket.AF_UNIX)
            self.addCleanup(server.close)
            server.settimeout(3)
            server.bind(str(Path(tmp.name) / name))
            server.listen()
            return server

        wl = listen("wayland")
        self.focus = listen("umbriel" if self.umbriel else "niri")
        env = dict(HOME=tmp.name, XDG_RUNTIME_DIR=tmp.name,
                   WAYLAND_DISPLAY=wl.getsockname(), NIRI_SOCKET=self.focus.getsockname())
        if self.umbriel:
            env.update(XDG_CURRENT_DESKTOP="Umbriel", UMBRIEL_SOCKET=self.focus.getsockname())
        self.worker = subprocess.Popen(
            [os.environ.get("HOSHIRA_TEST_BIN", BIN), "clipboard", "watch"],
            env=env,
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, bufsize=0)
        self.addCleanup(self.worker.__exit__, None, None, None)
        self.addCleanup(self.worker.kill)
        self.conn = wl.accept()[0]
        self.addCleanup(self.conn.close)
        self.conn.settimeout(3)
        for _ in range(2):
            receive(self.conn)
        for name, interface in enumerate(("wl_seat", "ext_data_control_manager_v1",
                                          "zwp_virtual_keyboard_manager_v1"), 1):
            self.conn.sendall(frame(REGISTRY, 0, name, interface, 1))
        self.conn.sendall(frame(DISCOVER, 0, 0))
        for _ in range(4):
            receive(self.conn)
        self.conn.sendall(frame(INITIAL, 0, 0))
        self.assertEqual(self.reply()["rows"], [])

        # Seed history with one synthetic text offer, never the system clipboard.
        self.conn.sendall(frame(DEVICE, 0, OFFER) + frame(OFFER, 0, "text/plain")
                          + frame(DEVICE, 1, OFFER))
        _, fds, _, _ = socket.recv_fds(self.conn, 8, 1, socket.MSG_WAITALL)
        with os.fdopen(fds[0], "wb") as stream:
            stream.write(b"fixture")
        self.conn.recv(len(frame(OFFER, 0, "text/plain")) - 8, socket.MSG_WAITALL)
        receive(self.conn)
        self.entry = self.reply()["rows"][0]["id"]
        self.source = self.copy()

    def reply(self):
        self.assertTrue(select.select([self.worker.stdout], [], [], 3)[0], "worker timeout")
        return json.loads(self.worker.stdout.readline())

    def send(self, **cmd):
        self.worker.stdin.write(json.dumps(cmd).encode() + b"\n")

    def copy(self, supersede=False):
        self.send(op="copy", id=self.entry)
        reply = self.reply()
        if supersede and reply.get("paste_skipped"):
            reply = self.reply()
        source = reply["paste_source"]
        while receive(self.conn)[:2] != (DEVICE, 0):
            pass
        return source

    def request(self, window="42", source=None):
        self.send(op="paste", source=source or self.source, window=window)

    def sync(self, window="42"):
        self.request(window)
        obj, op, args = receive(self.conn)
        self.assertEqual((obj, op), (DISPLAY, 0))
        return frame(struct.unpack("=I", args)[0], 0, 0)


class Paste(ClipboardCase):
    def outcome(self, windows=(42,), during=None, keys=(), app="test"):
        # Drive IPC replies in order. Count key events, even for aborted requests.
        observed = []
        calls = 0
        while True:
            ready = select.select([self.focus, self.conn, self.worker.stdout], [], [], 3)[0]
            self.assertTrue(ready, "no paste outcome")
            if self.focus in ready:
                with self.focus.accept()[0] as ipc:
                    ipc.settimeout(3)
                    with ipc.makefile("rb") as stream:
                        self.assertEqual(json.loads(stream.readline()), "FocusedWindow")
                    window = windows[min(calls, len(windows) - 1)]
                    calls += 1
                    if during:
                        during(calls)
                    reply = {"Ok": {"FocusedWindow": {"id": window, "app_id": app}}}
                    ipc.sendall(json.dumps(reply).encode() + b"\n")
            if self.conn in ready:
                obj, op, args = receive(self.conn)
                if op == 1 and len(args) == 12:
                    observed.append(struct.unpack("=III", args)[1:])
                if op == 3 and keys:
                    break
            elif self.worker.stdout in ready:
                self.assertTrue(self.reply()["paste_skipped"])
                break
            self.assertLessEqual(len(observed), len(keys), "unexpected virtual key")
        self.assertEqual(observed, list(keys))

    def test_once_and_replay(self):
        callback = self.sync()
        self.request()
        self.assertTrue(self.reply()["paste_skipped"])
        self.conn.sendall(callback)
        self.outcome(keys=CTRL_V)
        self.request()
        self.assertTrue(self.reply()["paste_skipped"])

    def test_wrong_focus(self):
        self.conn.sendall(self.sync())
        self.outcome((99,))
        self.request()
        self.assertTrue(self.reply()["paste_skipped"])

    def test_focus_changes_during_setup(self):
        self.conn.sendall(self.sync())
        self.outcome((42, 99))

    def test_cancel_before_sync(self):
        self.conn.sendall(frame(self.source, 1) + self.sync())
        self.outcome()

    def test_cancel_in_same_read_after_sync(self):
        self.conn.sendall(self.sync() + frame(self.source, 1))
        self.outcome()

    def test_selection_cleared_after_sync(self):
        self.conn.sendall(self.sync() + frame(DEVICE, 1, 0))
        self.outcome()

    def test_cancel_during_focus_check(self):
        self.conn.sendall(self.sync())
        self.outcome(during=lambda n: self.conn.sendall(frame(self.source, 1)) if n == 1 else None)

    def test_replaced_selection(self):
        self.conn.sendall(self.sync() + frame(DEVICE, 0, OFFER)
                          + frame(OFFER, 0, "text/html") + frame(DEVICE, 1, OFFER))
        self.outcome()

    def test_later_private_selection_is_not_our_echo(self):
        self.conn.sendall(self.sync() + frame(DEVICE, 0, OFFER)
                          + frame(OFFER, 0, "application/x-hoshira-selection")
                          + frame(DEVICE, 1, OFFER))
        self.outcome()

    def test_replay_echo_and_primary_are_not_replacements(self):
        self.conn.sendall(frame(DEVICE, 0, OFFER)
                          + frame(OFFER, 0, "application/x-hoshira-selection")
                          + frame(DEVICE, 1, OFFER) + frame(DEVICE, 3, 0) + self.sync())
        self.outcome(app="kitty", keys=((29, 1), (42, 1), (47, 1), (47, 0), (42, 0), (29, 0)))

    def test_cancel_during_final_check(self):
        self.conn.sendall(self.sync())
        self.outcome(during=lambda n: self.conn.sendall(frame(self.source, 1)) if n == 2 else None)

    def test_elapsed_during_final_check(self):
        self.conn.sendall(self.sync())
        self.outcome(during=lambda n: time.sleep(0.5) if n == 2 else None)

    def test_elapsed_during_initial_check(self):
        self.conn.sendall(self.sync())
        self.outcome(during=lambda n: time.sleep(0.5) if n == 1 else None)

    def test_invalid_target_cannot_be_retried(self):
        self.request(window="")
        self.assertTrue(self.reply()["paste_skipped"])
        self.request()
        self.assertTrue(self.reply()["paste_skipped"])

    def test_expired_before_request(self):
        time.sleep(0.5)
        self.request()
        self.assertTrue(self.reply()["paste_skipped"])

    def test_expired_waiting_for_callback(self):
        callback = self.sync()
        self.assertTrue(self.reply()["paste_skipped"])
        self.conn.sendall(callback)
        self.request()
        self.assertTrue(self.reply()["paste_skipped"])

    def test_new_copy_supersedes_pending(self):
        callback = self.sync()
        new = self.copy(supersede=True)
        self.conn.sendall(callback)
        self.request(source=self.source)
        self.assertTrue(self.reply()["paste_skipped"])
        self.source = new
        self.conn.sendall(self.sync())
        self.outcome(keys=CTRL_V)


class Umbriel(ClipboardCase):
    umbriel = True

    def snapshot(self, window="A:F", app="test", overview=False, overlay=False,
                 incomplete=False):
        with self.focus.accept()[0] as ipc:
            ipc.settimeout(3)
            with ipc.makefile("rb") as stream:
                request = json.loads(stream.readline())
            self.assertEqual(request["cmd"], "subscribe")
            self.assertCountEqual(request["events"], ["windows", "workspaces", "overview", "layers"])
            state = dict(windows=[dict(id=window, app_id=app, active=True, workspace="test")],
                         workspaces=[dict(id="test", active=True, focused=True, index=1, output="X")],
                         overview=dict(open=overview), layers=[dict(focused=overlay)])
            if incomplete:
                del state["layers"]
            ipc.sendall(b"".join(json.dumps(dict(event=k, data=v)).encode() + b"\n"
                                 for k, v in state.items()))

    def shortcut(self, app, mask):
        self.conn.sendall(self.sync("umbriel:A:F"))
        self.snapshot(app=app)
        self.snapshot(app=app)
        events = []
        while True:
            _, op, args = receive(self.conn)
            if op == 1:
                events.append(("key", *struct.unpack("=III", args)[1:]))
            if op == 2:
                events.append(("mods", *struct.unpack("=IIII", args)))
            if op == 3:
                break
        self.assertEqual(events, [("mods", mask, 0, 0, 0), ("key", 47, 1),
                                  ("key", 47, 0), ("mods", 0, 0, 0, 0)])

    def test_editor(self):
        self.shortcut("org.gnome.TextEditor", 4)

    def test_terminal(self):
        self.shortcut("kitty", 5)

    def reject(self, **change):
        self.conn.sendall(self.sync("umbriel:A:F"))
        self.snapshot()
        self.snapshot(**change)
        self.assertTrue(self.reply()["paste_skipped"])
        while select.select([self.conn], [], [], 0)[0]:
            self.assertNotIn(receive(self.conn)[1], (1, 2))

    def test_same_app_different_window(self):
        self.reject(window="B:1")

    def test_overview(self):
        self.reject(overview=True)

    def test_overlay(self):
        self.reject(overlay=True)

    def test_lost_ipc(self):
        self.reject(incomplete=True)

    def test_stale_niri_target(self):
        self.request(window="42")
        self.assertTrue(self.reply()["paste_skipped"])


if __name__ == "__main__":
    unittest.main()
