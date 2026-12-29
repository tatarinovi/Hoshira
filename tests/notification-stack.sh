#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-stack.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
export DBUS_SESSION_BUS_ADDRESS="unix:path=$tmp/unavailable"
mkdir -m700 "$tmp/run"
cp -a ui "$tmp/"
cp tests/notification-stack.qml "$tmp/ui/test.qml"
timeout 14 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q BANNER_STACK_PASS "$tmp/log"
! grep -E "TypeError|ReferenceError|Unable to assign|Binding loop|ERROR scene|WARN scene" "$tmp/log"
