#!/usr/bin/env bash
# Test only on a fresh virtual compositor with a private Wayland socket.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    root=$(mktemp -d /tmp/hoshira-lock.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config
    export XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset DISPLAY WAYLAND_SOCKET WAYLAND_DISPLAY NIRI_SOCKET SWAYSOCK I3SOCK SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
    export QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=hoshira
    # The nested compositor needs an EGL-capable parent and frame callbacks.
    # Pin software GL for the virtual job, including runners without DRM nodes.
    export XDG_SESSION_TYPE=wayland KWIN_COMPOSE=O2 GALLIUM_DRIVER=llvmpipe LP_NUM_THREADS=2
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 5 60 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-lock.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
echo 'hotkey-overlay { skip-at-startup; }' >"$HOME/config.kdl"
parent= compositor= shell=
cleanup() {
    local status=$?
    if (( status )); then
        for file in "$HOME/sway.log" "$HOME/niri.log" "$HOME/parent.log" "$HOME/log"; do
            if [[ -f "$file" ]]; then echo "=== $file ===" >&2; tail -n 100 "$file" >&2; fi
        done
    fi
    for pid in "$shell" "$compositor" "$parent"; do
        if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; fi
    done
    wait || true
}
trap cleanup EXIT
# CI needs a real ext-session-lock-v1 server, independent of nested EGL
# presentation and KWin's private lock protocol. Use no user startup file.
if [[ ${HOSHIRA_TEST_LOCK_SWAY:-${CI:-false}} == true || ${HOSHIRA_TEST_LOCK_SWAY:-0} == 1 ]]; then
    printf 'swaybg_command -\nxwayland disable\noutput * mode 1024x768\n' >"$HOME/sway.conf"
    WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman \
        sway -c "$HOME/sway.conf" >"$HOME/sway.log" 2>&1 & compositor=$!
    export SWAYSOCK="$XDG_RUNTIME_DIR/sway-ipc.$UID.$compositor.sock"
    for _ in {1..100}; do
        sockets=("$XDG_RUNTIME_DIR"/wayland-*)
        if [[ -S "$SWAYSOCK" && -S ${sockets[0]} ]]; then break; fi
        kill -0 "$compositor" 2>/dev/null || break
        sleep .1
    done
    [[ -S "$SWAYSOCK" && -S ${sockets[0]} && -z ${WAYLAND_SOCKET:-} ]] || exit 2
    export WAYLAND_DISPLAY="${sockets[0]##*/}"
    swaymsg -r -t get_outputs | jq -e 'map(select(.active and (.name | startswith("HEADLESS-")))) | length == 1'
else
    # Biri has a headless mode. For upstream Niri explicitly select nested winit.
    if [[ ${HOSHIRA_TEST_NESTED:-false} == true || ${HOSHIRA_TEST_NESTED:-0} == 1 ]]; then
        kwin_wayland --virtual --output-count 1 --socket lock-parent >"$HOME/parent.log" 2>&1 & parent=$!
        for _ in {1..100}; do
            [[ -S "$XDG_RUNTIME_DIR/lock-parent" ]] && break
            kill -0 "$parent" 2>/dev/null || break
            sleep .1
        done
        [[ -S "$XDG_RUNTIME_DIR/lock-parent" ]] || { cat "$HOME/parent.log"; exit 1; }
        WAYLAND_DISPLAY=lock-parent niri -c "$HOME/config.kdl" >"$HOME/niri.log" 2>&1 & compositor=$!
    else
        NIRI_BACKEND=headless niri -c "$HOME/config.kdl" >"$HOME/niri.log" 2>&1 & compositor=$!
    fi
    export WAYLAND_DISPLAY=wayland-1
    for _ in {1..100}; do
        if [[ -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]]; then break; fi
        kill -0 "$compositor" 2>/dev/null || break
        sleep .1
    done
    [[ -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]] || { cat "$HOME/niri.log"; exit 1; }
    [[ -S "$XDG_RUNTIME_DIR/wayland-1" && -z ${WAYLAND_SOCKET:-} ]] || exit 2
    export NIRI_SOCKET="$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock"
    niri msg --json outputs
fi
if [[ ${HOSHIRA_TEST_LOCK_HOTPLUG:-0} == 1 ]]; then
    [[ ${NIRI_SOCKET:-} == "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]]
    niri msg -j create-virtual-output --name LOCK-AUX --width 1920 --height 1080 --refresh-rate 60
fi
export XDG_SESSION_ID=10
cp -r ui "$HOME/ui"
mkdir -m700 "$HOME/pam"
# Keep the prompt, then return PAM_AUTH_ERR. pam_stress fail_1 returns
# PAM_PERM_DENIED, a service error rather than a wrong-password result.
printf 'auth required pam_stress.so\nauth required pam_deny.so\n' >"$HOME/pam/hoshira-test"
# Only the disposable copy uses the test PAM stack and a synthetic response.
sed -i '
s/config: "system-local-login"/configDirectory: Quickshell.env("HOME") + "\/pam"; config: "hoshira-test"/
/id: form$/a\                Timer { interval: 450; running: form.canSubmit && root.testAllowed; onTriggered: { if (!root.accepting || !root.testAllowed) return; const path = Quickshell.env("HOSHIRA_LOCK_SHOT"); if (path && !root.problem) form.grabToImage(image=>{ image.saveToFile(path); form.submitted("fixture"); }); else form.submitted("fixture"); } }
s/username: root.link.account.username/username: "demo"/
s/avatar: root.link.account.avatar/avatar: ""/
s/layoutLabel: (root.link.desktop.*$/layoutLabel: "RU"/
' "$HOME/ui/services/SessionLock.qml"
grep -q 'config: "hoshira-test"' "$HOME/ui/services/SessionLock.qml"
cat >"$HOME/ui/shell.qml" <<'QML'
import QtQuick
import Quickshell
import "services"
import Quickshell.Io

ShellRoot {
    CoreLink {
        id: core
        Component.onCompleted: preferences = {primary_output:"LOCK-AUX"}
    }
    IpcHandler {
        target: "lockTest"
        function ready(): string {
            if (!lock.secured || !lock.accepting || lock.forms.length !== 1 || !lock.prompt?.focus) return "";
            return lock.promptScreen.name;
        }
        function allow(): void { lock.testAllowed = true; }
    }
    SessionLock {
        id: lock
        link: core
        property bool denied: false
        property bool testAllowed: Quickshell.env("HOSHIRA_TEST_LOCK_HOTPLUG") !== "1"
        onLockingChanged: console.log("LOCKING", locking)
        onAcceptingChanged: console.log("PAM_ACCEPTING", accepting)
        onProblemChanged: {
            console.log("PAM_STATUS", problem);
            if (secured && problem && !denied) {
                if (problem !== "Проверьте пароль и раскладку") { Qt.exit(3); return; }
                denied = true;
                console.log("DENIED");
            }
        }
        onSecuredChanged: {
            if (secured) console.log("SECURE");
            else if (denied) { console.log("LOCK_PASS"); Qt.quit(); }
            else Qt.exit(2);
        }
    }
}
QML
quickshell -p "$HOME/ui" >"$HOME/log" 2>&1 & shell=$!
await_line() {
    for _ in {1..100}; do
        if grep -q "$1" "$HOME/log"; then return; fi
        if ! kill -0 "$shell" 2>/dev/null; then break; fi
        sleep .06
    done
    echo "Timed out waiting for: $1" >&2
    exit 1
}
await_line "Configuration Loaded"
if [[ ${HOSHIRA_TEST_LOGIND:-0} == 1 ]]; then
    [[ "$DBUS_SYSTEM_BUS_ADDRESS" == "$DBUS_SESSION_BUS_ADDRESS" ]]
    python3 - <<'DBUS'
import dbus, dbus.lowlevel, time
bus = dbus.SessionBus()
assert bus.request_name("org.freedesktop.login1") == 1
time.sleep(0.25)
for method in ("Unlock", "Lock"):
    signal = dbus.lowlevel.SignalMessage("/org/freedesktop/login1/session/_310", "org.freedesktop.login1.Session", method)
    bus.send_message(signal)
    bus.flush()
    time.sleep(0.1)
DBUS
else
    quickshell ipc --pid "$shell" call session lock
fi
await_line SECURE
if [[ ${HOSHIRA_TEST_LOCK_HOTPLUG:-0} == 1 ]]; then
    probe() { quickshell ipc --pid "$shell" call lockTest "$@"; }
    expect_prompt() {
        for _ in {1..40}; do
            if [[ $(probe ready) == "$1" ]]; then return; fi
            sleep .1
        done
        echo "Missing unique prompt on $1" >&2
        exit 1
    }
    expect_prompt LOCK-AUX
    niri msg -j remove-virtual-output LOCK-AUX
    expect_prompt HEADLESS-1
    niri msg -j create-virtual-output --name LOCK-AUX --width 1920 --height 1080 --refresh-rate 60
    expect_prompt LOCK-AUX
    probe allow
    echo LOCK_HOTPLUG_PASS
fi
await_line DENIED
printf 'auth required pam_stress.so\n' >"$HOME/pam/hoshira-test"
await_line LOCK_PASS
if grep -E 'ERROR|TypeError|ReferenceError|Unable to assign|Binding loop|fixture' "$HOME/log"; then exit 1; fi
echo LOCK_PASS
