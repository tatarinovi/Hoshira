# This script runs only in the temporary output fixture in umbriel-memory.sh.
[[ $HOME == /tmp/hoshira-headless.* && $UMBRIEL_SOCKET == "$HOME/run/umbriel-wayland-0.sock" ]]
unset HOSHIRA_MOTION
change '{"motion":100,"auto_accent":true,"auto_tint":true}'
ffmpeg -v error -f lavfi -i "testsrc=size=3840x2160:rate=1" -frames:v 24 -threads 1 "$tmp/%d.png"
cat >"$tmp/front.inc" <<'QML'
    IpcHandler {
        target: "frame-" + desktop.outputName
        function current(): string {
            if (backdrop.transitioning || backdrop.nextFrame.source.toString() || backdrop.front.status !== Image.Ready)
                return "changing";
            return backdrop.front.source.toString().split("/").pop();
        }
    }
QML
sed -i -e '/^import QtQuick$/a import Quickshell.Io' -e "/^    id: desktop$/r $tmp/front.inc" "$tmp/ui/layout/DesktopWindow.qml"
cat >"$tmp/inputs.inc" <<'QML'
    Timer {
        id: tone
        interval: 33
        repeat: true
        property int phase: 0
        onTriggered: {
            phase++;
            const levels = Array.from({length:128}, (_,i) => 0.5 + 0.3 * Math.sin((phase+i) / 5));
            AudioHistory.frame = {volume:.52, spectrum:levels, waveform:levels};
        }
    }
    IpcHandler {
        target: "testDesk"
        function viewers(): int { return AudioHistory.viewers; }
        function edit(): void { deskTools.open("widgets", "HEADLESS-1"); }
        function close(): void { deskTools.page = ""; }
        function overview(): bool { return !!core.desktop?.overview; }
        function audio(on: bool): void {
            tone.running = on;
            if (!on) AudioHistory.frame = null;
        }
    }
QML
sed -i -e "/^    id: shell$/r $tmp/inputs.inc" "$tmp/ui/shell.qml"
sed -i -e '/target:"desktop"/a\        function editor():bool {return !!editorLoader.item}' "$tmp/ui/layout/DesktopTools.qml"
quickshell -p "$tmp/ui" >"$tmp/ui.log" 2>&1 & ui=$!
call() { quickshell ipc --pid "$ui" call "$@"; }
until_value() {
    local result expected=$1; shift
    for _ in {1..85}; do
        if result=$(call "$@" 2>/dev/null) && [[ $result == "$expected" ]]; then return; fi
        sleep .04
    done
    echo "Timeout $* expected $expected got $result"
    tail -15 "$tmp/ui.log"; return 1
}
snapshot() {
    local fields
    fields=$(awk '/^(Pss|Pss_Anon|Pss_Shmem|SwapPss):/{printf "%s%d ", $1,$2} /^Pss:/ || /^SwapPss:/ {s+=$2} END{printf "Pss+swap:%d",s}' /proc/"$ui"/smaps_rollup)
    local shared
    shared=$(awk '/^[0-9a-f]+-/{wl=$6~/^\/dev\/shm\/wlroots-/} /^Pss:/ && wl {s+=$2} END{print s+0}' /proc/"$ui"/smaps)
    echo "$1 $fields wlroots:$shared fd=$(ls -1 /proc/"$ui"/fd |wc -l) viewers=$(call testDesk viewers)"
}
idle() {
    local ticks start
    ticks=$(awk '{print $14+$15}' /proc/"$ui"/stat)
    start=$(cut -d' ' -f1 /proc/uptime)
    sleep 3
    awk -v time="$(cut -d' ' -f1 /proc/uptime)" -v start="$start" -v ticks="$ticks" -v hz="$(getconf CLK_TCK)" -v name="$1" '{printf "%s CPU %.2f%%\n",name,100*($14+$15-ticks)/hz/(time-start)}' /proc/"$ui"/stat
    snapshot "$1"
}
set_image() {
    "$cli" --json config set wallpapers "{\"*\":\"$tmp/$1.png\"}" >/dev/null
    for out in 1 2; do until_value "$1.png" "frame-HEADLESS-$out" current; done
}
ipc() { printf '%s\n' "$1" | socat - UNIX-CONNECT:"$UMBRIEL_SOCKET"; }
until_value dusk.png frame-HEADLESS-1 current
sleep 2
idle builtin
set_image 1
idle wallpaper
change '{"widgets":{"HEADLESS-1":[{"kind":"clock","show_seconds":true,"width":439,"height":245,"x":500,"y":300,"text":"","opacity":70}]}}'
sleep 1
idle clock
clock_and_spectrum='{"widgets":{"HEADLESS-1":[{"kind":"clock","show_seconds":true,"width":439,"height":245,"x":500,"y":300,"text":"","opacity":70},{"kind":"visualizer","visualizer_style":"curtain","full_width":true,"x":500,"y":1000,"width":640,"height":139,"opacity":0,"gradient":true,"text":""}]}}'
change "$clock_and_spectrum"
until_value 1 testDesk viewers
sleep 6
idle curtain
call testDesk audio true
sleep 1
idle playback
# Only manipulate the private headless compositor created by this test.
# A fullscreen client on either output must leave the other one running.
(
    visual='[{"kind":"visualizer","visualizer_style":"curtain","full_width":true,"x":500,"y":1000,"width":640,"height":139,"opacity":0,"gradient":true,"text":""}]'
    change "$(jq -nc --argjson v "$visual" '{widgets:{"HEADLESS-1":$v,"HEADLESS-2":$v,"QA-AUX":$v}}')"
    until_value 2 testDesk viewers
    cat > "$tmp/client.qml" <<'QML'
import QtQuick
import Quickshell
ShellRoot {
    FloatingWindow { visible: true; title: "Coverage probe"; color: "#193454"; implicitWidth: 520; implicitHeight: 480 }
}
QML
    quickshell -p "$tmp/client.qml" >"$tmp/client.log" 2>&1 & client=$!
    trap 'kill "$client" 2>/dev/null || true; wait "$client" || true' EXIT
    for _ in {1..80}; do
        if ipc '{"cmd":"windows"}' | jq -e 'any(.ok[]; .title=="Coverage probe")' >/dev/null; then break; fi
        sleep .06
    done
    umbriel msg window-toggle-fullscreen
    until_value 1 testDesk viewers
    ipc '{"cmd":"windows"}' | jq -e 'any(.ok[]; .title=="Coverage probe" and .fullscreen)' >/dev/null
    idle fullscreen
    # Close before changing topology. Umbriel may expose an existing
    # wallpaper when it rearranges workspaces for the additional output.
    kill "$client"
    wait "$client" || true
    trap - EXIT
    until_value 2 testDesk viewers
    for _ in {1..2}; do
        umbriel output-create QA-AUX 1280x720@60
        until_value 3 testDesk viewers
        "$cli" --json doctor | jq -e '.core.watchers==1' >/dev/null
        umbriel output-destroy QA-AUX
        until_value 2 testDesk viewers
    done
)
change "$clock_and_spectrum"
until_value 1 testDesk viewers
call testDesk audio false
sleep 7
idle silence
for i in {2..24}; do
    set_image "$i"
    if (( i % 4 == 0 )); then snapshot "image-$i"; fi
done
idle after-images
for i in {1..20}; do
    call testDesk edit
    until_value true desktop editor
    sleep .2
    call testDesk close
    until_value false desktop editor
    until_value 1 testDesk viewers
    if (( i % 5 == 0 )); then snapshot "editor-$i"; fi
done
idle after-editor
for i in {1..20}; do
    index=$((i % 2 + 1))
    ipc "{\"cmd\":\"action\",\"action\":\"workspace-switch\",\"workspace\":$index,\"output\":\"HEADLESS-1\"}" | jq -e 'has("ok")' >/dev/null
    sleep .3
    ipc '{"cmd":"workspaces"}' | jq -e --argjson index "$index" 'any(.ok[]; .output == "HEADLESS-1" and .index == $index and .active)' >/dev/null
    if (( i % 5 == 0 )); then snapshot "desktop-$i"; fi
done
idle after-workspaces
for i in {1..8}; do
    ipc '{"cmd":"action","action":"overview-open"}' | jq -e 'has("ok")' >/dev/null
    until_value true testDesk overview
    until_value 0 testDesk viewers
    sleep .4
    ipc '{"cmd":"action","action":"overview-close"}' | jq -e 'has("ok")' >/dev/null
    until_value false testDesk overview
    until_value 1 testDesk viewers
    sleep .4
    if ((i%2 == 0)); then snapshot "overview-$i"; fi
done
idle after-overview
change '{"widgets":{}}'
until_value 0 testDesk viewers
"$cli" --json config set wallpapers '{}' >/dev/null
for out in 1 2; do until_value dusk.png "frame-HEADLESS-$out" current; done
sleep 5
idle reset
# NetworkManager and PipeWire are intentionally absent in this session.
if grep -E 'ReferenceError|TypeError|Binding loop|Unable to assign|ERROR' "$tmp/ui.log" \
    | grep -vE 'quickshell.network.*Could not find an available backend|quickshell.service.pipewire.loop.*Failed to connect pipewire context'; then
    exit 1
fi
echo DESKTOP_CYCLE_PASS
