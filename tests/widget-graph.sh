#!/usr/bin/env bash
set -euo pipefail
d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT
export HOME=$d XDG_RUNTIME_DIR=$d XDG_CONFIG_HOME=$d/config XDG_DATA_HOME=$d/data XDG_CACHE_HOME=$d/cache XDG_STATE_HOME=$d/state
unset WAYLAND_SOCKET WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS UMBRIEL_SOCKET NIRI_SOCKET
cp -r ui "$d/"
cp tests/widget-graph.qml "$d/ui/"
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 10 quickshell -p "$d/ui/widget-graph.qml" >"$d/log" 2>&1 || { tail -15 "$d/log"; exit 1; }
grep WIDGET_GRAPH_PASS "$d/log"
if grep -E 'WARN|ERROR' "$d/log"; then exit 1; fi
if [[ -n ${1:-} ]]; then cp "$d/graphs.png" "$1"; fi
