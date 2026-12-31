#!/usr/bin/env bash
# Exercise actual controls without accessing the live UI or its D-Bus services.
set -euo pipefail
home=$(mktemp -d)
trap 'rm -rf -- "$home"' EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
mkdir -p "$home/ui/assets"
cp -a ui/design ui/i18n "$home/ui/"
mkdir -p "$home/ui/settings"
cp ui/settings/{NavItem,PageText}.qml "$home/ui/settings/"
cp -a ui/assets/fonts "$home/ui/assets/"
cp tests/hover.qml "$home/ui/test.qml"
timeout 12 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/test.log"
grep -q HOVER_PASS "$home/test.log"
! grep -E 'ERROR|WARN' "$home/test.log"
