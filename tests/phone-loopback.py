"""Real hoshira-connect and upstream yami-connect in a fresh Linux network namespace, no desktop."""
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time

if os.readlink("/proc/self/ns/net") == os.environ["HOST_NET_NS"] or socket.if_nameindex() != [(1, "lo")]:
    sys.exit("Requires an isolated network namespace with only loopback")
hoshira, restricted, stock = sys.argv[1:]
children = []
with tempfile.TemporaryDirectory() as tmp:
    def endpoint(env):
        home = Path(env["HOME"])
        return home / ("hoshira-connect.sock" if home.name == "pc" else "yami-connect.sock")

    def start(role, binary):
        home = Path(tmp, role)
        home.mkdir(mode=0o700)
        env = dict(HOME=str(home), XDG_RUNTIME_DIR=str(home), PATH="/nonexistent",
                   DBUS_SESSION_BUS_ADDRESS="unix:path=/nonexistent",
                   DBUS_SYSTEM_BUS_ADDRESS="unix:path=/nonexistent")
        env["HOSHIRA_CONNECT_LOOPBACK" if role == "pc" else "YAMI_CONNECT_LOOPBACK"] = "1"
        proc = subprocess.Popen([binary, "run"], env=env)
        children.append(proc)
        for _ in range(100):
            if endpoint(env).is_socket():
                return env
            time.sleep(.05)
        raise RuntimeError("No socket")

    def call(env, cmd, **args):
        with socket.socket(socket.AF_UNIX) as sock:
            sock.settimeout(4)
            sock.connect(str(endpoint(env)))
            sock.sendall((json.dumps(dict(cmd=cmd, **args))+"\n").encode())
            return json.loads(sock.makefile().readline())

    def wait(env, predicate):
        for _ in range(100):
            for d in call(env, 'state')['state']['devices']:
                if predicate(d):
                    return d
            time.sleep(.05)
        raise RuntimeError("No matching device")

    def action(**args):
        return subprocess.run([hoshira, "__phone", "action"], env=a, timeout=6,
                              input=(json.dumps(args)+"\n").encode()).returncode

    try:
        a, b = start("pc", restricted), start("peer", stock)
        for sender in [a,b]:
            assert call(sender, "connect", addr="127.0.0.1")["ok"]
        pc = wait(b, lambda d:d["online"])
        assert call(b, "pair", dev=pc["id"])["ok"]
        incoming = wait(a, lambda d:d["pairing"]=="incoming")
        code, dev = incoming["code"], incoming["id"]
        assert code and code == wait(b, lambda d:d["pairing"]=="asked")["code"]
        for cmd in ["accept","pair","clip","send","text","browse"]:
            assert not call(a, cmd, dev=dev)["ok"]
        assert action(cmd="hoshira-confirm", dev=dev, code="wrong") != 0
        assert action(cmd="hoshira-confirm", dev=dev, code=code) == 0
        wait(b, lambda d:d["paired"])
        home = Path(a["HOME"])
        assert not (home / "yami-connect.sock").exists()
        assert not (home / ".local/share/yami/connect").exists()
        assert (home / ".local/share/hoshira/connect/devices.json").is_file()
        # Pairing and config reload must never grant sensitive plugins.
        assert call(a, "reload")["ok"]
        wait(a, lambda d:d["paired"] and d["online"])
        for cmd in ["clip", "send", "text", "browse", "media", "notes-clear"]:
            reply = call(a, cmd, dev=dev)
            assert not reply["ok"] and "restricted" in reply["error"], cmd
        assert action(cmd="poke",dev=dev)==0
        with subprocess.Popen([hoshira,"__phone","watch"],env=a,stdout=subprocess.PIPE) as p:
            try:
                snap = json.loads(p.stdout.readline())
                assert snap["restricted"] and snap["devices"][0]["paired"]
                def usage():
                    return sum(map(int, Path(f"/proc/{p.pid}/stat").read_text().split()[13:15]))
                ticks=usage()
                time.sleep(2)
                print("Phone watcher idle CPU ticks over 2 s:", usage()-ticks)
                print(next(x for x in Path(f"/proc/{p.pid}/smaps_rollup").read_text().splitlines() if x.startswith("Pss:")))
                assert action(cmd="unpair",dev=dev)==0
                wait(a, lambda d:not d["paired"])
                print("PHONE_LOOPBACK_PASS")
            finally:
                p.terminate()
    finally:
        for proc in children:
            proc.terminate()
            proc.wait(timeout=4)
