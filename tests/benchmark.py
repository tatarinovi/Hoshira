#!/usr/bin/env python3
"""Measure a disposable release Core via its public IPC, without a desktop session."""
import argparse
import json
import math
import os
from pathlib import Path
import platform
import select
import socket
import statistics
import sys
import subprocess
import tempfile
import time

FRAME_LIMIT = 8 * 1024 * 1024


def receive(reader):
    line = reader.readline(FRAME_LIMIT + 1)
    if not line.endswith(b"\n") or len(line) > FRAME_LIMIT:
        raise RuntimeError("Неполный или слишком большой ответ IPC")
    reply = json.loads(line)
    if reply.get("v") != 1 or reply.get("ok") is not True:
        raise RuntimeError(f"Ошибка IPC: {reply}")
    return reply


def send(sock, **message):
    sock.sendall(json.dumps({"v": 1, **message}).encode() + b"\n")


def connect(path):
    sock = socket.socket(socket.AF_UNIX)
    sock.settimeout(3)
    try:
        sock.connect(str(path))
        return sock
    except BaseException:
        sock.close()
        raise


def request(sock, reader, **message):
    send(sock, **message)
    return receive(reader)


def stats(samples):
    ordered = sorted(samples)
    return {
        "count": len(ordered),
        "p50_ms": round(statistics.median(ordered), 3),
        "p95_ms": round(ordered[math.ceil(len(ordered) * 0.95) - 1], 3),
        "max_ms": round(ordered[-1], 3),
    }


def elapsed_ms(start):
    return (time.perf_counter() - start) * 1000


def cpu_ticks(pid):
    # comm can contain spaces and parentheses; fields after its last ')' are stable.
    fields = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
    return int(fields[11]) + int(fields[12])


def memory(pid):
    fields = {}
    for line in Path(f"/proc/{pid}/smaps_rollup").read_text().splitlines():
        key, sep, value = line.partition(":")
        if sep and key in ("Rss", "Pss"):
            fields[key.lower() + "_kib"] = int(value.split()[0])
    if len(fields) != 2:
        raise RuntimeError("Не удалось получить RSS/PSS")
    return fields


def idle(pid, seconds):
    ticks = cpu_ticks(pid)
    start = time.monotonic()
    time.sleep(seconds)
    duration = time.monotonic() - start
    return {
        "seconds": round(duration, 3),
        "cpu_percent_one_core": round(
            100 * (cpu_ticks(pid) - ticks) / os.sysconf("SC_CLK_TCK") / duration, 3
        ),
        **memory(pid),
    }


def reconnects(path, pid, count=300):
    """Exercise repeated UI lifetimes with one independent diagnostics client."""
    proc = Path(f"/proc/{pid}")
    with connect(path) as control, control.makefile("rb") as reader:
        def settled(baseline=None):
            # A client closing its fd and the Core releasing its stream run
            # on different threads. Wait for both, not an arbitrary sleep.
            deadline = time.monotonic() + 3
            while True:
                watchers = request(control, reader, op="doctor")["core"]["watchers"]
                fds = len(list((proc / "fd").iterdir()))
                threads = len(list((proc / "task").iterdir()))
                if not watchers and (baseline is None or (
                        fds <= baseline["fds"] and threads <= baseline["threads"])):
                    return {"watchers": watchers, "fds": fds, "threads": threads, **memory(pid)}
                if time.monotonic() >= deadline:
                    raise RuntimeError(f"После отключения UI осталось {watchers} подписок, "
                                       f"{fds} дескрипторов и {threads} потоков, база {baseline}")
                time.sleep(.02)

        before = settled()
        for _ in range(count):
            with connect(path) as sock, sock.makefile("rb") as events:
                snapshot = request(sock, events, op="watch", desktop=True,
                                   launcher=True, notifications=True, progress=True)
                if snapshot.get("event") != "snapshot":
                    raise RuntimeError("Подписка UI без начального снимка")
        after = settled(before)
        return {"cycles": count, "before": before, "after": after}


def benchmark(binary, seconds, count, writes):
    with tempfile.TemporaryDirectory(prefix="hoshira-perf-") as directory:
        root = Path(directory)
        runtime = root / "run"
        runtime.mkdir(mode=0o700)
        env = os.environ.copy()
        for key in ("NIRI_SOCKET", "UMBRIEL_SOCKET", "XDG_CURRENT_DESKTOP", "XDG_SESSION_DESKTOP",
                    "NIRI_CONFIG", "UMBRIEL_CONFIG", "WAYLAND_DISPLAY", "WAYLAND_SOCKET", "DISPLAY",
                    "DBUS_SESSION_BUS_ADDRESS", "DBUS_SYSTEM_BUS_ADDRESS"):
            env.pop(key, None)
        env.update({
            "HOME": str(root), "XDG_RUNTIME_DIR": str(runtime),
            "XDG_CONFIG_HOME": str(root / "config"), "XDG_STATE_HOME": str(root / "state"),
            "XDG_CACHE_HOME": str(root / "cache"), "XDG_DATA_HOME": str(root / "data"),
        })
        path = runtime / "hoshira.sock"
        log = root / "core.log"
        with log.open("wb") as stream:
            start = time.perf_counter()
            child = subprocess.Popen([str(binary), "core"], env=env, stdin=subprocess.DEVNULL,
                                     stdout=stream, stderr=subprocess.STDOUT)
            try:
                deadline = start + 10
                while True:
                    if child.poll() is not None:
                        raise RuntimeError(f"Core завершился с кодом {child.returncode}")
                    try:
                        with connect(path) as sock, sock.makefile("rb") as reader:
                            request(sock, reader, op="get")
                        startup_ms = round(elapsed_ms(start), 3)
                        break
                    except (FileNotFoundError, ConnectionRefusedError):
                        if time.perf_counter() >= deadline:
                            raise RuntimeError("Core не запустился за 10 секунд")
                        time.sleep(0.01)

                # Let the background sampler finish at least one full interval.
                time.sleep(3)
                idle_result = idle(child.pid, seconds)
                with connect(path) as sock, sock.makefile("rb") as reader:
                    for _ in range(10):
                        request(sock, reader, op="get")
                    reads = []
                    for _ in range(count):
                        start = time.perf_counter()
                        request(sock, reader, op="get")
                        reads.append(elapsed_ms(start))

                    with connect(path) as watcher, watcher.makefile("rb") as events:
                        snapshot = request(watcher, events, op="watch")
                        if snapshot.get("event") != "snapshot":
                            raise RuntimeError("Не получен начальный снимок подписки")
                        # An idle Core with no desktop or active clients must not
                        # send a polling stream to a settings-only subscriber.
                        if select.select([watcher], [], [], 1)[0]:
                            raise RuntimeError("Лишнее событие или разрыв в простое")
                        value = snapshot["config"]["show_seconds"]
                        mutations = []
                        for _ in range(writes):
                            value = not value
                            start = time.perf_counter()
                            reply = request(sock, reader, op="set", key="show_seconds", value=value)
                            event = receive(events)
                            mutations.append(elapsed_ms(start))
                            if (reply.get("changed") is not True or event.get("event") != "changed"
                                    or event["config"]["show_seconds"] != value):
                                raise RuntimeError("Изменение не подтверждено подписчиком")
                return {
                    "schema": 1, "commit": os.environ.get("GITHUB_SHA"),
                    "runner": {"architecture": platform.machine(), "kernel": platform.release(),
                               "logical_cpus_available": len(os.sched_getaffinity(0))},
                    "startup_ms": startup_ms, "idle": idle_result,
                    "ipc_get": stats(reads), "ipc_set_and_watch": stats(mutations),
                    "after_ipc": memory(child.pid),
                    "reconnects": reconnects(path, child.pid),
                }
            except BaseException:
                # The disposable core log has no user's settings or credentials.
                print(log.read_text(errors="replace")[-4000:], file=sys.stderr)
                raise
            finally:
                child.terminate()
                try:
                    child.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    child.kill()
                    child.wait()


def summary(result):
    print("## Hoshira Core — performance")
    print()
    print("| Метрика | Значение |")
    print("|---|---:|")
    print(f"| Старт Core | {result['startup_ms']} мс |")
    print(f"| Idle CPU (одно ядро) | {result['idle']['cpu_percent_one_core']} % |")
    print(f"| Idle RSS | {result['idle']['rss_kib']} КиБ |")
    print(f"| Idle PSS | {result['idle']['pss_kib']} КиБ |")
    if "reconnects" in result:
        row = result["reconnects"]
        print(f"| После {row['cycles']} подключений, до → после | "
              f"FD {row['before']['fds']} → {row['after']['fds']}, "
              f"потоки {row['before']['threads']} → {row['after']['threads']}, "
              f"подписок осталось {row['after']['watchers']} |")
    for key, name in (("ipc_get", "IPC get"), ("ipc_set_and_watch", "IPC set + watch")):
        row = result[key]
        print(f"| {name} p50 / p95 / max ({row['count']} запросов) | "
              f"{row['p50_ms']} / {row['p95_ms']} / {row['max_ms']} мс |")
    print()
    print("Замер на общем CI runner: значения информационные, без порогов регресса. "
          "GPU, QML и энергопотребление не измеряются.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", type=Path, default=Path("target/release/hoshira"))
    parser.add_argument("--output", type=Path, default=Path("performance-results/core.json"))
    parser.add_argument("--idle-seconds", type=float, default=10)
    parser.add_argument("--requests", type=int, default=250)
    parser.add_argument("--writes", type=int, default=40)
    parser.add_argument("--summary", type=Path)
    args = parser.parse_args()
    if args.summary:
        summary(json.loads(args.summary.read_text()))
        return
    if not (1 <= args.idle_seconds <= 60 and 1 <= args.requests <= 10000 and 1 <= args.writes <= 1000):
        parser.error("Недопустимый размер замера")
    result = benchmark(args.binary.resolve(strict=True), args.idle_seconds, args.requests, args.writes)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n")
    summary(result)


if __name__ == "__main__":
    main()
