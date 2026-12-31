# Sourced only inside the disposable tests/ui.sh KWin and PipeWire session.
[[ $HOME == /tmp/hoshira-ui.* && $XDG_RUNTIME_DIR == "$HOME/run" ]]
export HOSHIRA_MOTION=0 HOSHIRA_PROFILE_GPU=0
cp tests/frame-guard.qml "$HOME/probe/"
timeout 10 quickshell -p "$HOME/probe/frame-guard.qml" >"$HOME/guard.log" 2>&1
grep FRAME_GUARD_PASS "$HOME/guard.log"
if grep -E 'ReferenceError|TypeError|Error:|Binding loop|Unable to assign' "$HOME/guard.log"; then exit 1; fi
sed -i '/^    LoginSync {/d;s/city: core.preferences.weather_city ?? ""/city: ""/' "$HOME/probe/shell.qml"
if [[ ${HOSHIRA_TEST_FOX_ACTIVE:-0} == 1 ]]; then
    # Fix only the controller input in this disposable UI, not system load.
    sed -i 's/cpu: root.media.cpu/cpu: 0.55/; /function rebuild() {/a\        if (root.active) console.log("FOX_FRAME");
' "$HOME/probe/modules/island/Fox.qml"
fi
# Count frames at the existing socket boundary, never print requests or replies.
sed -i '/^    function send(message: var,/a\        console.log("TEST_TX", message.op);
 /const message = JSON.parse(data);/a\                console.log("TEST_RX");
' "$HOME/probe/services/CoreLink.qml"
cat > "$HOME/cycle.inc" <<'QML'
    IpcHandler {
        target: "lifetime-" + panel.displayName
        enabled: panel.top
        function monitor(): void {
            center.present(control);
            center.controls.page = 6;
        }
        function notifications(): void { inbox.present(control) }
        function opened(): bool { return center.opened || inbox.opened }
        function dismiss(): void { center.close(); inbox.close(); }
        function unloaded(): bool { return !centerLoader.item && !inboxLoader.item }
    }
QML
sed -i -e '/^import Quickshell$/a import Quickshell.Io' -e "/^    id: panel$/r $HOME/cycle.inc" "$HOME/probe/layout/EdgePanel.qml"
start_core
log="$HOME/panels.log"
quickshell -p "$HOME/probe" >"$log" 2>&1 & ui_pid=$!
until_ok grep -q 'Configuration Loaded' "$log"
panel() { quickshell ipc --pid "$ui_pid" call "lifetime-Virtual-$output" "$@"; }
visible() { [[ $(panel opened) == true ]]; }
unloaded() { [[ $(panel unloaded) == true ]]; }
watchers() { [[ $("$bin" --json doctor | jq .core.watchers) == "$1" ]]; }
no_poll() {
    local before tx rx frames
    before=$(grep -c 'TEST_TX performance' "$log" || :)
    tx=$(grep -c TEST_TX "$log")
    rx=$(grep -c TEST_RX "$log")
    frames=$(grep -c FOX_FRAME "$log" || :)
    # Cgroups also include the test driver and virtual compositor.
    bash tools/profile.sh "$ui_pid" 4 | jq -c '{cpu_percent,pss_kib,threads,fds,voluntary_switches_per_second}'
    if [[ ${HOSHIRA_TEST_FOX_ACTIVE:-0} == 1 ]]; then
        frames=$(( $(grep -c FOX_FRAME "$log" || :) - frames ))
        echo "Fox rebuilds in 4s: $frames"
        # Test liveness and shutdown, without a machine-specific CPU threshold.
        if [[ ${1:-} == static ]]; then (( frames == 0 )); else (( frames > 0 )); fi
    fi
    echo "Idle IPC in 4s: sent $(( $(grep -c TEST_TX "$log") - tx )), received $(( $(grep -c TEST_RX "$log") - rx ))"
    [[ $before -eq $(grep -c 'TEST_TX performance' "$log" || :) ]]
}
until_ok watchers 1
sleep 1
echo "Initial"
no_poll
for batch in 1 2; do
    for pass in 1 2 3; do
        for output in 0 1; do
            for screen in monitor notifications; do
                panel "$screen"
                until_ok visible
                panel dismiss
                until_ok unloaded
            done
        done
    done
    echo "After $((batch * 12)) panels"
    no_poll
done
echo "Reduced motion, panels closed"
"$bin" config set preferences '{"motion":0}' | jq -e '.ok' >/dev/null
sleep 1
no_poll static
grep -q 'TEST_TX performance' "$log"
if grep -E 'ReferenceError|TypeError|Binding loop|Unable to assign|ERROR' "$log"; then exit 1; fi
stop "$ui_pid"
until_ok watchers 0
echo PANEL_LIFETIME_PASS
