#!/usr/bin/env bash
# Synthetic tone inside a private PipeWire server. Never play on the user's sink.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    export HOSHIRA_TEST_BINARY="${CARGO_TARGET_DIR:-$PWD/target}/debug/hoshira"
    [[ -x "$HOSHIRA_TEST_BINARY" ]] || { echo "Run cargo build first"; exit 1; }
    root=$(mktemp -d /tmp/hoshira-visualizer.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data PIPEWIRE_RUNTIME_DIR=$root/run
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset PIPEWIRE_CONFIG_DIR PIPEWIRE_CONFIG_NAME DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET PIPEWIRE_REMOTE PIPEWIRE_CORE SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION XDG_SESSION_DESKTOP XDG_CURRENT_DESKTOP
    export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 3 55 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-visualizer.* && "$PIPEWIRE_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
cleanup() {
    local status=$?
    if ((status)); then tail -n 16 "$HOME"/*.log; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
}
trap cleanup EXIT
mkdir -p "$XDG_CONFIG_HOME/pipewire/pipewire.conf.d"
cat > "$XDG_CONFIG_HOME/pipewire/pipewire.conf.d/hoshira-test.conf" <<'PW'
context.objects = [
    { factory = adapter args = {
        factory.name = support.null-audio-sink
        node.name = hoshira_test
        media.class = Audio/Sink
        audio.position = "FL,FR"
    } }
]
PW
until_ok(){
    for ((i=0;i<80;i++)); do
        if "$@";then return;fi
        sleep .08
    done
    echo "Timeout $*";return 1
}
pipewire >"$HOME/audio.log" 2>&1 &
until_ok test -S "$PIPEWIRE_RUNTIME_DIR/pipewire-0"
wireplumber -p policy >"$HOME/policy.log" 2>&1 &
cp -r ui "$HOME/test"
cp tests/{widgets,visualizer,desktop-save,game-outputs}.qml "$HOME/test/"
timeout 8 quickshell -p "$HOME/test/widgets.qml" >"$HOME/widgets.log" 2>&1
grep WIDGET_PASS "$HOME/widgets.log"
timeout 8 quickshell -p "$HOME/test/game-outputs.qml" >"$HOME/game.log" 2>&1
grep GAME_OUTPUTS_PASS "$HOME/game.log"
for pass in write read; do
    "$HOSHIRA_TEST_BINARY" core >"$HOME/core.log" 2>&1 & core=$!
    until_ok test -S "$XDG_RUNTIME_DIR/hoshira.sock"
    scale=1
    if [[ $pass == read ]]; then scale=1.25; fi
    QT_SCALE_FACTOR=$scale HOSHIRA_TEST_PHASE=$pass timeout 10 quickshell -p "$HOME/test/desktop-save.qml" >"$HOME/save.log" 2>&1
    grep SAVE_PASS "$HOME/save.log"
    kill "$core"
    wait "$core" || true
done
quickshell -p "$HOME/test/visualizer.qml" >"$HOME/levels.log" 2>&1 & shell_pid=$!
probe(){ quickshell ipc --pid "$shell_pid" call levels "$@"; }
state(){ [[ $(probe state 2>/dev/null) == "$1" ]]; }
# Inspect only the private server. Two views must share one monitor.
monitors(){ [[ $(pw-cli ls Node | awk '/media.class = "Stream\/Input\/Audio"/{n++} END{print n+0}') == "$1" ]]; }
until_ok state "2:true:false:false:false"
until_ok monitors 0
ticks(){ awk '{print $14 + $15}' "/proc/$1/stat"; }
# Follow only this fixture's process tree, including children started on a worker thread.
child(){
    local pid
    for pid in $(cat /proc/"$1"/task/*/children); do
        if [[ -f /proc/$pid/comm && $(cat "/proc/$pid/comm") == "$2" ]]; then
            echo "$pid"
        fi
    done
}
capture_pids(){
    recorder=$(child "$shell_pid" pw-record)
    [[ $recorder =~ ^[0-9]+$ ]]
    analyser=$(child "$recorder" hoshira)
    [[ $analyser =~ ^[0-9]+$ ]]
}
capture_stopped(){
    until_ok monitors 0
    until_ok test ! -e "/proc/$recorder"
    until_ok test ! -e "/proc/$analyser"
}
sample(){
    [[ $1 == idle || ${HOSHIRA_VISUALIZER_PROFILE:-0} == 1 ]] || return 0
    local start end first last
    sleep .4
    first=$(probe frames)
    start=$(ticks "$shell_pid")
    sleep 3
    end=$(ticks "$shell_pid")
    last=$(probe frames)
    printf '%s: %d CPU ticks in 3s at %s Hz, %d FFT frames, sources %s\n' \
        "$1" "$((end - start))" "$(getconf CLK_TCK)" "$((last - first))" "$(probe sources false)"
}
duration=9
if [[ ${HOSHIRA_VISUALIZER_PROFILE:-0} == 1 ]]; then duration=20; fi
sample idle
ffmpeg -v error -f lavfi -i "sine=frequency=440:duration=$duration" -af "volume=0.45+0.44*sin(12*t)*sin(2*t):eval=frame,tremolo=f=4:d=1" "$HOME/signal.wav"
pw-play --target hoshira_test "$HOME/signal.wav" & source=$!
until_ok state "2:true:true:true:true"
until_ok monitors 1
capture_pids
sample one
probe second true
until_ok state "4:true:true:true:true"
until_ok monitors 1
sample two
probe previews true
until_ok state "4:true:true:true:true"
sample gallery
sources=$(probe sources true)
[[ $(probe thumbnails) == 14 ]]
before=$(probe frames)
advanced(){ (( $(probe frames) >= before + 5 )); }
until_ok advanced
updates=$(probe updates)
echo "Inactive spectrum updates: $updates"
probe previews false
probe close
until_ok state "2:true:true:true:true"
[[ $(child "$shell_pid" pw-record) == "$recorder" ]]
[[ $(child "$recorder" hoshira) == "$analyser" ]]
probe second false
until_ok state "0:false:false:false:false"
capture_stopped
sample hidden
[[ $sources == "2:2:0" && $updates == 0 ]] || { echo "Unexpected FFT subscribers: $sources"; exit 1; }
probe reopen
until_ok state "2:true:true:true:true"
probe second true
until_ok state "4:true:true:true:true"
capture_pids
probe suspend true
until_ok state "0:false:false:false:false"
capture_stopped
[[ $(probe sources false) == "0:0:0" ]]
probe suspend false
until_ok state "4:true:true:true:true"
until_ok monitors 1
probe second false
until_ok state "2:true:true:true:true"
probe game true false
until_ok state "2:true:true:true:true"
probe game false true
until_ok state "0:false:false:false:false"
until_ok monitors 0
probe game false false
until_ok state "2:true:true:true:true"
until_ok monitors 1
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then
    sleep 2.8
    probe shot "$HOSHIRA_TEST_SHOTS/visualizer.png"
fi
probe hide
until_ok state "0:false:false:false:false"
until_ok monitors 0
probe reveal
until_ok state "2:true:true:true:true"
until_ok monitors 1
wait "$source"
until_ok state "2:true:false:false:false"
until_ok monitors 0
probe hide
until_ok state "0:false:false:false:false"
until_ok monitors 0
# The monitor and analyser must also stop if Quickshell exits during playback.
pw-play --target hoshira_test "$HOME/signal.wav" &
probe reveal
until_ok state "2:true:true:true:true"
capture_pids
probe finish
wait "$shell_pid"
capture_stopped
if grep -E "TypeError|ReferenceError|Unable to assign|Binding loop|ERROR scene|recursive rearrange" "$HOME"/{levels,widgets,game}.log; then exit 1;fi
echo "VISUALIZER_PASS"
