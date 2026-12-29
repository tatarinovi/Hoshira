#!/usr/bin/env bash
# Private Qt session and a local forecast fixture. Never resolve a real city.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-island.XXXXXXXX)
cleanup() {
    if [[ -n ${fixture:-} ]]; then
        kill "$fixture" 2>/dev/null || true
        wait "$fixture" || true
    fi
    rm -rf -- "$home"
}
trap cleanup EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$home/"
cp tests/island-tools.qml "$home/ui/test.qml"
python3 - >"$home/port" 2>"$home/requests" <<'PY' &
from http.server import BaseHTTPRequestHandler, HTTPServer
import json
class Handler(BaseHTTPRequestHandler):
    sent = False
    def do_GET(self):
        if self.path.startswith('/v1/search?'):
            result = {} if "Unknown" in self.path else {"results":[{"latitude":54.2,"longitude":37.6,"name":"Петропавловск-Камчатский","country_code":"RU"}]}
        elif self.path.startswith('/v1/forecast?') and not Handler.sent:
            Handler.sent = True
            result = {"current":{"temperature_2m":-3.1,"weather_code":1,"time":"2026-12-27T16:15","is_day":0,
                                 "relative_humidity_2m":76,"wind_speed_10m":3,"wind_direction_10m":315},
                      "hourly":{"time":[f"2026-12-27T{i:02}:00" for i in range(16,24)],
                                "temperature_2m":[-3,-2,0,-1,-3,-4,-4,-3],"is_day":[0]*8,
                                "weather_code":[1,0,1,3,61,71,95,45],"precipitation":[0,0,0,0,1.2,0.4,0.1,None]},
                      "daily":{"sunset":["2026-12-27T16:00"],"time":[f"2026-12-{d}" for d in range(27,32)]+["2027-01-01","2027-01-02"],"weather_code":[2,71,3,45,0,85,61],
                               "temperature_2m_min":[-6,-7,-5,-4,-6,-5,-2],"temperature_2m_max":[1,-2,0,-1,1,0,3]}}
        else:
            result = {"current":{}}
        self.send_response(200)
        self.send_header("Content-Type","application/json")
        self.end_headers()
        self.wfile.write(json.dumps(result).encode())
server = HTTPServer(("127.0.0.1",0),Handler)
print(server.server_port,flush=True)
server.serve_forever()
PY
fixture=$!
for i in {1..100}; do
    [[ -s "$home/port" ]] && break
    sleep 0.02
done
port=$(cat "$home/port")
[[ -n $port ]] || { cat "$home/requests"; exit 1; }
sed -i -E "s|https://[a-z-]+\.open-meteo\.com|http://127.0.0.1:$port|g" "$home/ui/services/WeatherService.qml"
timeout 20 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/test.log"
grep -q ISLAND_TOOLS_PASS "$home/test.log"
[[ $(grep -c 'GET /v1/' "$home/requests") == 4 ]]
! grep -E 'ERROR|WARN' "$home/test.log"
