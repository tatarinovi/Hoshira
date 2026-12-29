#!/usr/bin/env bash
# Four fresh shell loads, isolated from the real session and music service.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-restore.XXXXXXXX)
trap 'if [[ -n ${mock:-} ]]; then kill "$mock" 2>/dev/null || true; fi; rm -rf "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export PIPEWIRE_RUNTIME_DIR=$tmp/run QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS PIPEWIRE_REMOTE
mkdir -m700 "$XDG_RUNTIME_DIR" "$XDG_RUNTIME_DIR/hoshira-yandex-music"
cp -a ui "$tmp/"
sed -i 's/readonly property var players: playerModel.values.filter(p => !!p.trackTitle)/property var players: []/' "$tmp/ui/services/island/IslandMedia.qml"
cat >"$tmp/ui/test.qml" <<'QML'
import QtQuick
import Quickshell
import "services/island"
ShellRoot {
    QtObject {
        id: other
        property bool isPlaying: false
        property string trackTitle: "Other"
        property bool positionSupported: false
    }
    IslandMedia { id: media; active: true; players: [other] }
    Timer {
        interval: 50
        running: ["manual", "external"].includes(Quickshell.env("SCENARIO"))
        onTriggered: if (Quickshell.env("SCENARIO") === "manual") media.pinned = other; else other.isPlaying = true
    }
    Timer {
        interval: 650
        running: true
        onTriggered: {
            const scenario = Quickshell.env("SCENARIO");
            const expected = scenario !== "manual" && scenario !== "external";
            const y = media.yandex;
            if (y.connected && !y.viewOpen && y.selected === expected && media.dashboardIdle === !media.playing
                && (expected ? media.playing === (scenario === "playing") && media.player.trackTitle === "Demo" : media.player === other))
                console.log("RESTORE_PASS");
            Qt.quit();
        }
    }
}
QML
for scenario in playing paused manual external; do
    export SCENARIO=$scenario
    python3 - <<'PY' &
import os, socket, json, time
path = os.environ["XDG_RUNTIME_DIR"] + "/hoshira-yandex-music/omarchy-yandex-music.sock"
with socket.socket(socket.AF_UNIX) as server:
    server.bind(path)
    server.listen()
    with server.accept()[0] as client:
        assert json.loads(client.makefile("rb").readline()) == {"command":"status"}
        time.sleep(0.18)
        client.sendall(json.dumps(dict(authenticated=True, playing=os.environ["SCENARIO"]!="paused",title="Demo")).encode()+b"\n")
    server.settimeout(0.6)
    try:
        server.accept()
        raise AssertionError("duplicate startup request")
    except TimeoutError:
        pass
    os.unlink(path)
PY
    mock=$!
    for i in {1..100}; do if [[ -S $XDG_RUNTIME_DIR/hoshira-yandex-music/omarchy-yandex-music.sock ]]; then break; fi; sleep .03; done
    timeout 6 quickshell -p "$tmp/ui/test.qml" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
    grep -q RESTORE_PASS "$tmp/log" || { cat "$tmp/log"; exit 1; }
    wait "$mock"
    mock=
    echo "RESTORE_PASS $scenario"
done
