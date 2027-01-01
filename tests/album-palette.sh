#!/usr/bin/env bash
set -euo pipefail
d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT
export HOME=$d XDG_RUNTIME_DIR=$d XDG_CONFIG_HOME=$d/config XDG_DATA_HOME=$d/data XDG_CACHE_HOME=$d/cache XDG_STATE_HOME=$d/state
unset WAYLAND_SOCKET WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS UMBRIEL_SOCKET NIRI_SOCKET
cp -r ui "$d/"
cp tests/album-palette.qml "$d/ui/"
cat > "$d/ui/duo.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><rect width="16" height="24" fill="red"/><rect x="16" width="8" height="24" fill="blue"/></svg>
SVG
sed 's/red/grey/g;s/blue/grey/g' "$d/ui/duo.svg" > "$d/ui/grey.svg"
sed 's/red/lime/g;s/blue/lime/g' "$d/ui/duo.svg" > "$d/ui/green.svg"
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 10 quickshell -p "$d/ui/album-palette.qml" >"$d/log" 2>&1 || { tail -15 "$d/log"; exit 1; }
grep ALBUM_PALETTE_PASS "$d/log"
if grep -E 'WARN|ERROR' "$d/log"; then exit 1; fi
