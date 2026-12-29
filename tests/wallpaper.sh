#!/usr/bin/env bash
# No network, compositor session or system settings required.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-wallpaper.XXXXXXXX)
trap 'rm -rf -- "$home"' EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$home/"
cp tests/wallpaper.qml "$home/ui/test.qml"
printf 'P3\n1 1\n255\n255 0 0\n' >"$HOME/red.ppm"
printf 'P3\n1 1\n255\n0 0 255\n' >"$HOME/blue.ppm"
printf 'P3\n1 1\n255\n0 255 0\n' >"$HOME/green.ppm"
timeout 20 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/test.log"
grep -q WALLPAPER_FADE_PASS "$home/test.log"
! grep -E 'ERROR|WARN' "$home/test.log"
