#!/usr/bin/env bash
# Виртуальный выход и отдельный профиль без помощника указателя и сервера.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-edge.XXXXXXXX)
cleanup() {
    if (( $? )); then tail -n 35 "$tmp"/*.log || true; fi
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER QT_QUICK_BACKEND QT_SCALE_FACTOR HOSHIRA_MOTION_HELPER
export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl QT_QPA_PLATFORM=wayland
export HOSHIRA_TEST_SHOTS=${HOSHIRA_TEST_SHOTS:-"$PWD/target/naomi-modular/edge"}
mkdir -m700 "$tmp/run" "$tmp/frames"
mkdir -p "$HOSHIRA_TEST_SHOTS"
cp -a ui "$tmp/"
cp tests/naomi-edge.qml "$tmp/ui/check.qml"
printf 'output "HEADLESS-1" { mode "1920x1200"; }\nhotkey-overlay { skip-at-startup; }\nanimations { off; }\nwindow-rule { open-floating true; }\n' > "$tmp/test.kdl"
NIRI_BACKEND=headless niri -c "$tmp/test.kdl" >"$tmp/niri.log" 2>&1 & pid=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$pid.sock
for i in {1..100}; do [[ -S "$NIRI_SOCKET" ]] && break; sleep .05; done
[[ -S "$NIRI_SOCKET" ]]
timeout 300 quickshell -p "$tmp/ui/check.qml" >"$tmp/check.log" 2>&1
grep NAOMI_EDGE_PASS "$tmp/check.log"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/check.log"; then exit 1; fi
if [[ ${HOSHIRA_NAOMI_EDGE_VIDEO:-0} == 1 ]]; then
    ffmpeg -loglevel error -y -framerate 30 -i "$tmp/frames/%03d.png" -an -c:v libx264 -crf 14 \
        -threads 4 -pix_fmt yuv420p -preset fast -movflags +faststart "$HOSHIRA_TEST_SHOTS/Naomi-Edge-Lean.mp4"
fi
