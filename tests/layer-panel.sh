#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CACHE_HOME=$tmp/cache XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET DBUS_SESSION_BUS_ADDRESS
mkdir -m700 "$tmp/run"
cp -r ui "$tmp/"
cp tests/layer-panel.qml "$tmp/ui/"
cat >"$tmp/ui/services/layer_models.py" <<'PY'
from pathlib import Path
import sys, json, time
marker = Path.home() / "downloaded"
if sys.argv[1] == "download":
    print(json.dumps(dict(ready=[True, False], progress=.88, index=1, runtime=True, error="")), flush=True)
    time.sleep(.65)
    marker.touch()
print(json.dumps(dict(ready=[marker.exists()]*2, progress=int(marker.exists()), index=0, runtime=True, error="")))
PY
cat >"$tmp/ui/services/layer_worker.py" <<'PY'
import sys, shutil
from pathlib import Path
token = "a"*64
base = Path(sys.argv[3])/token
base.mkdir(parents=True,exist_ok=True)
for file in ["front.png", "depth.png"]:
    shutil.copy(Path(__file__).parents[1]/"assets/dusk.png", base/file)
print(token)
PY
timeout 14 quickshell -p "$tmp/ui/layer-panel.qml" >"$tmp/log" 2>&1 || { tail -16 "$tmp/log"; exit 1; }
if grep -E 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign|Error:' "$tmp/log"; then exit 1; fi
if [[ -n ${1:-} ]]; then cp "$tmp"/panel-*.png "$1/"; fi
grep -q LAYER_PANEL_PASS "$tmp/log"
echo LAYER_PANEL_PASS
