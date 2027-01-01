#!/usr/bin/env bash
# Private Niri and fake pointer. No desktop connection or screen capture.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-naomi-pointer.XXXXXXXX)
cleanup() {
    if (( $? )); then tail -n 20 "$tmp"/*.log || true; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER QT_QUICK_BACKEND QT_SCALE_FACTOR
export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl QT_QPA_PLATFORM=wayland
mkdir -m700 "$tmp/run"
cp -a ui "$tmp/"
cp tests/naomi-pointer.qml "$tmp/ui/check.qml"
export HOSHIRA_MOTION_HELPER="$tmp/fake motion"
mkfifo "$tmp/events"
exec 7<>"$tmp/events"
cat >"$HOSHIRA_MOTION_HELPER" <<'HELPER'
#!/usr/bin/env bash
set -eu
[[ $# == 2 && $1 == --position ]]
echo "$$ $2" >>"$HOME/starts"
while IFS= read -r -t 15 line; do
    [[ $line == stop ]] && exit 3
    echo "$line"
done <"$HOME/events"
HELPER
chmod +x "$HOSHIRA_MOTION_HELPER"
cat >"$tmp/test.kdl" <<'KDL'
output "HEADLESS-1" { mode "1920x1200"; scale 1.25; }
hotkey-overlay { skip-at-startup; }
animations { off; }
KDL
NIRI_BACKEND=headless niri -c "$tmp/test.kdl" >"$tmp/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$compositor.sock
for i in {1..100}; do [[ -S "$NIRI_SOCKET" ]] && break; sleep .05; done
[[ -S "$NIRI_SOCKET" ]]
quickshell -p "$tmp/ui/check.qml" >"$tmp/check.log" 2>&1 & client=$!
probe() { quickshell ipc --pid "$client" call probe "$@"; }
expect() {
    for i in {1..50}; do
        if probe state 2>/dev/null | jq -e "$1" >/dev/null 2>&1; then return; fi
        sleep .05
    done
    probe state >&2
    echo "Expected $1" >&2
    exit 1
}
started() {
    for i in {1..50}; do
        if [[ -f "$tmp/starts" && $(wc -l <"$tmp/starts") == "$1" ]]; then
            read -r helper output < <(tail -n1 "$tmp/starts")
            [[ $output == "$2" ]]
            return
        fi
        sleep .05
    done
    echo "Expected helper $1 for $2" >&2
    cat "$tmp/starts" >&2
    probe state >&2
    exit 1
}
stopped() {
    for i in {1..50}; do
        if ! kill -0 "$helper" 2>/dev/null; then return; fi
        sleep .05
    done
    echo "Pointer helper still running" >&2
    exit 1
}
expect '.visible | not'
probe selectOutput HEADLESS-1
expect '.visible and .ready and .narrowMask and .sw == 1536 and .sh == 960'
[[ ! -f "$tmp/starts" ]]
probe animate true
started 1 HEADLESS-1
echo '1849 895' >&7
expect '.here and .inside and (.x - .w + 56.8 | fabs) < 0.01 and (.y - .h + 244 | fabs) < 0.01'
sleep .2
expect '.intensity == 0'
# На выходе с масштабом 125% проверяем живот и грудь по той же оси.
echo '1849 1046' >&7
expect '.here and (.inside | not)'
echo '1849 945' >&7
expect '.here and .inside and .intensity == 0'
for i in {1..26}; do
    echo '1838 945' >&7
    sleep .04
    echo '1855 945' >&7
    sleep .04
done
expect '.intensity > 0.05'
echo 'leave' >&7
expect '(.inside | not) and .intensity < 0.01'
echo '1849 895' >&7
expect '.inside'
for i in {1..26}; do
    echo '1838 895' >&7
    sleep .04
    echo '1855 895' >&7
    sleep .04
done
expect '.intensity > 0.05'
echo 'leave' >&7
expect '(.here | not) and (.inside | not) and .x == -1 and .y == -1'
echo '0 0' >&7
expect '(.here | not) and .x == .w - .sw'
echo '1849 895' >&7
expect '.here'
probe animate false
expect '.visible and (.here | not)'
stopped
probe animate true
started 2 HEADLESS-1
probe pause true
expect '.visible | not'
stopped
probe pause false
started 3 HEADLESS-1
echo '1849 895' >&7
expect '.here'
echo stop >&7
stopped
expect '.ready and (.here | not)'
sleep .35
[[ $(wc -l <"$tmp/starts") == 3 ]]
probe selectOutput missing
expect '.visible | not'
probe selectOutput HEADLESS-1
started 4 HEADLESS-1
niri msg create-virtual-output --name HEADLESS-2 --width 1280 --height 720
probe selectOutput HEADLESS-2
stopped
started 5 HEADLESS-2
expect '.sw == 1280 and .sh == 720 and (.here | not)'
echo '1230 496' >&7
expect '.here and .inside and .x == .w - 50 and .y == .h - 224'
probe selectOutput off
stopped
chmod -x "$HOSHIRA_MOTION_HELPER"
probe selectOutput HEADLESS-1
expect '.ready and (.here | not)'
probe close
wait "$client"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/check.log"; then exit 1; fi
echo NAOMI_POINTER_PASS
cp tests/naomi-carry.qml "$tmp/ui/carry.qml"
timeout 24 quickshell -p "$tmp/ui/carry.qml" >"$tmp/carry.log" 2>&1
grep NAOMI_CARRY_PASS "$tmp/carry.log"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/carry.log"; then exit 1; fi
