#!/usr/bin/env bash
# Only capture synthetic twins from a private Wayland display.
set -euo pipefail
cd "$(dirname "$0")/.."
tools/build-preview
preview=$PWD/target/switcher/hoshira-preview
dir=$(mktemp -d /tmp/hoshira-alt-tab.XXXXXXXX)
cleanup() {
    local code=$?
    if (( code )); then tail -n 12 "$dir"/*.log || true; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
    rm -rf -- "$dir"
}
trap cleanup EXIT
export HOME=$dir XDG_RUNTIME_DIR=$dir/run XDG_CONFIG_HOME=$dir/config XDG_CACHE_HOME=$dir/cache
export XDG_DATA_HOME=$dir/data XDG_STATE_HOME=$dir/state
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY NIRI_SOCKET NIRI_CONFIG DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
export NIRI_BACKEND=headless LIBGL_ALWAYS_SOFTWARE=1 QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
mkdir -m700 "$XDG_RUNTIME_DIR"
cat >"$dir/config.kdl" <<'KDL'
xwayland-satellite { off; }
hotkey-overlay { skip-at-startup; }
animations { off; }
KDL
until_ok() {
    for _ in {1..60}; do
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
cat >"$dir/twins.qml" <<'QML'
import QtQuick
import Quickshell
ShellRoot {
    FloatingWindow { visible: true; title: "Twin"; color: "#d53232" }
    FloatingWindow { visible: true; title: "Twin"; color: "#325bd5" }
}
QML
nice -n 19 quickshell -p "$dir/twins.qml" >"$dir/twins.log" 2>&1 & twins=$!
ready() {
    niri msg -j windows | jq -e --argjson pid "$twins" '
        length == 2 and all(.[]; .pid==$pid and .title=="Twin")
        and (map(.app_id)|unique|length)==1
        and (map(.id)|unique|length)==2' >/dev/null
}
until_ok ready
mapfile -t ids < <(niri msg -j windows | jq -r 'sort_by(.id)[].id')
niri msg -j create-virtual-output --name SECOND --width 1200 --height 720 >/dev/null
niri msg action move-window-to-monitor --id "${ids[0]}" SECOND
sample() {
    local uri
    uri=$("$preview" "$1") || return 1
    [[ $uri = data:image/png\;base64,* && $uri != *$'\n'* ]] || return 1
    printf '%s' "${uri#*,}" | base64 -d | png2pnm -n | awk '
        NR == 1 { if ($1 != "P3") exit 1 }
        NR == 2 { if ($1 < 1 || $2 < 1 || $1 > 440 || $2 > 280) exit 1 }
        NR >= 4 {
            for (i=1; i<=NF; i++) {
                if (n%3 == 0) r += $i
                if (n%3 == 2) b += $i
                n++
            }
        }
        END {
            if (r > 2*b) print "red"
            else if (b > 2*r) print "blue"
            else exit 1
        }'
}
both() {
    local a b
    a=$(sample "${ids[0]}") && b=$(sample "${ids[1]}") && [[ "$a" != "$b" ]]
}
until_ok both
if "$preview" 99999999999 || "$preview" invalid; then exit 1; fi
echo ALT_TAB_PREVIEWS_PASS
