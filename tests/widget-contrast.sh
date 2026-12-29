#!/usr/bin/env bash
# Keep the Core, its client and QtTest away from personal settings.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-contrast.XXXXXXXX)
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
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$home/"
cp tests/widget-contrast.qml "$home/ui/test.qml"
printf "P3\n2 1\n255\n0 0 0 255 255 255\n" > "$home/ui/split.ppm"
"${CARGO_TARGET_DIR:-target}/debug/hoshira" core & core=$!
timeout 20 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/test.log"
grep -q WIDGET_CONTRAST_PASS "$home/test.log"
if grep -E 'ERROR|WARN|FAIL' "$home/test.log"; then exit 1; fi
