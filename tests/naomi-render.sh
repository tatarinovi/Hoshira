#!/usr/bin/env bash
# The same QML rigs as the interactive prototype, rendered by Mesa on a private output.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-naomi.XXXXXXXX)
cleanup() {
    if (( $? )); then tail -n 24 "$tmp"/*.log || true; fi
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER QT_QUICK_BACKEND
export DBUS_SESSION_BUS_ADDRESS="unix:path=$tmp/none" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$tmp/none"
export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl
export HOSHIRA_TEST_SHOTS=${HOSHIRA_TEST_SHOTS:-$tmp/shots}
mkdir -m700 "$tmp/run"
mkdir -p "$HOSHIRA_TEST_SHOTS"
cp -a ui "$tmp/"
cp tests/naomi-render.qml "$tmp/ui/check.qml"
printf 'hotkey-overlay { skip-at-startup; }\nanimations { off; }\nwindow-rule { open-floating true; }\n' > "$tmp/test.kdl"
NIRI_BACKEND=headless niri -c "$tmp/test.kdl" >"$tmp/niri.log" 2>&1 & pid=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$pid.sock
for i in {1..100}; do [[ -S "$NIRI_SOCKET" ]] && break; sleep .05; done
[[ -S "$NIRI_SOCKET" ]]
timeout 90 quickshell -p "$tmp/ui/check.qml" >"$tmp/check.log" 2>&1
grep NAOMI_RENDER_PASS "$tmp/check.log"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/check.log"; then exit 1; fi
for i in {0..7}; do [[ -s "$HOSHIRA_TEST_SHOTS/$i.png" ]]; done
! cmp -s "$HOSHIRA_TEST_SHOTS/0.png" "$HOSHIRA_TEST_SHOTS/1.png"
