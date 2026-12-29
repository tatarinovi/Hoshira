#!/usr/bin/env bash
# Simulate mpv switching tracks before the ordinary two-second status poll.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-track.XXXXXXXX)
trap 'if [[ -n ${mock:-} ]]; then kill "$mock" 2>/dev/null || true; fi; rm -rf "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export PIPEWIRE_RUNTIME_DIR=$tmp/run QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS PIPEWIRE_REMOTE
mkdir -m700 "$XDG_RUNTIME_DIR" "$XDG_RUNTIME_DIR/hoshira-yandex-music"
cp -a ui "$tmp/"
cat >"$tmp/ui/test.qml" <<'QML'
import QtQuick
import Quickshell
import "services/island"
ShellRoot {
    IslandMedia { id: media; active: true }
    Timer {
        interval: 1100
        running: true
        onTriggered: {
            if (!media.yandex.viewOpen && media.playing && media.player.trackTitle === "Second")
                console.log("TRACK_CHANGE_PASS");
            Qt.quit();
        }
    }
}
QML
python3 - "${1:-mock}" <<'PY' &
import os, socket, json, time, select, sys
base = os.environ["XDG_RUNTIME_DIR"] + "/hoshira-yandex-music/omarchy-yandex-music"
if sys.argv[1] == "--mpv":
    # An isolated mpv plays two silent files through a null output. No user media or account.
    import subprocess, wave
    files = [os.path.join(os.environ["HOME"], t + ".wav") for t in ("First", "Second")]
    for path in files:
        with wave.open(path, "wb") as w:
            w.setparams((1, 2, 8000, 0, "NONE", ""))
            w.writeframes(bytes(6400 if path == files[0] else 32000))
    with subprocess.Popen(["mpv", "--no-config", "--load-scripts=no", "--ao=null", "--pause",
                           "--no-video", "--really-quiet", "--input-ipc-server=" + base + "-mpv.sock",
                           *files]) as player, socket.socket(socket.AF_UNIX) as monitor, socket.socket(socket.AF_UNIX) as server:
        try:
            monitor.settimeout(4)
            server.settimeout(4)
            for _ in range(150):
                if os.path.exists(base + "-mpv.sock"): break
                time.sleep(.01)
            monitor.connect(base + "-mpv.sock")
            stream = monitor.makefile("rb")
            def reply(title):
                with server.accept()[0] as client:
                    assert json.loads(client.makefile("rb").readline()) == {"command":"status"}
                    client.sendall(json.dumps(dict(authenticated=True, playing=True,title=title)).encode()+b"\n")
            server.bind(base + ".sock")
            server.listen()
            reply("First")
            time.sleep(.2)
            monitor.sendall(b'{"command":["set_property","pause",false]}\n')
            # Ignore a queued file-loaded for the initial, paused item.
            while True:
                event = json.loads(stream.readline())
                if event.get("event") == "end-file" and event.get("reason") == "eof":
                    break
            while json.loads(stream.readline()).get("event") != "file-loaded":
                pass
            start = time.monotonic()
            reply("Second")
            elapsed = time.monotonic() - start
            assert elapsed < .4, elapsed
            print("mpv file-loaded to status: %.3f s" % elapsed)
            time.sleep(.15)
        finally:
            player.terminate()
    sys.exit(0)
with socket.socket(socket.AF_UNIX) as server, socket.socket(socket.AF_UNIX) as mpv:
    for s, suffix in [(mpv,"-mpv.sock"),(server,".sock")]:
        s.bind(base + suffix)
        s.listen()
        s.settimeout(3)
    def answer(title):
        with server.accept()[0] as client:
            assert json.loads(client.makefile("rb").readline()) == {"command":"status"}
            client.sendall(json.dumps(dict(authenticated=True, playing=True,title=title)).encode()+b"\n")
    answer("First")
    with mpv.accept()[0] as events:
        events.sendall(b'{"event":"playback-restart"}\n')
        assert not select.select([server,events],[],[],0.1)[0]
        start=time.monotonic()
        events.sendall(b'{"event":"file-loaded"}\n')
        answer("Second")
        elapsed=time.monotonic()-start
        assert elapsed < .4, elapsed
        print("file-loaded to status: %.3f s" % elapsed)
        assert not select.select([server,events],[],[],0.5)[0]
PY
mock=$!
for i in {1..100}; do if [[ -S $XDG_RUNTIME_DIR/hoshira-yandex-music/omarchy-yandex-music.sock ]]; then break; fi; sleep .03; done
timeout 6 quickshell -p "$tmp/ui/test.qml" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
grep TRACK_CHANGE_PASS "$tmp/log" || { cat "$tmp/log"; exit 1; }
wait "$mock"
mock=
