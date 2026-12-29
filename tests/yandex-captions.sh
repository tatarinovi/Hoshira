#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-captions.XXXXXXXX)
cleanup(){
    if [[ -n ${fixture:-} ]]; then kill "$fixture" 2>/dev/null || true; wait "$fixture" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/yandex-captions.qml "$tmp/ui/test.qml"
python3 - >"$tmp/port" 2>"$tmp/log" <<'PY' &
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith('/api/get?'):
            self.send_error(404)
            return
        assert self.path == '/api/search?track_name=Example&artist_name=Demo'
        self.send_response(200)
        self.end_headers()
        self.wfile.write(json.dumps([dict(trackName='Example',artistName='Demo',duration=100,syncedLyrics='[00:02]Secondary')]).encode())
server = HTTPServer(('127.0.0.1',0),Handler)
print(server.server_port,flush=True)
server.serve_forever()
PY
fixture=$!
for _ in {1..100}; do if [[ -s $tmp/port ]]; then break; fi; sleep .03; done
port=$(cat "$tmp/port")
[[ -n "$port" ]]
sed -i "s|https://lrclib.net/api/|http://127.0.0.1:$port/api/|g" "$tmp/ui/services/YandexLyrics.qml"
if grep -q 'https:' "$tmp/ui/services/YandexLyrics.qml"; then exit 1; fi
timeout 15 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/result"
grep -q CAPTIONS_PASS "$tmp/result"
[[ $(grep -c 'GET /api/' "$tmp/log") == 2 ]]
if grep -qE 'WARN|ERROR' "$tmp/result"; then exit 1; fi
