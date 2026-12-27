#!/usr/bin/env bash
# Synthetic metadata and an isolated socket. Never use the session's player.
set -euo pipefail
tmp=$(mktemp -d /tmp/sorae-music.XXXXXXXX)
cleanup(){
    if [[ -n ${mock:-} ]]; then kill "$mock" 2>/dev/null || true; wait "$mock" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR" "$XDG_RUNTIME_DIR/sorae-yandex-music"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/yandex-ui.qml "$tmp/ui/test.qml"
sed -i '/id: root$/a property alias testMenu: sourceMenu' "$tmp/ui/modules/island/MusicCard.qml"
check(){
    timeout 46 quickshell -p "$tmp/ui/test.qml" > "$tmp/test.log" 2>&1 || { cat "$tmp/test.log"; return 1; }
    cat "$tmp/test.log"
    grep -q "$1" "$tmp/test.log"
    ! grep -E 'ERROR|WARN scene|TypeError|Binding loop' "$tmp/test.log"
}
mkdir "$tmp/bin"
cat > "$tmp/bin/systemctl" <<'MOCK'
#!/bin/sh
test "$*" = "--user start yandex-music.service" && touch "$HOME/start-requested"
exit 1
MOCK
chmod +x "$tmp/bin/systemctl"
PATH="$tmp/bin:$PATH" SORAE_TEST_MISSING=1 check YANDEX_MISSING_PASS
test -f "$tmp/start-requested"
python3 - <<'PY' &
import json, os, socket
server = socket.socket(socket.AF_UNIX)
server.bind(os.environ["XDG_RUNTIME_DIR"] + "/sorae-yandex-music/omarchy-yandex-music.sock")
server.listen()
queue = [dict(title=name, artist="Example", duration=186, index=i)
         for i, name in enumerate(["Закат", "Туман"])]
state = dict(authenticated=False, playing=False)
loading = True
timed = True
with open(os.environ["HOME"] + "/ready", "w"):
    pass
while True:
    conn, _ = server.accept()
    with conn:
        msg = json.loads(conn.makefile("rb").readline())
        command = msg["command"]
        reply = {}
        if command in ("details","status"):
            reply = dict(state)
            if state.get("authCode"):
                state = dict(authenticated=True, playing=False, queueTracks=queue, queueIndex=1, queueSourceKind="playlist", queueSourceName="Вечерний город",
                             position=46, trackId="314", albumId="271", album="Лесной закат", artistId="11",
                             artists=[dict(name="Первый", id="11"),dict(name="Второй", id="12")], **queue[0])
        elif command == "auth":
            state.update(authCode="DEMO", authPending=True)
        elif command == "test_loss":
            state.update(playing=False, stopped=True, error="mpv: нет потока", queueIndex=1301, queueRevision=2,
                         queueTracks=[dict(title="Test", index=i) for i in range(1500)])
            continue
        elif command == "pause":
            if state.get("stopped"):
                state.update(stopped=False, error="")
            state["playing"] = not state["playing"]
        elif command == "lyrics":
            if len(state.get("queueTracks",[])) > 2:
                reply = dict(lines=[],available=False)
            elif loading:
                reply = dict(loading=True)
            else:
                reply = dict(synced=timed, lines=[dict(text=f"Строка {i}", time=42+i/3 if timed else None)
                                                  for i in range(40)], available=True)
                timed = False
            loading = False
        elif command == "setting":
            assert msg["key"] == "showBarLyrics"
            state.update(preferences={"showBarLyrics": msg["value"] == "true"})
        elif command == "wave":
            state["waveActive"] = True
        elif command == "catalog_artist":
            artist = msg["artistId"]
            assert artist in ["11", "12"]
            state["catalog"] = dict(entity=dict(type="artist",id=artist,name="Второй",tracks=queue,
                albums=[dict(id="272",title="Летние ночи",year="2025")],
                singles=[dict(id="273",title="Тишина",year="2026")]))
        elif command == "catalog_album":
            album = msg["albumId"]
            assert album in ["271","272"]
            state["catalog"] = dict(entity=dict(type="album",id=album,artist="Второй",trackCount=2,
                title="Лесной закат" if album == "271" else "Летние ночи",year="2025",genre="Электроника",tracks=queue,
                artUrl="file://" + os.environ["HOME"] + "/ui/assets/music/mix.webp"))
        elif command == "likes":
            state.update(libraryTracks=queue[:1])
        elif command == "catalog_search":
            query = msg["query"]
            state["catalog"] = dict(search=dict(query=query, sections=dict(tracks=dict(
                items=[dict(title=query, artist="Demo", index=0, duration=120)]))))
        elif command == "play_catalog_track":
            assert msg["source"] == "search" and msg["index"] == 0
            state.update(title="Горы", trackId=123, albumId=456)
        conn.sendall(json.dumps(reply).encode()+b"\n")
PY
mock=$!
for i in {1..100}; do if [[ -e "$tmp/ready" ]]; then break; fi; sleep .03; done
test -e "$tmp/ready"
check YANDEX_UI_PASS
