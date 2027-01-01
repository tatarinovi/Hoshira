#!/usr/bin/env bash
set -euo pipefail
d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT
export HOME=$d XDG_RUNTIME_DIR=$d XDG_CONFIG_HOME=$d/config XDG_DATA_HOME=$d/data XDG_CACHE_HOME=$d/cache XDG_STATE_HOME=$d/state
unset WAYLAND_SOCKET WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS UMBRIEL_SOCKET NIRI_SOCKET XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP KDE_FULL_SESSION
cp -r ui "$d/"
cp tests/widget-placement.qml "$d/ui/"
cat > "$d/ui/cutout.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="400" height="200"><rect x="100" y="100" width="200" height="100" fill="black"/></svg>
SVG
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 10 quickshell -p "$d/ui/widget-placement.qml" >"$d/log" 2>&1 || { tail -15 "$d/log";exit 1; }
grep PLACEMENT_PASS "$d/log"
if grep -E 'WARN|ERROR' "$d/log"; then exit 1; fi
