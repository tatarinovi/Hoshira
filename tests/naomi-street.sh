#!/usr/bin/env bash
# A private Wayland display for deterministic captures and live process sampling.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d /tmp/sorae-street.XXXXXXXX)
finish() {
    if (( $? )); then tail -n 25 "$tmp"/*.log || true; fi
    for pid in ${player:-} ${client:-} ${compositor:-}; do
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
unset SORAE_STREET_CAPTURE SORAE_STREET_VIDEO SORAE_STREET_OUTPUT
mkdir -m700 "$tmp/run"
bash tools/naomi-street/build.sh "$tmp/app"
# Inspect the actual drawings, including transparent edges. A hard swap to
# the resting legs or jacket used to spike the mean luma delta above 1.8
# at either end. The foot in mid-stride moves much faster than the seams.
check_step() {
    local sheet=$1 rows=$2
    [[ $(ffprobe -v error -select_streams v:0 -show_entries stream=width,height \
        -of csv=p=0 "$sheet") == "2240,$((448 * rows))" ]]
    local stats="format=gbrap,premultiply=inplace=1,format=yuv444p,signalstats,metadata=print:key=lavfi.signalstats.YDIF:file=-"
    ffmpeg -v error -i "$sheet" -vf "untile=10x$rows,$stats" -f null - |
        awk -F= -v frames="$((rows * 10))" '
        /YDIF/ {
            if (n && ($2 <= 0 || $2 > 6 || ((n == 1 || n == frames-1) && $2 > 1))) {
                print "Unexpected frame delta", n, $2; bad=1
            }
            n++
        } END {exit bad || n != frames}'
    # The whole-body average misses a change in knee shading. Check the
    # knees and calves separately during the first and last three intervals.
    ffmpeg -v error -i "$sheet" -vf "untile=10x$rows,crop=224:124:0:230,$stats" -f null - |
        awk -F= -v frames="$((rows * 10))" '
        /YDIF/ {
            if (n > 0 && n <= 3) lift += $2
            if (n >= frames-3) land += $2
            n++
        } END {
            if (n != frames || lift > 0.65 || land > 0.65) {
                print "Unexpected leg delta", lift, land; exit 1
            }
        }'
}
endpoint() {
    ffmpeg -v error -i "$1" -vf "crop=224:448:$2" -f md5 -
}
for dir in ui "$tmp/app"; do
    street="$dir/assets/naomi/street"
    check_step "$street/step-out.png" 6
    check_step "$street/step-in.png" 5
    check_step "$street/step-across.png" 8
    # All three routes must use exactly the same drawing of each stance.
    [[ $(endpoint "$street/step-out.png" 0:0) == "$(endpoint "$street/step-across.png" 0:0)" ]]
    [[ $(endpoint "$street/step-out.png" iw-224:ih-448) == "$(endpoint "$street/step-in.png" 0:0)" ]]
    [[ $(endpoint "$street/step-in.png" iw-224:ih-448) == "$(endpoint "$street/step-across.png" iw-224:ih-448)" ]]
    # On the direct stride the right wrist must clear the wall, the
    # undershirt must cover the waist and at least one sole must be down.
    ffmpeg -v error -i "$street/step-across.png" -vf 'untile=10x8,alphaextract' -f rawvideo - |
        od -An -v -tu1 -w224 | awk '{
            y=(NR-1)%448
            if (y==0) sole=0
            if (y>=114 && y<222 && $224>128) exit 1
            if (y>=446) for (i=1;i<=224;i++) if ($i>128) sole=1
            if (y==447 && !sole) exit 1
            if (y>=120 && y<170) {
                t=int((NR-1)/448)/79
                w=t*t*(3-2*t)+0.22*sin(3.14159265*t)^2
                x=1+int(0.32*(600-115*w-132))
                for (i=x-10;i<=x+10;i++) if ($i<200) exit 1
            }
        } END {if (NR!=80*448) exit 1}'
done
cat > "$tmp/niri.kdl" <<'KDL'
output "HEADLESS-1" { mode "2560x1440"; }
hotkey-overlay { skip-at-startup; }
animations { off; }
window-rule { open-floating true; }
KDL
NIRI_BACKEND=headless niri -c "$tmp/niri.kdl" >"$tmp/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$compositor.sock
for i in {1..100}; do [[ -S $NIRI_SOCKET ]] && break; sleep .05; done
[[ -S $NIRI_SOCKET ]]
niri msg -j outputs | jq -e 'length == 1 and (.["HEADLESS-1"].logical |
    .width == 2560 and .height == 1440 and .scale == 1)'

cp tests/naomi-stance.qml "$tmp/app/stance-test.qml"
timeout 22 "$qs" -p "$tmp/app/stance-test.qml" >"$tmp/stance-test.log" 2>&1
grep NAOMI_STANCE_PASS "$tmp/stance-test.log"

capture() {
    mkdir -p "$out/$1"
    SORAE_STREET_CAPTURE="$out/$1" SORAE_STREET_VIDEO="$2" \
        timeout 130 "$qs" -p "$tmp/app/${3:-shell}.qml" >"$tmp/$1.log" 2>&1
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
capture lean 0 lean
cmp "$out/lean/0.png" "$out/lean/6.png"
# Both sneakers must reach the last row, even with transparent source padding.
ffmpeg -v error -i "$out/lean/0.png" -vf 'alphaextract,crop=187:1:0:417' \
    -f rawvideo - | od -An -v -tu1 -w187 | awk '{
        for (i=1; i<=NF; i++) if ($i>170) { if (i<60) left=1; else right=1 }
    } END { exit !(left && right) }'
part() {
    ffmpeg -v error -i "$out/lean/$1.png" -vf "crop=$2" -f md5 -
}
for frame in 1 2 3 5; do
    [[ $(part "$frame" 187:218:0:200) == "$(part 0 187:218:0:200)" ]]
    [[ $(part "$frame" 90:74:95:5) != "$(part 0 90:74:95:5)" ]]
    # The rightmost column of the shoulder must touch the edge.
    ffmpeg -v error -i "$out/lean/$frame.png" -vf 'alphaextract,crop=1:24:186:87' \
        -f rawvideo - | od -An -tu1 | awk '{for(i=1;i<=NF;i++) if($i>170) hit=1} END {exit !hit}'
done
capture stances 0 stances
stance() { grep -q "STANCE $1 $2 $3 $4$" "$tmp/stances.log"; }
stance 1 0 false 0   # postpone until the glance ends
stance 6 1 false 0
stance 9 1 false 0
stance 12 2 false 0
stance 17 1 false 0
stance 21 0 false 0
stance 25 1 false 1  # music continues across both changes
stance 28 2 false 1
stance 29 2 true 1   # headphones stay on until the hands are free
stance 31 2 true 1   # back to the wall without a stop at the pockets
stance 34 0 false 0
stance 36 1 false 0
stance 37 1 true 0
stance 39 0 false 1
stance 42 0 true 1
stance 44 2 false 1
# The feet and the body stay in the viewport throughout the step. Test
# intermediate drawings as well as both endpoints, in both directions.
for frame in 3 4 5 6 11 12 16 19 24 25 27 28 30 31 41 42 43; do
    ffmpeg -v error -i "$out/stances/$frame.png" -vf 'alphaextract' -f rawvideo - |
        od -An -v -tu1 -w187 | awk '{
            for(i=1;i<=NF;i++) if($i>95) {area++; if (NR>=416) shoe=1}
        } END {exit !(shoe && area>16000)}'
done
for frame in 3 4 5 11; do
    ffmpeg -v error -i "$out/stances/$frame.png" -vf 'crop=187:215:0:203' -f md5 -
done | sort -u | awk 'END {exit NR!=4}'
cmp "$out/stances/0.png" "$out/stances/21.png"
if [[ ${SORAE_STANCE_VIDEO:-0} == 1 ]]; then
    capture stance-frames 1 stances
    [[ -f $out/stance-frames/1079.png ]]
fi
if [[ ${SORAE_LEAN_VIDEO:-0} == 1 ]]; then
    capture lean-frames 1 lean
    [[ -f $out/lean-frames/899.png ]]
fi
if [[ ${SORAE_NAOMI_VIDEO:-0} == 1 ]]; then
    capture frames 1
    ffmpeg -loglevel error -y -framerate 60 -i "$out/frames/%d.png" -frames:v 300 \
        -c:v libx264 -threads 4 -crf 13 -pix_fmt yuv420p -movflags +faststart "$out/Street.mp4"
    [[ $(ffprobe -v error -show_entries stream=nb_frames -of csv=p=0 "$out/Street.mp4") == 300 ]]
fi
call() { "$qs" ipc --pid "$player" call street "$@"; }
expect() {
    for i in {1..100}; do
        if call status 2>/dev/null | jq -e "$1" >/dev/null 2>&1; then return; fi
        sleep .05
    done
    call status
    return 1
}
wait_scene() { expect ".ready==$1 and .loaded==$1"; }

"$qs" -p "$tmp/app/lean.qml" >"$tmp/edge.log" 2>&1 & player=$!
wait_scene true
niri msg create-virtual-output --name HEADLESS-2 --width 1920 --height 1080
expect '.looking and .tracking and .turn > 0.5'
niri msg -j casts | jq -e 'length == 0'
niri msg action focus-monitor HEADLESS-2
expect '.ready and .output == "HEADLESS-1" and (.focused|not) and (.tracking|not)'
niri msg -j layers | jq -e 'any(.[]; .namespace == "sorae-street-lean" and .output == "HEADLESS-1")'
call hide
wait_scene false
call reveal
expect '.looking and .skipped and .gaze == 0 and .turn == 0'
niri msg action focus-monitor HEADLESS-1
expect '.ready and .output == "HEADLESS-1" and .focused and .skipped'
sleep .7
expect '.looking and .skipped and .gaze == 0 and .turn == 0'
niri msg remove-virtual-output HEADLESS-2
expect '(.looking|not) and (.tracking|not)'
"$qs" -p "$tmp/app/shell.qml" >"$tmp/client.log" 2>&1 & client=$!
for i in {1..100}; do
    if niri msg -j windows | jq -e 'length == 1' >/dev/null; then break; fi
    sleep .05
done
niri msg action move-floating-window -x 1480 -y 30
expect '.dy < -0.6'
niri msg action move-floating-window -x 50 -y 575
expect '.dy > -0.12 and .dx < -0.9'
niri msg action fullscreen-window
wait_scene false
niri msg action fullscreen-window
wait_scene true
"$qs" ipc --pid "$client" call street close
wait "$client"
unset client
expect '.dy < -0.17 and .dy > -0.35'
if [[ ${SORAE_STREET_PROFILE:-0} == 1 ]]; then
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
    for mode in lean comparison; do
        if [[ $mode == comparison ]]; then
            "$qs" -p "$tmp/app/shell.qml" >"$tmp/live.log" 2>&1 & player=$!
            wait_scene true
        fi
        echo "$mode"
        sample visible
        call hide
        wait_scene false
        sample hidden
        call reveal
        wait_scene true
        sample resumed
        call close
        wait "$player"
    done
else
    call close
    wait "$player"
fi
unset player
for file in "$tmp"/{stance-test,stills,live,frames,lean,edge,client,lean-frames,stances,stance-frames}.log; do
    if [[ -f $file ]] && grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$file"; then exit 1; fi
done
echo STREET_PASS
