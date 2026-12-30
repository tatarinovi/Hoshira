#!/usr/bin/env bash
# Same two-output benchmark on the installed niri or Biri, with no host bus.
set -euo pipefail
if [[ ${1:-} != --private ]]; then
    exec env -i PATH="$PATH" LANG=C.UTF-8 CARGO_TARGET_DIR="$(realpath "${CARGO_TARGET_DIR:-target}")" \
        bash "$0" --private cpu "$@"
fi
shift
[[ ! -v NIRI_SOCKET && ! -v WAYLAND_DISPLAY && ! -v DISPLAY && ! -v XDG_RUNTIME_DIR ]]
tmp=$(mktemp -d /tmp/hoshira-headless.XXXXXXXX)
cli="$CARGO_TARGET_DIR/debug/hoshira"
stop() { if [[ -n $1 ]]; then kill "$1" 2>/dev/null || true; wait "$1" || true; fi; }
stop_ui() { stop "${ui:-}"; }
cleanup() {
    stop "${core:-}"
    stop "${server:-}"
    rm -rf -- "$tmp"
}
trap 'stop_ui; cleanup' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state
export DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none
export XDG_CURRENT_DESKTOP=niri XDG_SESSION_TYPE=wayland NIRI_BACKEND=headless QT_QPA_PLATFORM=wayland HOSHIRA_MOTION=0
mkdir -m700 "$tmp/run" "$tmp/bin"
for name in loginctl systemctl nmcli ddcutil powerprofilesctl wpctl pactl opencode bluetoothctl; do
    printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/$name"
    chmod +x "$tmp/bin/$name"
done
export PATH="$tmp/bin:$PATH"
printf 'xwayland-satellite { off; }\nhotkey-overlay { skip-at-startup; }\n' >"$tmp/config.kdl"
LIBGL_ALWAYS_SOFTWARE=1 niri -c "$tmp/config.kdl" >"$tmp/server.log" 2>&1 & server=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET="$tmp/run/niri.wayland-1.$server.sock"
for _ in {1..120}; do [[ -S $NIRI_SOCKET ]] && break; kill -0 "$server"; sleep .05; done
[[ -S $NIRI_SOCKET && -S $tmp/run/wayland-1 ]]
niri msg version
niri msg -j create-virtual-output --name SECOND --width 2560 --height 1440 --refresh-rate 60
niri msg -j remove-virtual-output HEADLESS-1
niri msg -j create-virtual-output --name FIRST --width 2560 --height 1440 --refresh-rate 60
niri msg -j outputs | jq -e 'length==2 and all(.[]; .logical.width==2560 and .logical.height==1440 and .modes[.current_mode].refresh_rate==60000)'
"$cli" core >"$tmp/core.log" 2>&1 & core=$!
for _ in {1..100}; do
    if "$cli" --json doctor | jq -e '.core.niri' >/dev/null; then break; fi
    kill -0 "$core"
    sleep .05
done
"$cli" --json doctor | jq -e '.core.niri' >/dev/null
change() { "$cli" --json config set preferences "$1" >/dev/null; }
cp -r "${3:-ui}" "$tmp/ui"
sed -i '/^    LoginSync {/d;s/city: core.preferences.weather_city ?? ""/city: ""/' "$tmp/ui/shell.qml"
source tests/desktop-cpu.inc
