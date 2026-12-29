#!/usr/bin/env bash
# Synthetic metadata and an isolated socket. Never use the session's player.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-music.XXXXXXXX)
cleanup(){
    if [[ -n ${mock:-} ]]; then kill "$mock" 2>/dev/null || true; wait "$mock" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR" "$XDG_RUNTIME_DIR/hoshira-yandex-music"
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
PATH="$tmp/bin:$PATH" HOSHIRA_TEST_MISSING=1 check YANDEX_MISSING_PASS
test -f "$tmp/start-requested"
python3 - <<'PY' &
import json, os, socket
server = socket.socket(socket.AF_UNIX)
server.bind(os.environ["XDG_RUNTIME_DIR"] + "/hoshira-yandex-music/omarchy-yandex-music.sock")
server.listen()
def art(name):
    return "file://" + os.environ["HOME"] + "/ui/assets/music/" + name + ".webp"

covers = ["pins", "discover", "mix", "likes", "wave"]
queue = [dict(title=name, artist="Северный берег", duration=186 + i * 9, index=i, artUrl=art(covers[i]))
         for i, name in enumerate(["Закат", "Туман", "Вдоль берега", "Север", "Апрель"])]
artist_row = dict(id="12", name="Северный берег", artUrl=art("likes"), entityType="artist")
album_row = dict(id="272", title="Летние ночи", artist=artist_row["name"], year="2025", artUrl=art("mix"), entityType="album")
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
                             artists=[dict(name="Первый", id="11", artUrl=art("pins")), artist_row], **queue[0])
        elif command == "auth":
            state.update(authCode="DEMO", authPending=True)
        elif command == "test_single_artist":
            state.update(artists=[state["artists"][0]])
        elif command == "test_loss":
            state.update(playing=False, stopped=True, artUrl="", error="mpv: нет потока", queueIndex=1301, queueRevision=2,
                         queueTracks=[dict(title="Test", index=i) for i in range(1500)])
            continue
        elif command == "pause":
            if state.get("stopped"):
                state.update(stopped=False, error="")
            state["playing"] = not state["playing"]
        elif command == "lyrics":
            if len(state.get("queueTracks",[])) > len(queue):
                reply = dict(lines=[],available=False)
            elif loading:
                reply = dict(loading=True)
            else:
                reply = dict(synced=timed, lines=[dict(text=f"Строка {i}", time=42+i/3 if timed else None)
                                                  for i in range(40)], available=True)
                timed = False
            loading = False
        elif command == "setting":
            key = msg["key"]
            assert key in ["audioQuality", "showBarLyrics", "restoreQueue", "restorePosition", "restoreVolume"]
            state.setdefault("preferences", {})[key] = msg["value"] if key == "audioQuality" else msg["value"] == "true"
        elif command == "wave":
            state["waveActive"] = True
        elif command == "catalog_artist":
            artist = msg["artistId"]
            assert artist in ["11", "12"]
            state.setdefault("catalog", {})["entity"] = dict(type="artist", id=artist, name=artist_row["name"],
                tracks=queue, albums=[album_row], artUrl=art("likes"),
                singles=[dict(id="273", title="Тишина", year="2026", artUrl=art("pins"))])
        elif command == "catalog_album":
            album = msg["albumId"]
            assert album in ["271", "272"]
            state.setdefault("catalog", {})["entity"] = dict(type="album", id=album, artist=artist_row["name"],
                trackCount=len(queue), title="Лесной закат" if album == "271" else "Летние ночи",
                year="2025", genre="Электроника", tracks=queue, artUrl=art("mix"))
        elif command == "likes":
            state.update(libraryTracks=queue, libraryTotal=len(queue), libraryBrowseKind="likes", libraryBrowseArg="")
        elif command == "library_home":
            state["playlists"] = [dict(title=title, kind=str(i+1), count=len(queue), artUrl=art(covers[i]))
                                  for i, title in enumerate(["Вечерний город", "Путешествие", "Для работы", "Солнечное утро"])]
        elif command == "playlist":
            row = state["playlists"][int(msg["kind"]) - 1]
            state.update(libraryTracks=queue, libraryTotal=len(queue), libraryBrowseName=row["title"],
                         libraryBrowseKind="playlist", libraryBrowseArg=msg["kind"],
                         libraryArtUrl=row["artUrl"], libraryDuration=sum(x["duration"] for x in queue))
        elif command == "feature_open":
            payload = msg["payload"]
            view = payload["view"]
            if view == "pins":
                rows = [dict(id="12", entityType="artist", title=artist_row["name"], subtitle="Исполнитель", artUrl=art("likes"),
                             trailing=dict(op="unpin", type="artist", args=["12"], title="Открепить")),
                        dict(id="272", entityType="album", title=album_row["title"], subtitle="Альбом", artUrl=art("mix"))]
            elif view == "overview":
                rows = [dict(title=title, entityType="action", action=dict(view=key))
                        for title, key in [("Чарт", "chart"), ("Новые релизы", "releases"), ("Жанры", "genres")]]
            elif view == "streams":
                rows = [dict(title="Фокус", entityType="action", action=dict(op="stream", station="generative:focus"))]
            else:
                assert view == "podcasts"
                rows = [dict(id="271", title="За горами", subtitle="Наука и природа", artUrl=art("wave"),
                             entityType="track" if payload["episodes"] else "album")]
            state["features"] = dict(view=view, identity=json.dumps(payload, sort_keys=True),
                                     revision=state.get("features", {}).get("revision", 0) + 1, rows=rows)
        elif command == "catalog_search":
            query = msg["query"]
            track = dict(title=query, artist=artist_row["name"], index=0, duration=120, artUrl=art("pins"), entityType="track")
            state.setdefault("catalog", {})["search"] = dict(query=query, filter=msg["type"], sections=dict(
                tracks=dict(items=[track]), artists=dict(items=[artist_row]), albums=dict(items=[album_row])))
        elif command == "play_catalog_track":
            assert msg["source"] == "search" and msg["index"] == 0
            state.update(title="Горы", trackId=123, albumId=456)
        conn.sendall(json.dumps(reply).encode()+b"\n")
PY
mock=$!
for i in {1..100}; do if [[ -e "$tmp/ready" ]]; then break; fi; sleep .03; done
test -e "$tmp/ready"
check YANDEX_UI_PASS
