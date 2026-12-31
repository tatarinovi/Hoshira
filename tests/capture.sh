#!/usr/bin/env bash
set -euo pipefail
if [[ ${1:-} != --session ]]; then
 root=$(mktemp -d /tmp/hoshira-capture.XXXXXXXX)
 trap 'rm -rf -- "$root"' EXIT
 export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data PIPEWIRE_RUNTIME_DIR=$root/run
 mkdir -m700 "$XDG_RUNTIME_DIR"
 unset UMBRIEL_SOCKET XDG_SESSION_DESKTOP PIPEWIRE_CONFIG_DIR PIPEWIRE_CONFIG_NAME DISPLAY WAYLAND_DISPLAY NIRI_SOCKET PIPEWIRE_REMOTE PIPEWIRE_CORE SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
 export XDG_CURRENT_DESKTOP=hoshira LIBGL_ALWAYS_SOFTWARE=1 QT_QUICK_BACKEND=software
 cat >"$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
 timeout -k 3 110 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
 exit
fi
[[ "$HOME" == /tmp/hoshira-capture.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
cleanup() {
 local status=$?
 if ((status)); then tail -n 16 "$HOME"/*.log; fi
 for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
 wait || true
}
trap cleanup EXIT
until_ok(){
 for ((i=0;i<80;i++)); do
    if "$@";then return;fi
    sleep .07
 done
 echo "Timeout $*";return 1
}
export PULSE_SERVER="unix:$XDG_RUNTIME_DIR/pulse/native"
mkdir -p "$XDG_CONFIG_HOME/pipewire/pipewire.conf.d"
cat >"$XDG_CONFIG_HOME/pipewire/pipewire.conf.d/hoshira.conf" <<'PW'
context.objects = [
 { factory = adapter args = { factory.name = support.null-audio-sink node.name = hoshira_test media.class = Audio/Sink audio.position = "FL,FR" } }
]
PW
pipewire >"$HOME/pw.log" 2>&1 &
until_ok test -S "$XDG_RUNTIME_DIR/pipewire-0"
wireplumber -p policy >"$HOME/wire.log" 2>&1 &
pipewire-pulse >"$HOME/pulse.log" 2>&1 &
until_ok test -S "$XDG_RUNTIME_DIR/pulse/native"
pactl load-module module-remap-source master=hoshira_test.monitor source_name=hoshira_mic
until_ok pactl set-default-source hoshira_mic
until_ok pactl set-default-sink hoshira_test
# Feed only the private null sink and its remapped microphone.
gst-launch-1.0 -q audiotestsrc is-live=true volume=0.1 ! audioconvert ! pulsesink device=hoshira_test >"$HOME/tone.log" 2>&1 &
kwin_wayland --virtual --width 1024 --height 768 --socket virtual >"$HOME/kwin.log" 2>&1 &
until_ok test -S "$XDG_RUNTIME_DIR/virtual"
export WAYLAND_DISPLAY=virtual
bin=${CARGO_TARGET_DIR:-target}/debug/hoshira
export HOSHIRA_CAPTURE_BIN=$(realpath "$bin")
mkdir -p "$HOME/probe/"{modules,services}
cp -r ui/{design,assets,i18n} "$HOME/probe/"
cp ui/services/CaptureService.qml "$HOME/probe/services/"
sed "s|\.\./ui/||g" tests/capture.qml >"$HOME/probe/shell.qml"
if [[ ${HOSHIRA_TEST_UMBRIEL:-0} == 1 ]]; then
 source tests/capture-umbriel.inc
 exit
fi
cat >"$HOME/niri.kdl" <<KDL
debug { dbus-interfaces-in-non-session-instances; }
hotkey-overlay { skip-at-startup; }
screenshot-path "$HOME/shot-%s.png"
KDL
niri -c "$HOME/niri.kdl" >"$HOME/niri.log" 2>&1 &
until_ok test -S "$XDG_RUNTIME_DIR/wayland-1"
export WAYLAND_DISPLAY=wayland-1
export NIRI_SOCKET=$(echo "$XDG_RUNTIME_DIR"/niri.wayland-1.*.sock)
quickshell -p "$HOME/probe" >"$HOME/probe.log" 2>&1 & ui=$!
ready() { niri msg --json focused-window | jq -e '.title=="Test"' >/dev/null; }
until_ok ready
sleep .5
"$bin" capture shot screen false |jq -e '.event=="requested"'
captured() { compgen -G "$HOME/shot-*.png" >/dev/null; }
until_ok captured
read -r cw ch < <(niri msg --json outputs | jq -r '.winit.logical | "\(.width) \(.height)"')
for bad in "wrong false 0 0 50 50 $cw $ch" "winit false 50 50 $cw 100 $cw $ch" "winit false 0 0 50 50 9999 $ch"; do
    read -ra invalid <<< "$bad"
    if "$bin" capture shot-region "${invalid[@]}" >"$HOME/rejected"; then exit 1; fi
    jq -e '(.ok|not) and (.error.code!=null)' "$HOME/rejected"
done
area=(winit false 31 280 351 141 "$cw" "$ch")
"$bin" capture shot-region "${area[@]}" |tee "$HOME/shot.log"
png=$(jq -er 'select(.event=="saved").path' "$HOME/shot.log")
[[ $png == "$HOME"/Pictures/Screenshots/Hoshira-*.png && $(stat -c '%a' "$png") == 600 ]]
ffprobe -v error -show_entries stream=codec_name,width,height -of json "$png" |jq -e '.streams[0] | .codec_name=="png" and .width==351 and .height==141'
# This part of the virtual screen is static. Verify every edge of the crop.
ffmpeg -v error -i "$HOME"/shot-*.png -vf "format=rgb24,crop=351:141:31:280" -frames:v 1 -f rawvideo "$HOME/reference.rgb"
ffmpeg -v error -i "$png" -pix_fmt rgb24 -frames:v 1 -f rawvideo "$HOME/region.rgb"
cmp "$HOME/reference.rgb" "$HOME/region.rgb"
# Wait for video frames rather than racing the first GStreamer registry scan.
mkfifo "$HOME/stop"
exec 3<>"$HOME/stop"
started() {
    local path
    path=$(head -1 "$HOME/record.log" | jq -er 'select(.event=="recording").path') || return 1
    [[ -s $path ]] && (( $(stat -c '%s' "$path") > 1024 ))
}
for source in winit @window area mic system both; do
    args=(record "$source" true)
    if [[ $source == area ]]; then args=(record-region "${area[@]}"); fi
    case "$source" in mic|system|both) args=(record-region "${area[@]}" "$source");; esac
    "$bin" capture "${args[@]}" <&3 3>&- >"$HOME/record.log" & recording=$!
    until_ok started
    if [[ $source == @window ]]; then
        niri msg --json casts | jq -e 'any(.[]; .is_active and .target.Window.id != null)'
    else
        niri msg --json casts | jq -e 'any(.[]; .is_active and .target.Output.name == "winit")'
    fi
    sleep .5
    echo stop >&3
    wait "$recording"
    video=$(tail -1 "$HOME/record.log" | jq -er 'select(.event=="saved").path')
    [[ $video == *.mkv ]]
    ffprobe -v error -show_entries stream=codec_name,width,height,avg_frame_rate -of json "$video" |jq -e '.streams[0] | .codec_name=="h264" and .width>0 and .height>0 and .avg_frame_rate=="30/1"'
    if [[ $source == area ]]; then
        ffprobe -v error -show_entries stream=width,height -of json "$video" |jq -e '.streams[0] | .width==350 and .height==140'
    fi
    codec=$(ffprobe -v error -select_streams a -show_entries stream=codec_name -of csv=p=0 "$video")
    case "$source" in mic|system|both) [[ $codec == opus ]];; *) [[ -z $codec ]];; esac
    [[ $(stat -c '%a' "$video") == 600 ]]
    niri msg --json casts |jq -e 'length==0'
done
exec 3>&-
panel() { quickshell ipc --pid "$ui" call captureTest "$@"; }
active() { [[ $(panel active) == true ]]; }
idle() { [[ $(panel busy) == false ]]; }
panel record 5
panel stop
until_ok idle
niri msg --json casts |jq -e 'length==0'
panel record 0
until_ok active
sleep 1.8
panel stop
until_ok idle
ffprobe -v error -show_entries stream=codec_name -of json "$(panel path)" |jq -e '.streams[0].codec_name=="h264"'
if grep -E "TypeError|ReferenceError|Unable to assign|Binding loop|ERROR|recursive rearrange" "$HOME/probe.log"; then exit 1; fi
niri msg output winit scale 1.25
scaled() { niri msg --json outputs |jq -e '.winit.logical.scale==1.25' >/dev/null; }
until_ok scaled
read -r sw sh < <(niri msg --json outputs | jq -r '.winit.logical | "\(.width) \(.height)"')
if "$bin" capture shot-region "${area[@]}" >"$HOME/stale"; then exit 1; fi
"$bin" capture shot-region winit false 31 280 351 141 "$sw" "$sh" |tee "$HOME/scaled.log"
scaled_png=$(jq -er 'select(.event=="saved").path' "$HOME/scaled.log")
ffprobe -v error -show_entries stream=codec_name,width,height -of json "$scaled_png" |jq -e '.streams[0] | .codec_name=="png" and .width>=437 and .width<=438 and .height>=174 and .height<=176'
echo 'Capture: Niri screenshot, regions, fractional scaling, output and window video OK'
# Exercise both UI entry points in the same private compositor.
niri msg output winit scale 1.0
normal_scale(){ niri msg --json outputs |jq -e ".winit.logical.scale==1" >/dev/null; }
until_ok normal_scale
"$bin" core >"$HOME/core.log" 2>&1 &
until_ok test -S "$XDG_RUNTIME_DIR/hoshira.sock"
# Observe all transitions, including transient ones, on the private compositor.
python3 - "$bin" "$cw" "$ch" <<'PYTEST'
import json, os, socket, subprocess, sys, time
with socket.socket(socket.AF_UNIX) as sock:
    sock.settimeout(4)
    sock.connect(os.environ["XDG_RUNTIME_DIR"] + "/hoshira.sock")
    sock.sendall(b'{"v":1,"op":"watch","desktop":true}\n')
    events = sock.makefile("rb")
    previous = None
    def next_count():
        global previous
        while True:
            state = json.loads(events.readline()).get("desktop")
            if state and state["active_casts"] != previous:
                previous = state["active_casts"]
                return previous
    def freeze():
        reply = subprocess.check_output([sys.argv[1],"capture","freeze","winit","false"],input=b"cancel\n")
        assert json.loads(reply.splitlines()[0])["event"] == "frozen"
    assert next_count() == 0
    freeze()
    with subprocess.Popen([sys.argv[1],"capture","record","winit","false"],
                          stdin=subprocess.PIPE,stdout=subprocess.PIPE) as video:
        assert json.loads(video.stdout.readline())["event"] == "recording"
        assert next_count() == 1
        freeze()
        time.sleep(.8)
        result, _ = video.communicate(b"stop\n", timeout=10)
        assert video.returncode == 0, result
    assert next_count() == 0
    sock.settimeout(.25)
    try:
        extra = next_count()
        raise AssertionError(("unexpected indicator transition", extra))
    except TimeoutError:
        pass
print("CAPTURE_INDICATOR_PASS")

def settings(ext, fps):
    patch = json.dumps({"recording":{"format":ext, "fps":fps}})
    subprocess.check_call([sys.argv[1], "config", "set", "preferences", patch], stdout=subprocess.DEVNULL)

def check_video(ext, fps, audio):
    settings(ext, fps)
    args = ["record", "@window", "false"] if fps == 24 else [
        "record-region", "winit", "false", "31", "280", "351", "141", *sys.argv[2:]]
    with subprocess.Popen([sys.argv[1], "capture", *args, audio],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE) as video:
        started = json.loads(video.stdout.readline())
        assert started["event"] == "recording", started
        if fps == 24:
            settings("mkv", 30)  # Changes apply only to the next recording.
        time.sleep(1.1)
        result, _ = video.communicate(None if fps == 24 else b"stop\n", timeout=10)
        assert video.returncode == 0, result
    saved = json.loads(result)
    path = saved["path"]
    assert saved["event"] == "saved" and path == started["path"] and path.endswith("." + ext)
    assert os.stat(path).st_mode & 0o777 == 0o600
    data = json.loads(subprocess.check_output(["ffprobe", "-v", "error", "-of", "json",
        "-show_entries", "format=format_name,duration:stream=codec_type,codec_name,avg_frame_rate,channels,sample_rate", path]))
    print(ext, fps, audio, data, flush=True)
    container = data["format"]
    name = "matroska" if ext == "mkv" else ext
    assert name in container["format_name"].split(",")
    # ffprobe lists both EBML formats for either one. Check the actual DocType.
    if ext != "mp4":
        with open(path, "rb") as f:
            assert name.encode() in f.read(128)
    assert 0.4 < float(container["duration"]) < 3
    streams = data["streams"]
    assert len(streams) == (1 if audio == "silent" else 2)
    v = next(s for s in streams if s["codec_type"] == "video")
    assert v["codec_name"] == ("vp8" if ext == "webm" else "h264")
    assert v["avg_frame_rate"] == f"{fps}/1"
    if audio != "silent":
        a = next(s for s in streams if s["codec_type"] == "audio")
        assert a["codec_name"] == ("aac" if ext == "mp4" else "opus")
        assert (a["channels"], a["sample_rate"]) == (2, "48000")
        pcm = subprocess.check_output(["ffmpeg", "-v", "error", "-xerror", "-i", path, "-f", "s16le", "-"])
        assert any(pcm), "silent audio track"

for ext in ("mkv", "mp4", "webm"):
    for fps, audio in [(24, "silent"), (30, "system"), (60, "both")]:
        check_video(ext, fps, audio)
settings("webm", 24)
PYTEST
kill "$ui"
wait "$ui" || true
cp -r ui "$HOME/desktop-test"
sed -i -e '/import QtQuick$/a import QtTest' -e '/id: tools$/r tests/region-probe.inc' "$HOME/desktop-test/layout/DesktopTools.qml"
sed -i '/target:"regionTest"/a\        function delayed():void {pickerLoader.item.delay=3; pickerLoader.item.microphone=true; pickerLoader.item.systemAudio=true; pickerLoader.item.confirm();}' "$HOME/desktop-test/layout/DesktopTools.qml"
sed -i -e '/^import QtQuick$/a import QtTest\nimport Quickshell.Io' -e '/id: island$/a\    TestCase { id: timerTest; when:false; function stop(){mouseClick(activity);tryVerify(()=>!!findChild(island,"activityAction") && island.progress===1);mouseClick(findChild(island,"activityAction"))} }\n    IpcHandler {target:"islandTimer";function label():string{return count.text;} function stop():void{timerTest.stop();}}' "$HOME/desktop-test/modules/island/DynamicIsland.qml"
HOSHIRA_DEV_RELOAD=1 quickshell -p "$HOME/desktop-test" >"$HOME/shell.log" 2>&1 & shell_pid=$!
shell_ready(){ grep -q 'Configuration Loaded' "$HOME/shell.log" && "$bin" doctor |jq -e '.core.watchers>0' >/dev/null; }
until_ok shell_ready
capture(){
    sleep .35
    niri msg action screenshot-screen --send-notification false --show-pointer false --path "$HOME/$1.png"
    until_ok test -s "$HOME/$1.png"
    cp "$HOME/$1.png" "$HOSHIRA_TEST_SHOTS/"
}
sleep .6
source tests/region.inc
"$bin" config set preferences '{"recording":{"format":"mp4","fps":60}}' >/dev/null
action record
until_ok state record
sleep .25
probe select
probe delayed
until_ok state ""
counting(){ niri msg layers |grep -q hoshira-countdown; }
until_ok counting
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture countdown;fi
until_ok recording
if counting; then exit 1;fi
island_timer(){ quickshell ipc --pid "$shell_pid" call islandTimer "$@"; }
ticking(){ [[ $(island_timer label) == *00:01* ]]; }
until_ok ticking
if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then capture island-timer;fi
island_timer stop
until_ok saved mp4
[[ $(probe offer) == 'Копия до 20 МБ' ]]
ffprobe -v error -select_streams a -show_entries stream=codec_name -of csv=p=0 "$(probe saved)" |grep -qx aac
probe compress
fits(){ [[ $(probe message) == 'Оригинал уже укладывается в лимит' ]]; }
until_ok fits
echo 'Capture: countdown, island timer, stop by click and mixed audio OK' 
if grep -E "TypeError|ReferenceError|Unable to assign|Binding loop|ERROR scene|recursive rearrange" "$HOME/shell.log"; then exit 1;fi
