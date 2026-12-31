# Sourced inside tests/umbriel-memory.sh or niri-cpu.sh, never on the host.
[[ $HOME == /tmp/hoshira-headless.* && $XDG_RUNTIME_DIR == "$HOME/run" ]]
if [[ $XDG_CURRENT_DESKTOP == Umbriel ]]; then
    [[ $UMBRIEL_SOCKET == "$HOME/run/umbriel-wayland-0.sock" ]]
    layer_names() { printf '{"cmd":"layers"}\n' | socat - UNIX-CONNECT:"$UMBRIEL_SOCKET" | jq '[.ok[].namespace]'; }
else
    [[ $NIRI_BACKEND == headless && $NIRI_SOCKET == "$HOME/run/niri.wayland-1.$server.sock" ]]
    layer_names() { niri msg -j layers | jq '[.[].namespace]'; }
fi
seconds=${2:-15}
[[ $seconds =~ ^([5-9]|[1-5][0-9]|60)$ ]] || exit 2
case ${4:-default} in
    default) ;;
    software) export QT_QUICK_BACKEND=software HOSHIRA_PROFILE_GPU=0 ;;
    *) exit 2 ;;
esac
change '{"motion":100}'
scene=${5:-empty}
if [[ $scene == widgets ]]; then
    if [[ $XDG_CURRENT_DESKTOP == Umbriel ]]; then output=HEADLESS-1; else output=FIRST; fi
    change "$(jq -nc --arg out "$output" '{widgets:{($out):[
        {kind:"clock",show_seconds:true,width:439,height:245,x:500,y:300,text:"",opacity:70},
        {kind:"visualizer",visualizer_style:"curtain",full_width:true,x:500,y:1000,width:640,height:139,opacity:0,gradient:true,text:""}
    ]}}')"
elif [[ $scene != empty ]]; then
    exit 2
fi
log=$tmp/cpu.log
trap 'if [[ $? != 0 ]]; then tail -20 "$log"; fi; stop_ui; cleanup' EXIT
for file in EdgePanel DesktopWindow WidgetWindow; do
    case $file in
        EdgePanel) owner=panel; kind='panel.top ? "top" : "bottom"' ;;
        DesktopWindow) owner=desktop; kind='"desktop"' ;;
        WidgetWindow) owner=desktop; kind='"input"' ;;
    esac
    cat > "$tmp/swap" <<EOF
    Connections {
        target: $owner.contentItem.Window.window
        function onFrameSwapped() { console.log("BENCH_SWAP", $kind) }
    }
EOF
    sed -i "/^    id: $owner$/r $tmp/swap" "$tmp/ui/layout/$file.qml"
done
sed -i '/^    function send(message: var,/a\        console.log("BENCH_TX");
 /const message = JSON.parse(data);/a\                console.log("BENCH_RX");
' "$tmp/ui/services/CoreLink.qml"
cat > "$tmp/probe" <<'QML'
    Timer {
        id: tone
        interval: 33
        repeat: true
        property int tick: 0
        onTriggered: {
            tick++;
            const data = Array.from({length:128}, (_,i) => .5 + .3 * Math.sin((tick+i)/5));
            AudioHistory.frame = {volume:.52, spectrum:data, waveform:data};
        }
    }
    IpcHandler {
        target: "cpuProbe"
        function load(busy: bool): bool {
            sharedMedia.testLoad = busy ? 0.55 : 0;
            return core.ready && !core.needsUpdate;
        }
        function play(): bool {
            tone.start();
            return AudioHistory.viewers === 1;
        }
    }
QML
sed -i "/^    id: shell$/r $tmp/probe" "$tmp/ui/shell.qml"
sed -i '/^        id: sharedMedia$/a\        property real testLoad: 0
' "$tmp/ui/shell.qml"
sed -i 's/cpu: root.media.cpu/cpu: root.media.testLoad/; /function rebuild() {/a\        if (root.active) console.log("BENCH_STEP");
 /onPaint: {/a\            console.log("BENCH_PAINT");
' "$tmp/ui/modules/island/Fox.qml"
QSG_INFO=1 quickshell -p "$tmp/ui" >"$log" 2>&1 & ui=$!
sleep 5
call() { quickshell ipc --pid "$ui" call "$@"; }
[[ $(call cpuProbe load false) == true ]]
grep -m 2 -E '(GL_RENDERER|GL_VENDOR|[Ll]oading backend)' "$log" || :
layer_names | jq -e '
    . as $n | ["hoshira-wallpaper","hoshira-widgets","quickshell"]
    | all(. as $name | [$n[] | select(. == $name)] | length == 2)' >/dev/null
phases=(rest walk)
if [[ $scene == widgets ]]; then phases+=(spectrum); fi
for phase in "${phases[@]}"; do
    case $phase in
        rest) [[ $(call cpuProbe load false) == true ]] ;;
        walk) [[ $(call cpuProbe load true) == true ]] ;;
        spectrum) [[ $(call cpuProbe play) == true ]] ;;
    esac
    sleep 3
    "$cli" --json doctor | jq -ce '.core | select(.watchers==1) | {ui_api,niri,biri:.capabilities.biri_effects,watchers}'
    start=$(wc -l <"$log")
    stats=$(bash tools/profile.sh "$ui" "$seconds")
    tail -n "+$((start+1))" "$log" | awk '
        /BENCH_SWAP top/ {top++} /BENCH_SWAP bottom/ {bottom++}
        /BENCH_SWAP desktop/ {desk++} /BENCH_SWAP input/ {input++}
        /BENCH_STEP/ {step++} /BENCH_PAINT/ {paint++}
        /BENCH_TX/ {tx++} /BENCH_RX/ {rx++}
        END {print top+0,bottom+0,desk+0,input+0,step+0,paint+0,tx+0,rx+0}
    ' >"$tmp/counts"
    read -r top bottom desk input step paint tx rx <"$tmp/counts"
    jq -c --arg phase "$phase" --arg scene "$scene" --argjson counts "[$top,$bottom,$desk,$input,$step,$paint,$tx,$rx]" '
        . + {scene:$scene,phase:$phase,top_fps_per_output:($counts[0]/2/.seconds),
            swaps:{top:$counts[0],bottom:$counts[1],desktop:$counts[2],input:$counts[3]},
            steps:$counts[4],paints:$counts[5],core_tx:$counts[6],core_rx:$counts[7]}
        | del(.cgroup_processes, .cgroup_memory_bytes)
    ' <<<"$stats"
    (( top > 0 && step > 0 && paint > 0 ))
    # A still wallpaper and a transparent input surface must not animate
    # at the pace of the island. Allow a single incidental swap per output.
    (( input <= 2 ))
    if [[ $scene == empty ]]; then (( desk <= 2 ))
    elif [[ $phase == spectrum ]]; then (( desk > seconds * 5 ))
    else (( desk > 0 && desk <= seconds + 3 )); fi
done
if grep -E 'ReferenceError|TypeError|Binding loop|Unable to assign|ERROR' "$log" |
    grep -vE 'quickshell.network.*Could not find an available backend|quickshell.service.pipewire.loop.*Failed to connect pipewire context'; then exit 1; fi
echo DESKTOP_CPU_PASS
