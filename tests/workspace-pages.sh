#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET NIRI_CONFIG DBUS_SESSION_BUS_ADDRESS
export SORAE_CLI="$PWD/target/debug/sorae"
cfg=$XDG_CONFIG_HOME/niri
mkdir -p "$cfg/cfg"
printf 'include "cfg/autostart.kdl"\nworkspace "Код" { open-on-output "DP-3"; }\nworkspace "Связь" { open-on-output "DP-4"; }\n' >"$cfg/config.kdl"
touch "$cfg/cfg/autostart.kdl"
cp -r ui "$tmp"
cp tests/workspace-pages.qml "$tmp/ui/test.qml"
timeout 20 quickshell -p "$tmp/ui/test.qml" 2>&1 |tee "$tmp/test.log"
grep -q WORKSPACE_PAGES_PASS "$tmp/test.log"
! grep -E 'ERROR|WARN' "$tmp/test.log"
