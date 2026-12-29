#!/usr/bin/env bash
# Synthetic RGB pixels. Use only an offscreen Qt clipboard.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-color.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS TESSDATA_PREFIX
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
mkdir -m700 "$XDG_RUNTIME_DIR" "$tmp/bin"
cp -a ui "$tmp/"
cp tests/capture-color.qml "$tmp/ui/test.qml"
for scale in 100 125 150; do
    python3 - "$tmp/frame.ppm" "$scale" <<'PY'
import sys
w,h=(i*int(sys.argv[2])//100 for i in (640,480))
with open(sys.argv[1],"wb") as f:
    f.write(f"P6\n{w} {h}\n255\n".encode())
    for y in range(h):
        f.write(bytes(c for x in range(w) for c in (x%256,y%256,19)))
PY
    QT_SCALE_FACTOR=$(awk -v n="$scale" 'BEGIN{print n/100}') HOSHIRA_SCALE=$scale timeout 14 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
    grep -q "COLOR_PASS $scale" "$tmp/log"
    if grep -E 'ERROR|TypeError|ReferenceError|Unable to assign|Binding loop|WARN scene' "$tmp/log"; then exit 1; fi
done
