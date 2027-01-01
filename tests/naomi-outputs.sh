#!/usr/bin/env bash
# Два выхода Niri, изолированные сокеты, профиль и состояние Core.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-naomi-outputs.XXXXXXXX)
cleanup() {
    if (( $? )); then tail -n 18 "$tmp"/*.log || true; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG UMBRIEL_SOCKET SESSION_MANAGER XDG_SESSION_DESKTOP QT_SCALE_FACTOR QT_QUICK_BACKEND
export XDG_CURRENT_DESKTOP=niri QT_QPA_PLATFORM=wayland
mkdir -m700 "$tmp/run"
cp -a ui "$tmp/"
cp tests/naomi-outputs.qml "$tmp/ui/check.qml"
three=false
if [[ -n ${HOSHIRA_TEST_NAOMI_BUILD:-} ]]; then
    cp "$HOSHIRA_TEST_NAOMI_BUILD"/{desktop.qml,desktop.html,hoshira-naomi-3d} "$tmp/ui/assets/naomi/"
    three=true
fi
cat > "$tmp/niri.kdl" <<'KDL'
output "HEADLESS-1" { mode "1800x1125"; scale 1.25; position x=0 y=0; }
output "SECOND" { scale 1; position x=-1280 y=-160; }
hotkey-overlay { skip-at-startup; }
animations { off; }
KDL
NIRI_BACKEND=headless niri -c "$tmp/niri.kdl" >"$tmp/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$compositor.sock
for i in {1..100}; do [[ -S "$NIRI_SOCKET" ]] && break; sleep .05; done
niri msg create-virtual-output --name SECOND --width 1280 --height 720
bin=${CARGO_TARGET_DIR:-target}/debug/hoshira
start() {
    "$bin" core >>"$tmp/core.log" 2>&1 & core=$!
    for i in {1..100}; do [[ -S "$tmp/run/hoshira.sock" ]] && break; sleep .05; done
    if [[ $1 == first ]]; then
        "$bin" config set preferences "{\"naomi_enabled\":true,\"naomi_output\":\"HEADLESS-1\",\"naomi_3d\":{\"enabled\":$three}}" | jq -e .ok
    fi
    quickshell -p "$tmp/ui/check.qml" >>"$tmp/ui.log" 2>&1 & client=$!
}
call() { quickshell ipc --pid "$client" call transfer "$@"; }
expect() {
    for i in {1..120}; do
        if call status 2>/dev/null | jq -e ".ready and .three == $three and ($1)" >/dev/null 2>/dev/null; then return; fi
        sleep .15
    done
    call status
    exit 1
}
cross() { call cross "$@" | grep -qx true || { call status; exit 1; }; }
start first
expect '.home=="HEADLESS-1" and .bottom and (.screens|length)==2'
call status
cross SECOND true
call release true
expect '.home=="HEADLESS-1" and .visual==.home and .bottom and (.savedLeft|not) and (.busy|not)'
cross SECOND true
call release false
expect '.home=="SECOND" and .bottom and .left and .savedLeft and (.busy|not)'
kill "$client"; wait "$client" || true
kill "$core"; wait "$core" || true
start again
expect '.home=="SECOND" and .bottom and .left and .savedLeft'
call motion false
cross SECOND false
call release false
expect '.home=="SECOND" and .bottom and (.left|not) and (.savedLeft|not) and (.busy|not)'
cross SECOND true
call release false
expect '.home=="SECOND" and .bottom and .left and .savedLeft and (.busy|not)'
cross HEADLESS-1 false
call release false
expect '.home=="HEADLESS-1" and .bottom and (.left|not) and (.savedLeft|not) and (.busy|not)'
call motion true
cross SECOND true
niri msg remove-virtual-output SECOND
expect '.home=="HEADLESS-1" and .visual==.home and .bottom and (.busy|not) and (.screens|length)==1'
call release false
! grep -E 'ERROR|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/ui.log" || exit 1
echo NAOMI_OUTPUTS_PASS
