#!/usr/bin/env bash
# Two virtual outputs, no user files or real display. Simulate a slow 3D helper.
set -euo pipefail
source tests/umbriel-headless.inc </dev/null
export QT_QPA_PLATFORM=wayland LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=Umbriel
cp -r ui "$tmp/"
cat > "$tmp/ui/assets/naomi/hoshira-naomi-3d" <<'HELPER'
#!/usr/bin/env bash
while read -r frame; do
    echo "$frame" >> "$HOME/frames"
    if [[ -f $HOME/render && ! -f $HOME/sent ]]; then
        touch "$HOME/sent"
        echo ready
    fi
done
HELPER
chmod +x "$tmp/ui/assets/naomi/hoshira-naomi-3d"
# Expose observations only in the private copy.
cat > "$tmp/probe" <<'QML'
    IpcHandler {
        target: "probe"
        function state(): string {
            return JSON.stringify({loading: cosmos.active, progress: cosmos.progress,
                complete: finished, smooth: intermediate, early: earlyFade, flat: naomi.actor !== null, entered: naomi.entered,
                reveal: naomi.reveal, screens: Quickshell.screens.length});
        }
        property bool intermediate: false
        property bool earlyFade: false
        readonly property real shown: cosmos.displayed
        onShownChanged: if (shown > 0 && shown < 1 && shown < cosmos.progress) intermediate = true
        readonly property real opacityProbe: cosmos.fade
        onOpacityProbeChanged: if (cosmos.active && opacityProbe < 1 && shown < 1) earlyFade = true
        property bool finished: false
        readonly property bool completed: cosmos.complete
        onCompletedChanged: if (completed) finished = true
    }
QML
sed -i "/id: shell$/r $tmp/probe" "$tmp/ui/shell.qml"
timeout 20 quickshell -p "$tmp/ui" >"$tmp/ui.log" 2>&1 & client=$!
stop_client() {
    kill "$client" 2>/dev/null || true
    wait "$client" || true
}
trap 'stop_client; cleanup' EXIT
read_state() { quickshell ipc -p "$tmp/ui" call probe state; }
expect() {
    for _ in {1..80}; do
        if read_state 2>/dev/null | jq -es "last | $1" >/dev/null 2>/dev/null; then return; fi
        sleep .05
    done
    tail -20 "$tmp/ui.log"; read_state; exit 1
}
expect '.loading and .progress==0 and .screens==2'
start_core
change '{"privacy":{"naomi":false},"naomi_enabled":true,"naomi_3d":{"enabled":true}}'
expect '.complete and .smooth and (.early|not) and .loading==false and .flat==false and .entered==false and .reveal==0'
for _ in {1..60}; do [[ -s $tmp/frames ]] && break; sleep .05; done
test -s "$tmp/frames" || { read_state; tail -9 "$tmp/ui.log"; exit 1; }
touch "$tmp/render"
change '{"naomi_scale":110}'
expect '.loading==false and .flat==false and .entered and .reveal==1'
jq -se 'any(.[]; .frame.reveal>0 and .frame.reveal<1)' "$tmp/frames"
change '{"naomi_3d":{"enabled":false}}'
expect '.flat and .entered'
kill "$core"; wait "$core" || true; core=
expect '.loading==false and .progress==0'
stop_client
trap cleanup EXIT
if grep -E 'ERROR qml|Binding loop|Unable to assign|ReferenceError|TypeError' "$tmp/ui.log"; then exit 1; fi
echo COSMOS_PASS
