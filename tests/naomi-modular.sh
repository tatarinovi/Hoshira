#!/usr/bin/env bash
# The same QML rigs as the interactive prototype, rendered by Mesa on a private output.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-naomi.XXXXXXXX)
cleanup() {
    if (( $? )); then tail -n 24 "$tmp"/*.log || true; fi
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER QT_QUICK_BACKEND QT_SCALE_FACTOR
export DBUS_SESSION_BUS_ADDRESS="unix:path=$tmp/none" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$tmp/none"
export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl QT_QPA_PLATFORM=wayland
export HOSHIRA_TEST_SHOTS=${HOSHIRA_TEST_SHOTS:-$tmp/shots}
mkdir -m700 "$tmp/run"
mkdir -p "$HOSHIRA_TEST_SHOTS"
cp -a ui "$tmp/"
cp tests/naomi-modular.qml "$tmp/ui/check.qml"
cp tests/naomi-poses.qml "$tmp/ui/poses.qml"
printf 'output "HEADLESS-1" { mode "1920x1200"; }\nhotkey-overlay { skip-at-startup; }\nanimations { off; }\nwindow-rule { open-floating true; }\n' > "$tmp/test.kdl"
NIRI_BACKEND=headless niri -c "$tmp/test.kdl" >"$tmp/niri.log" 2>&1 & pid=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$pid.sock
for i in {1..100}; do [[ -S "$NIRI_SOCKET" ]] && break; sleep .05; done
[[ -S "$NIRI_SOCKET" ]]
timeout 60 quickshell -p "$tmp/ui/poses.qml" >"$tmp/poses.log" 2>&1
grep NAOMI_POSES_PASS "$tmp/poses.log"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/poses.log"; then exit 1; fi
(
    cd "$HOSHIRA_TEST_SHOTS"
    for pose in turn-360 turn-minus-360 released relaxed; do cmp pose-idle.png "pose-$pose.png"; done
    cmp pose-turn-270.png pose-turn-minus-90.png
    cmp pose-turn-180.png pose-turn-minus-180.png
    cmp pose-neck.png pose-removed.png
)
timeout 30 quickshell -p "$tmp/ui/check.qml" >"$tmp/check.log" 2>&1
grep NAOMI_MODULAR_PASS "$tmp/check.log"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/check.log"; then exit 1; fi
cp tests/naomi-stroke.qml "$tmp/ui/stroke.qml"
timeout 120 quickshell -p "$tmp/ui/stroke.qml" >"$tmp/stroke.log" 2>&1
grep NAOMI_STROKE_PASS "$tmp/stroke.log"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/stroke.log"; then exit 1; fi
cp tests/naomi-actions.qml "$tmp/ui/actions.qml"
timeout 180 quickshell -p "$tmp/ui/actions.qml" >"$tmp/actions.log" 2>&1
grep NAOMI_ACTIONS_PASS "$tmp/actions.log"
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/actions.log"; then exit 1; fi
cp tests/naomi-listening.qml "$tmp/ui/listening.qml"
for backend in opengl software; do
    log="$tmp/listening-$backend.log"
    (if [[ $backend == software ]]; then export QT_QUICK_BACKEND=software; fi
     timeout 25 quickshell -p "$tmp/ui/listening.qml") >"$log" 2>&1
    if [[ $backend == opengl ]]; then grep NAOMI_REMOVAL_DELAY_MS "$log"; fi
    grep NAOMI_LISTENING_PASS "$log"
    if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$log"; then exit 1; fi
done
cd "$HOSHIRA_TEST_SHOTS"
if [[ ${HOSHIRA_NAOMI_ACTIONS_VIDEO:-0} == 1 ]]; then
    ffmpeg -loglevel error -y -framerate 30 -i action-%03d.png -an -c:v libx264 -crf 14 \
        -pix_fmt yuv420p -preset fast -movflags +faststart actions.mp4
fi
if [[ ${HOSHIRA_NAOMI_VIDEO:-0} == 1 ]]; then
    ffmpeg -loglevel error -y -framerate 30 -i stroke-%03d.png -an -c:v libx264 -crf 14 \
        -pix_fmt yuv420p -preset fast -movflags +faststart stroke.mp4
fi
cmp 0.png 3.png
cmp 0.png 6.png
if cmp -s 0.png 1.png; then exit 1; fi
if cmp -s 0.png 2.png; then exit 1; fi
hash_region() {
    ffmpeg -v error -i "$1.png" -vf "crop=$2" -f md5 -
}
# The ears behind the hair can change only the crown, in every outfit.
for frame in 0 8 9; do
    for x in 0 420 840; do
        [[ $(hash_region "$frame" 420:130:$x:0) != "$(hash_region "no-ears-$frame" 420:130:$x:0)" ]]
    done
    [[ $(hash_region "$frame" 1260:914:0:130) == "$(hash_region "no-ears-$frame" 1260:914:0:130)" ]]
done
[[ $(hash_region 0 420:1044:420:0) != "$(hash_region 4 420:1044:420:0)" ]]
[[ $(hash_region 0 1260:184:0:0) == "$(hash_region 4 1260:184:0:0)" ]]
[[ $(hash_region 0 420:1044:840:0) == "$(hash_region 4 420:1044:840:0)" ]]
# Local origins can change rounding by a code point in the GPU sampler.
# Compare both bare figures in the same viewport at the same phase.
ffmpeg -v error -i 5.png -filter_complex \
    'split[l][r];[l]crop=420:1044:0:0[a];[r]crop=420:1044:840:0[b];[a][b]psnr=stats_file=-' \
    -f null - | awk '{ok = ($2 == "mse_avg:0.00")} END {exit !ok}'

# At fixed idle time only the wardrobe changes between 8 and 9, and
# between 10 and 11. All variants must respond, soles must stay put.
for x in 0 420 840; do
    [[ $(hash_region 6 420:410:$x:100) != "$(hash_region 8 420:410:$x:100)" ]]
    [[ $(hash_region 6 420:144:$x:900) == "$(hash_region 8 420:144:$x:900)" ]]
done
[[ $(hash_region 8 1260:178:0:0) == "$(hash_region 9 1260:178:0:0)" ]]
[[ $(hash_region 8 420:300:0:254) != "$(hash_region 9 420:300:0:254)" ]]
[[ $(hash_region 9 420:144:0:900) == "$(hash_region 10 420:144:0:900)" ]]
cmp 6.png 11.png
