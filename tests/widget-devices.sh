#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY NIRI_SOCKET UMBRIEL_SOCKET DBUS_SESSION_BUS_ADDRESS
cp -r ui "$tmp/"
cp tests/widget-devices.qml "$tmp/ui/"
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 8 quickshell -p "$tmp/ui/widget-devices.qml" 2>&1 | tee "$tmp/log"
grep DEVICES_PASS "$tmp/log"
if grep -E 'ERROR|WARN' "$tmp/log"; then exit 1; fi
if [[ -n ${1:-} ]]; then cp "$tmp/devices.png" "$1"; fi
