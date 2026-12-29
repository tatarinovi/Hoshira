#!/usr/bin/env bash
# Run after cargo build. Use a private socket and disabled D-Bus activation.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-filter.XXXXXXXX)
cleanup() {
    if [[ -n ${core:-} ]]; then
        kill "$core" 2>/dev/null || true
        wait "$core" || true
    fi
    rm -rf -- "$home"
}
trap cleanup EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
mkdir -m700 "$XDG_RUNTIME_DIR" "$home/bin"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export DBUS_SESSION_BUS_ADDRESS="unix:path=$home/unavailable"
printf '#!/bin/sh\necho "b true"\n' >"$home/bin/busctl"
chmod +x "$home/bin/busctl"
export PATH="$home/bin:$PATH"
cp -a ui "$home/"
cp tests/notification-filters.qml "$home/ui/test.qml"
"${CARGO_TARGET_DIR:-target}/debug/hoshira" core & core=$!
timeout 12 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/test.log"
grep -q NOTIFICATION_FILTERS_PASS "$home/test.log"
! grep -E 'ERROR|WARN' "$home/test.log"
