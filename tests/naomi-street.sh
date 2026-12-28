#!/usr/bin/env bash
# A private Wayland display for deterministic captures and live process sampling.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d /tmp/sorae-street.XXXXXXXX)
finish() {
    if (( $? )); then tail -n 25 "$tmp"/*.log || true; fi
    for pid in ${player:-} ${compositor:-}; do
        kill "$pid" 2>/dev/null || true
        wait "$pid" || true
    done
    rm -rf -- "$tmp"
}
trap finish EXIT
qs=$(command -v quickshell)
out=${SORAE_TEST_SHOTS:-$tmp/output}
mkdir -p "$out"
out=$(realpath "$out")
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none
export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl QT_QPA_PLATFORM=wayland
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER QT_QUICK_BACKEND
unset SORAE_STREET_CAPTURE SORAE_STREET_VIDEO
mkdir -m700 "$tmp/run"
bash tools/naomi-street/build.sh "$tmp/app"
printf 'hotkey-overlay { skip-at-startup; }\nanimations { off; }\nwindow-rule { open-floating true; }\n' > "$tmp/niri.kdl"
NIRI_BACKEND=headless niri -c "$tmp/niri.kdl" >"$tmp/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$compositor.sock
for i in {1..100}; do [[ -S $NIRI_SOCKET ]] && break; sleep .05; done
[[ -S $NIRI_SOCKET ]]
niri msg -j outputs | jq -e 'length == 1 and (.["HEADLESS-1"].logical |
    .width >= 960 and .height >= 800 and .scale == 1)'

capture() {
    mkdir -p "$out/$1"
    SORAE_STREET_CAPTURE="$out/$1" SORAE_STREET_VIDEO="$2" \
        timeout 130 "$qs" -p "$tmp/app/shell.qml" >"$tmp/$1.log" 2>&1
    grep STREET_CAPTURE_PASS "$tmp/$1.log"
}
capture stills 0
cmp "$out/stills/0.png" "$out/stills/7.png"
# Both figures coincide at exact sample times. Between adjacent samples only
# the right one moves. Compare just the two equal-sized viewports.
pixels() {
    ffmpeg -v error -i "$out/stills/$1.png" -vf "crop=260:640:$2:80" -f md5 -
}
first=$(pixels 0 110)
[[ $first == "$(pixels 0 590)" && $first == "$(pixels 1 110)" ]]
[[ $first != "$(pixels 1 590)" && $first != "$(pixels 2 110)" ]]
[[ $(pixels 2 110) == "$(pixels 2 590)" ]]
[[ $(pixels 3 110) == "$(pixels 4 110)" && $(pixels 3 590) != "$(pixels 4 590)" ]]
if [[ ${SORAE_NAOMI_VIDEO:-0} == 1 ]]; then
    capture frames 1
    ffmpeg -loglevel error -y -framerate 60 -i "$out/frames/%d.png" -frames:v 300 \
        -c:v libx264 -threads 4 -crf 13 -pix_fmt yuv420p -movflags +faststart "$out/Street.mp4"
    [[ $(ffprobe -v error -show_entries stream=nb_frames -of csv=p=0 "$out/Street.mp4") == 300 ]]
fi
if [[ ${SORAE_STREET_PROFILE:-0} == 1 ]]; then
    "$qs" -p "$tmp/app/shell.qml" >"$tmp/live.log" 2>&1 & player=$!
    call() { "$qs" ipc --pid "$player" call street "$@"; }
    wait_scene() {
        for i in {1..100}; do
            if call status 2>/dev/null | jq -e ".ready==$1 and .loaded==$1" >/dev/null 2>&1; then return; fi
            sleep .05
        done
        return 1
    }
    sample() {
        local start end ticks next
        sleep 1
        ticks=$(call status | jq .ticks)
        start=$(awk '{print $14+$15}' /proc/"$player"/stat)
        sleep 5
        end=$(awk '{print $14+$15}' /proc/"$player"/stat)
        next=$(call status | jq .ticks)
        awk -v mode="$1" -v hz="$(getconf CLK_TCK)" -v time="$((end-start))" -v ticks="$((next-ticks))" '
            /^Rss:/ {rss=$2} /^Pss:/ {pss=$2}
            END {printf "%s  CPU %.2f%%  RSS %.1f MiB  PSS %.1f MiB  ticks %d\n",
                mode,100*time/(5*hz),rss/1024,pss/1024,ticks}
        ' /proc/"$player"/smaps_rollup
        if [[ $1 == hidden ]]; then [[ $next == "$ticks" ]]; else (( next > ticks )); fi
    }
    wait_scene true
    sample visible
    call hide
    wait_scene false
    sample hidden
    call reveal
    wait_scene true
    sample resumed
    call close
    wait "$player"
    unset player
fi
for file in "$tmp"/{stills,live,frames}.log; do
    if [[ -f $file ]] && grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$file"; then exit 1; fi
done
echo STREET_PASS
