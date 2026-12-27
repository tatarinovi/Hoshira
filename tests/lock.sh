#!/usr/bin/env bash
# Test only on a fresh headless compositor with a private Wayland socket.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    root=$(mktemp -d /tmp/sorae-lock.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config
    export XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset DISPLAY WAYLAND_SOCKET WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
    export QT_QUICK_BACKEND=software LIBGL_ALWAYS_SOFTWARE=1 XDG_CURRENT_DESKTOP=sorae
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 5 35 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/sorae-lock.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
echo 'hotkey-overlay { skip-at-startup; }' >"$HOME/config.kdl"
NIRI_BACKEND=headless niri -c "$HOME/config.kdl" >"$HOME/niri.log" 2>&1 & compositor=$!
trap 'kill "$compositor" 2>/dev/null || true' EXIT
export WAYLAND_DISPLAY=wayland-1
for _ in {1..100}; do
    if [[ -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]]; then break; fi
    sleep .1
done
[[ -S "$XDG_RUNTIME_DIR/niri.wayland-1.$compositor.sock" ]] || { cat "$HOME/niri.log"; exit 1; }
[[ -S "$XDG_RUNTIME_DIR/wayland-1" && -z ${WAYLAND_SOCKET:-} ]] || exit 2
export XDG_SESSION_ID=10
cp -r ui "$HOME/ui"
mkdir -m700 "$HOME/pam"
printf 'auth required pam_stress.so fail_1\n' >"$HOME/pam/sorae-test"
# Only the disposable copy uses the test PAM stack and a synthetic response.
sed -i '
s/config: "system-local-login"/configDirectory: Quickshell.env("HOME") + "\/pam"; config: "sorae-test"/
/id: form$/a\                Timer { interval: 450; running: form.canSubmit; onTriggered: { if (!root.accepting) return; const path = Quickshell.env("SORAE_LOCK_SHOT"); if (path && !root.problem) form.grabToImage(image=>{ image.saveToFile(path); form.submitted("fixture"); }); else form.submitted("fixture"); } }
s/username: root.link.account.username/username: "demo"/
s/avatar: root.link.account.avatar/avatar: ""/
s/layoutLabel: (root.link.desktop.*$/layoutLabel: "RU"/
' "$HOME/ui/services/SessionLock.qml"
grep -q 'config: "sorae-test"' "$HOME/ui/services/SessionLock.qml"
cat >"$HOME/ui/shell.qml" <<'QML'
import QtQuick
import Quickshell
import "services"

ShellRoot {
    CoreLink { id: core }
    SessionLock {
        id: lock
        link: core
        property bool denied: false
        onProblemChanged: if (secured && problem && !denied) {
            denied = true;
            console.log("DENIED");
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
trap 'kill "$shell" "$compositor" 2>/dev/null || true' EXIT
await_line() {
    for _ in {1..100}; do
        if grep -q "$1" "$HOME/log"; then return; fi
        if ! kill -0 "$shell" 2>/dev/null; then break; fi
        sleep .06
    done
    cat "$HOME/log"; exit 1
}
await_line "Configuration Loaded"
if [[ ${SORAE_TEST_LOGIND:-0} == 1 ]]; then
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
await_line DENIED
printf 'auth required pam_stress.so\n' >"$HOME/pam/sorae-test"
await_line LOCK_PASS
if grep -E 'ERROR|TypeError|ReferenceError|Unable to assign|Binding loop|fixture' "$HOME/log"; then exit 1; fi
echo LOCK_PASS
