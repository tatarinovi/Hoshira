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
    unset PIPEWIRE_CONFIG_DIR PIPEWIRE_CONFIG_NAME DISPLAY WAYLAND_DISPLAY NIRI_SOCKET PIPEWIRE_REMOTE PIPEWIRE_CORE SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
    export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 3 35 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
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
ticks(){ awk '{print $14 + $15}' "/proc/$shell_pid/stat"; }
first=$(ticks); sleep 3
echo "Idle CPU ticks in 3s: $(( $(ticks) - first )) at $(getconf CLK_TCK) Hz"
ffmpeg -v error -f lavfi -i "sine=frequency=440:duration=5" -af "volume=0.45+0.44*sin(12*t)*sin(2*t):eval=frame,tremolo=f=4:d=1" "$HOME/signal.wav"
pw-play --target hoshira_test "$HOME/signal.wav" & source=$!
until_ok state "2:true:true:true:true"
until_ok monitors 1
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
if grep -E "TypeError|ReferenceError|Unable to assign|Binding loop|ERROR scene|recursive rearrange" "$HOME"/{levels,widgets,game}.log; then exit 1;fi
echo "VISUALIZER_PASS"
