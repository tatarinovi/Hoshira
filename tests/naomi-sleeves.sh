#!/usr/bin/env bash
# Полный обратимый жест «Ириса» в отдельном профиле на виртуальном выходе.
set -euo pipefail
tmp=$(mktemp -d /tmp/sorae-naomi-sleeves.XXXXXXXX)
cleanup() {
    if (( $? )); then tail -n 20 "$tmp"/*.log || true; fi
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER QT_QUICK_BACKEND QT_SCALE_FACTOR
export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl QT_QPA_PLATFORM=wayland
mkdir -m700 "$tmp/run" "$tmp/ui"
ln -s "$PWD/ui/modules" "$PWD/ui/assets" "$tmp/ui/"
cp tests/naomi-sleeves.qml "$tmp/ui/check.qml"
printf 'output "HEADLESS-1" { mode "1920x1080"; }\nhotkey-overlay { skip-at-startup; }\nanimations { off; }\nwindow-rule { open-floating true; }\n' >"$tmp/test.kdl"
NIRI_BACKEND=headless niri -c "$tmp/test.kdl" >"$tmp/niri.log" 2>&1 & pid=$!
export WAYLAND_DISPLAY=wayland-1
for i in {1..100}; do [[ -S "$tmp/run/$WAYLAND_DISPLAY" ]] && break; sleep .05; done
[[ -S "$tmp/run/$WAYLAND_DISPLAY" ]]
timeout 35 quickshell -p "$tmp/ui/check.qml" >"$tmp/check.log" 2>&1
grep NAOMI_SLEEVES_PASS "$tmp/check.log"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/check.log"; then exit 1; fi
