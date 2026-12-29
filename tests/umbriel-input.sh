#!/usr/bin/env bash
set -euo pipefail
qs=${QUICKSHELL:-$HOME/.local/lib/hoshira/quickshell}
[[ -x $qs ]] || qs=$(command -v quickshell)
root=$(mktemp -d /tmp/hoshira-input.XXXXXXXX)
trap 'rm -rf -- "$root"' EXIT
export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config
export XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset UMBRIEL_SOCKET UMBRIEL_LAUNCH_TOKEN DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$root/"
cp tests/umbriel-input.qml "$root/ui/test.qml"
timeout 15 "$qs" -p "$root/ui/test.qml" 2>&1 | tee "$root/log"
grep -q UMBRIEL_INPUT_PASS "$root/log"
if grep -E 'ERROR|WARN' "$root/log"; then exit 1; fi
