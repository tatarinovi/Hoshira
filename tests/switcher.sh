#!/usr/bin/env bash
# Run after cargo build and building both helpers under target/switcher.
set -euo pipefail
cd "$(dirname "$0")/.."
project=${SORAE_SWITCHER_PROJECT:-$PWD}
bin=${CARGO_TARGET_DIR:-$project/target}/debug/sorae
export SORAE_TEST_LIB="$project/target/switcher"
for file in "$bin" "$SORAE_TEST_LIB"/sorae-{preview,alt-gate}; do
    [[ -x "$file" ]] || { echo "Missing $file" >&2; exit 1; }
done
dir=$(mktemp -d /tmp/sorae-test-switcher.XXXXXXXX)
cleanup() {
    local code=$?
    if (( code )); then tail -n 12 "$dir"/*.log || true; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
    rm -rf -- "$dir"
}
trap cleanup EXIT
export HOME=$dir XDG_RUNTIME_DIR=$dir/run XDG_CONFIG_HOME=$dir/config XDG_CACHE_HOME=$dir/cache
export XDG_DATA_HOME=$dir/data XDG_STATE_HOME=$dir/state XDG_CURRENT_DESKTOP=sorae XDG_SESSION_TYPE=wayland
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME CODEX_HOME OPENROUTER_API_KEY
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$dir/no-bus DBUS_SESSION_BUS_ADDRESS=unix:path=$dir/no-bus
export NIRI_BACKEND=headless LIBGL_ALWAYS_SOFTWARE=1 QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
mkdir -m700 "$XDG_RUNTIME_DIR"
cp -a "$project/ui" "$dir/ui"
cp tests/switcher/test.qml "$dir/ui/test.qml"
cat >"$dir/config.kdl" <<'KDL'
xwayland-satellite { off; }
hotkey-overlay { skip-at-startup; }
animations { off; }
binds {
    Alt+Tab repeat=false { spawn "sh" "-c" "sh $HOME/request next"; }
    Alt+Shift+Tab repeat=false { spawn "sh" "-c" "sh $HOME/request previous"; }
}
KDL
cat >"$dir/request" <<'SH'
quickshell ipc --pid "$(cat "$HOME/pid")" call switcher "$1" >>"$HOME/call.log" 2>&1
SH
until_ok() {
    for _ in {1..70}; do
        if "$@"; then return; fi
        sleep .05
    done
    echo "Timeout: $*" >&2
    return 1
}
nice -n 19 niri -c "$dir/config.kdl" >"$dir/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET="$dir/run/niri.wayland-1.$compositor.sock"
until_ok test -S "$NIRI_SOCKET"
until_ok test -S "$dir/run/wayland-1"
xml=tests/switcher/virtual-keyboard.xml
wayland-scanner private-code "$xml" "$dir/virtual-keyboard.c"
wayland-scanner client-header "$xml" "$dir/virtual-keyboard.h"
# Require a private socket AND verify compositor PID before any keyboard request.
cc -Wall -Werror -I"$dir" "-DTEST_RUNTIME=\"$XDG_RUNTIME_DIR\"" "-DTEST_PID=$compositor" \
    tests/switcher/keys.c "$dir/virtual-keyboard.c" $(pkg-config --cflags --libs wayland-client xkbcommon) -o "$dir/keys"
"$bin" core >"$dir/core.log" 2>&1 &
until_ok test -S "$dir/run/sorae.sock"
cat >"$dir/windows.qml" <<'QML'
import QtQuick
import Quickshell
ShellRoot {
    FloatingWindow { visible: true; title: "Test"; color: "#d53232" }
    FloatingWindow { visible: true; title: "Test"; color: "#325bd5" }
    FloatingWindow { visible: true; title: "Test"; color: "#32d552" }
}
QML
quickshell -p "$dir/windows.qml" >"$dir/windows.log" 2>&1 & windows=$!
ready() {
    niri msg -j windows | jq -e --argjson pid "$windows" '
        length == 3 and all(.[]; .pid==$pid and .title=="Test")' >/dev/null
}
until_ok ready
quickshell -p "$dir/ui/test.qml" >"$dir/switcher.log" 2>&1 & chooser=$!
echo "$chooser" >"$dir/pid"
ipc() { quickshell ipc --pid "$chooser" call "$@" 2>>"$dir/ipc.log"; }
matches() { [[ $(ipc "$1" "$2") == "$3" ]]; }
focused() { [[ $(niri msg -j windows | jq -r '.[]|select(.is_focused)|.id') == "$1" ]]; }
committed() { focused "$1" && matches switcher visible false && matches test order "$1,$2,$3"; }
until_ok matches switcher visible false
mapfile -t ids < <(niri msg -j windows | jq -r 'sort_by(.id)[].id')
a=${ids[0]} b=${ids[1]} c=${ids[2]}
for id in "$c" "$b" "$a"; do
    niri msg action focus-window --id "$id"
    until_ok focused "$id"
done
until_ok committed "$a" "$b" "$c"
mkfifo "$dir/input"
"$dir/keys" <"$dir/input" & keyboard=$!
exec 3>"$dir/input"
# Lowercase presses, uppercase releases. Leave Alt down between assertions.
echo atTA >&3
until_ok committed "$b" "$a" "$c"
matches test reveals 0
echo atT >&3
until_ok matches switcher visible true
until_ok matches test selected "$a"
until_ok matches test frames 3
echo tT >&3
until_ok matches test selected "$c"
echo A >&3
until_ok committed "$c" "$b" "$a"
echo atT >&3
until_ok matches switcher visible true
echo eE >&3
until_ok matches switcher visible false
echo A >&3
until_ok committed "$c" "$b" "$a"
echo astT >&3
until_ok matches switcher visible true
until_ok matches test selected "$a"
echo SA >&3
until_ok committed "$a" "$c" "$b"
matches test reveals 3
exec 3>&-
wait "$keyboard"
echo SWITCHER_PASS
