#!/usr/bin/env bash
# Local mock, headless Niri and a disposable Core profile, never the active desktop.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-dialogue.XXXXXXXX)
cleanup() {
    if (( $? )); then tail -n 45 "$tmp"/*.log || true; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER QT_SCALE_FACTOR
export LIBGL_ALWAYS_SOFTWARE=1 QT_QPA_PLATFORM=wayland
if [[ ${HOSHIRA_NAOMI_GL:-0} == 1 ]]; then
    unset QT_QUICK_BACKEND
    export QSG_RHI_BACKEND=opengl LP_NUM_THREADS=2
else
    export QT_QUICK_BACKEND=software
fi
mkdir -m700 "$tmp/run"
cp -a ui "$tmp/"
cp tests/naomi-interaction.qml "$tmp/ui/check.qml"
# Shorten only the idle grace period, in the test copy.
sed -i 's/interval: 20000$/interval: 900/' "$tmp/ui/services/NaomiChat.qml"
cat > "$tmp/test.kdl" <<'KDL'
output "HEADLESS-1" { mode "1800x1125"; scale 1.25; }
hotkey-overlay { skip-at-startup; }
animations { off; }
window-rule { open-floating true; }
KDL
NIRI_BACKEND=headless niri -c "$tmp/test.kdl" >"$tmp/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$compositor.sock
python3 -I tests/naomi-api.py fixture >"$tmp/port" &
for i in {1..100}; do [[ -S "$NIRI_SOCKET" && -s "$tmp/port" ]] && break; sleep .05; done
[[ -S "$NIRI_SOCKET" ]]
bin=${CARGO_TARGET_DIR:-target}/debug/hoshira
"$bin" core >"$tmp/core.log" 2>&1 &
for i in {1..100}; do [[ -S "$tmp/run/hoshira.sock" ]] && break; sleep .05; done
"$bin" config set preferences "{\"naomi_enabled\":true,\"naomi_output\":\"HEADLESS-1\",\"ai\":{\"base_url\":\"http://127.0.0.1:$(cat "$tmp/port")/v1\",\"model\":\"slow\",\"enabled\":true},\"naomi_chat\":{\"enabled\":true}}" | jq -e .ok
timeout 35 quickshell -p "$tmp/ui/check.qml" >"$tmp/check.log" 2>&1
grep NAOMI_INTERACTION_PASS "$tmp/check.log"
if grep -E 'ERROR|TypeError|Binding loop|ReferenceError|Unable to assign|recursive rearrange' "$tmp/check.log"; then exit 1; fi
