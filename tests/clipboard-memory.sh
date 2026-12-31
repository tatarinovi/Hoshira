#!/usr/bin/env bash
# Run after cargo build. See docs/clipboard-memory.md for the interpretation of PSS.
set -euo pipefail

sample(){
    local label=$1 pid=$2
    printf '%s ' "$label"
    awk '/^(Pss|Pss_Anon|Pss_File|Private_Dirty|SwapPss):/{printf "%s%d ",$1,$2}' /proc/"$pid"/smaps_rollup
    printf 'FD:%s TH:%s\n' "$(ls -1 /proc/"$pid"/fd | wc -l)" "$(awk '/Threads:/{print $2}' /proc/"$pid"/status)"
}

if [[ ${1:-} != --session ]]; then
    target=$(realpath "${CARGO_TARGET_DIR:-target}")
    [[ -x $target/debug/hoshira ]] || { echo 'Run cargo build first' >&2; exit 2; }
    root=$(mktemp -d /tmp/hoshira-clipboard.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    clean=(env -i PATH=/usr/bin:/bin LANG=C.UTF-8 CARGO_TARGET_DIR="$target")
    case ${1:-fullhd} in
        fullhd) size=1920x1080 ;;
        4k|4k-control|4k-stream) size=3840x2160 ;;
        panels)
            # Reuse the virtual KWin session. Only replace its benchmark in the temporary copy.
            mkdir "$root/tests"
            cp -r ui "$root/"
            cp tests/{ui.sh,status.py} "$root/tests/"
            declare -f sample > "$root/tests/performance.inc"
            cat >>"$root/tests/performance.inc" <<'PANELS'
[[ $HOME == /tmp/hoshira-ui.* && $XDG_RUNTIME_DIR == "$HOME/run" ]]
export HOSHIRA_MOTION=0 HOSHIRA_PROFILE_GPU=0
sed -i '/^    LoginSync {/d;s/city: core.preferences.weather_city ?? ""/city: ""/' "$HOME/probe/shell.qml"
cat > "$HOME/cycle.inc" <<'QML'
    property int remaining: 0
    property int completed: 0
    IpcHandler {
        target: "lifetime-" + panel.displayName
        enabled: panel.top
        function run(count: int): void { panel.remaining = count; }
        function done(): bool { return !panel.remaining && !centerLoader.item && !inboxLoader.item }
        function count(): int { return panel.completed; }
    }
    Timer {
        interval: 40
        repeat: true
        running: panel.remaining > 0
        onTriggered: {
            if (center.opened || inbox.opened) {
                if ((center.opened && !centerLoader.item) || (inbox.opened && !inboxLoader.item))
                    throw Error("Missing panel content")
                center.close()
                inbox.close()
                panel.remaining--
                panel.completed++
            } else if (!center.visible && !inbox.visible && !centerLoader.item && !inboxLoader.item) {
                if (panel.completed % 2) inbox.present(control)
                else { center.present(control); center.controls.page = 6 }
            }
        }
    }
QML
sed -i -e '/^import Quickshell$/a import Quickshell.Io' -e "/^    id: panel$/r $HOME/cycle.inc" "$HOME/probe/layout/EdgePanel.qml"
start_core
"$bin" config set preferences '{"motion":0}' | jq -e '.ok'
log="$HOME/panels.log"
quickshell -p "$HOME/probe" >"$log" 2>&1 & ui_pid=$!
until_ok grep -q 'Configuration Loaded' "$log"
panel(){ quickshell ipc --pid "$ui_pid" call "lifetime-Virtual-$output" "$@"; }
ok(){ [[ $(panel done) == true ]]; }
sleep 2
sample before "$ui_pid"
total=0
for n in 6 12 24 24 24; do
  for output in 0 1; do
    panel run "$n"
    sleep .5
    until_ok ok
  done
  total=$((total+2*n))
  sleep .25
  sample "panels-$total" "$ui_pid"
done
sleep 10
sample idle10 "$ui_pid"
for output in 0 1; do [[ $(panel count) == 90 ]]; done
if grep -E 'ReferenceError|TypeError|Binding loop|Unable to assign|ERROR' "$log"; then exit 1; fi
stop "$ui_pid"
echo PANEL_PSS_PASS
PANELS
            (cd "$root" && "${clean[@]}" HOSHIRA_BENCHMARK=1 bash tests/ui.sh)
            exit
            ;;
        *) echo "Usage: $0 [fullhd|4k|4k-control|4k-stream|panels]" >&2; exit 2 ;;
    esac
    mkdir -m700 "$root/run"
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    "${clean[@]}" HOME="$root" XDG_RUNTIME_DIR="$root/run" XDG_CONFIG_HOME="$root/config" \
        XDG_CACHE_HOME="$root/cache" XDG_STATE_HOME="$root/state" XDG_DATA_HOME="$root/data" \
        QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=hoshira \
        timeout -k 5 180 dbus-run-session --config-file="$root/dbus.conf" -- \
        bash "$0" --session "$size" "${1:-fullhd}"
    exit
fi

[[ "$HOME" == /tmp/hoshira-clipboard.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
export HOSHIRA_TEST_BIN=$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")
echo 'hotkey-overlay { skip-at-startup; }' >"$HOME/config.kdl"
echo 'input { keyboard { xkb { layout "us,ru"; }; }; }' >>"$HOME/config.kdl"
NIRI_BACKEND=headless niri -c "$HOME/config.kdl" >"$HOME/niri.log" 2>&1 & compositor=$!
trap 'kill "$compositor" 2>/dev/null || true' EXIT
export WAYLAND_DISPLAY=wayland-1
for _ in {1..100}; do
    if [[ -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]]; then break; fi
    sleep .1
done
[[ -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]] || { cat "$HOME/niri.log"; exit 1; }
mkdir "$HOME"/{modules,services}
cp -r ui/{design,assets,i18n} "$HOME/"
cp ui/services/ClipboardService.qml "$HOME/services/"
cp ui/modules/ClipboardPanel.qml "$HOME/modules/"
sed -i '/id: thumb/a\                                objectName:"thumb"' "$HOME/modules/ClipboardPanel.qml"
cp tests/clipboard-memory.qml "$HOME/shell.qml"
batches=(1 4 10 15 20 25)
allocator=()
if [[ $3 == 4k-control ]]; then
    allocator=(MALLOC_TRIM_THRESHOLD_=131072 MALLOC_MMAP_THRESHOLD_=131072)
    batches=(1 4 10 15)
fi
env "${allocator[@]}" quickshell -p "$HOME/shell.qml" >"$HOME/log" 2>&1 & qs=$!
cleanup() {
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
}
trap cleanup EXIT
probe(){ quickshell ipc --pid "$qs" call loop "$@"; }
await(){
    local expected=$1 value
    for _ in {1..200}; do
        value=$(probe "$2" 2>/dev/null || true)
        if [[ $value == "$expected" ]]; then return; fi
        sleep .07
    done
    echo "Expected $expected, got $value" >&2
    tail -20 "$HOME/log" >&2
    exit 1
}
await 0 rows
sleep .7
echo "Profile: $3 ($2)"
sample empty "$qs"
frames=6
if [[ $3 == 4k-stream ]]; then frames=80; fi
ffmpeg -v error -f lavfi -i "testsrc=size=$2:rate=2" -frames:v "$frames" -threads 1 "$HOME/%d.png"
du -ch "$HOME"/*.png | tail -1
mkfifo "$HOME/control"
exec 8<>"$HOME/control"
offer(){
    "$HOSHIRA_TEST_BIN" clipboard image "$HOME/$1.png" <&8 >"$HOME/owner$1.log" &
    await "$1" newest
}
for i in {1..6}; do offer "$i"; done
await 6 rows
worker=$(for p in $(cat /proc/"$qs"/task/*/children); do
    if [[ $(cat /proc/"$p"/comm) == hoshira ]]; then echo "$p"; fi
done)
[[ $worker =~ ^[0-9]+$ ]] || { echo "Expected a single clipboard worker" >&2; exit 1; }
sample worker-initial "$worker"
baseline_fds=$(ls -1 "/proc/$worker/fd" | wc -l)
sample initial "$qs"
n=0
for size in "${batches[@]}"; do
    if [[ $3 == 4k-stream ]]; then
        for ((i=0; i<size; i++)); do
            if ((n)); then offer "$((n+6))"; fi
            probe run 1
            n=$((n+1))
            await "$n:$n:$n:false:false" state
        done
        echo "images=$((n+5)) rows=$(probe rows)"
        sample "worker-$n" "$worker"
    else
        probe run "$size"
        n=$((n+size))
        await "$n:$n:$n:false:false" state
    fi
    sleep .15
    sample "clips-$n" "$qs"
done
sample worker-saved "$worker"
rows=$(probe rows)
if [[ $3 == 4k-stream ]]; then [[ $rows == 50 ]]; else [[ $rows == 6 ]]; fi
sleep 10
sample idle10 "$qs"
sample worker-idle10 "$worker"
[[ $(ls -1 "/proc/$worker/fd" | wc -l) == "$baseline_fds" ]]
await "$rows" rows
# All six visible thumbnails and the enlarged image must load again.
probe run 1
n=$((n+1))
await "$n:$n:$n:false:false" state
await "$rows" rows
probe clear
await 0 rows
sleep 2
sample cleared "$qs"
sample worker-cleared "$worker"
if grep -E 'ReferenceError|TypeError|Binding loop|Unable to assign|ERROR' "$HOME/log"; then exit 1; fi
echo CLIP_PSS_PASS
