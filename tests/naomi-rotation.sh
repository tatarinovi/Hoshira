#!/usr/bin/env bash
# Поворот в собственном сеансе без доступа к экрану и службам пользователя.
set -euo pipefail
tmp=$(mktemp -d /tmp/sorae-rotation.XXXXXXXX)
cleanup() {
    if (( $? )); then tail -n 32 "$tmp"/*.log || true; fi
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER QT_QUICK_BACKEND QT_SCALE_FACTOR
export DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none
export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl QT_QPA_PLATFORM=wayland
export SORAE_TEST_SHOTS=${SORAE_TEST_SHOTS:-$tmp/shots}
mkdir -m700 "$tmp/run"
mkdir -p "$SORAE_TEST_SHOTS" "$tmp/ui/modules" "$tmp/ui/assets/naomi"
cp -a ui/modules/naomi "$tmp/ui/modules"
cp -a ui/assets/naomi/modular "$tmp/ui/assets/naomi"
cp tests/naomi-rotation.qml "$tmp/ui/check.qml"
"${CXX:-c++}" -std=c++20 -O2 -Wall -Wextra -Wpedantic -fPIC tests/naomi-rotation.cpp \
    -o "$tmp/mesh" $(pkg-config --cflags --libs Qt6Gui)
"$tmp/mesh" "$tmp"/ui/assets/naomi/modular/turn-{portrait,base,top,tank,iris}.png
printf 'output "HEADLESS-1" { mode "1920x1200"; }\nhotkey-overlay { skip-at-startup; }\nanimations { off; }\nwindow-rule { open-floating true; }\n' > "$tmp/test.kdl"
NIRI_BACKEND=headless niri -c "$tmp/test.kdl" >"$tmp/niri.log" 2>&1 & pid=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$pid.sock
for i in {1..100}; do [[ -S "$NIRI_SOCKET" ]] && break; sleep .05; done
[[ -S "$NIRI_SOCKET" ]]
timeout 45 quickshell -p "$tmp/ui/check.qml" >"$tmp/check.log" 2>&1
grep NAOMI_ROTATION_PASS "$tmp/check.log"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/check.log"; then exit 1; fi
for name in right left; do
    cmp "$SORAE_TEST_SHOTS/idle.png" "$SORAE_TEST_SHOTS/$name-lap.png"
    cmp "$SORAE_TEST_SHOTS/idle.png" "$SORAE_TEST_SHOTS/$name-rest.png"
done
cmp "$SORAE_TEST_SHOTS/right-before.png" "$SORAE_TEST_SHOTS/left-after.png"
cmp "$SORAE_TEST_SHOTS/left-before.png" "$SORAE_TEST_SHOTS/right-after.png"
