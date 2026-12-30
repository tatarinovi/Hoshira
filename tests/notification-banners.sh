#!/usr/bin/env bash
# Private D-Bus, virtual scene and a temporary core. No desktop notifications escape.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    root=$(mktemp -d /tmp/hoshira-banners.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
    export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 2 40 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-banners.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
cleanup() {
    if (( $? )); then tail -n 40 "$HOME"/*.log; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
}
trap cleanup EXIT
cp -a ui "$HOME/"
cat >"$HOME/ui/test.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import "services"

ShellRoot {
    CoreLink { id: core }
    Notices { id: inbox; link: core }
    IpcHandler {
        target: "test"
        function cards(): string {return inbox.banners.map(card => card.summary).join(",")}
        function size(): int {return Object.keys(inbox.live).length}
        function clear(): void {inbox.clear()}
        function later(): void {inbox.snooze(inbox.banners[0].key, "15m")}
        function pause(value: bool): void {inbox.setBannerPaused(inbox.banners[0].key, value)}
        function visible(name: string, value: bool): void {inbox.setCenterVisible(name, value)}
        function dismiss(): void {inbox.dismiss(inbox.banners[0].key)}
        function invoke(): void {
            const key = inbox.banners[0].key;
            inbox.invoke(key, inbox.live[key].notice.actions[0]);
        }
    }
}
QML
bin=${CARGO_TARGET_DIR:-target}/debug/hoshira
"$bin" core >"$HOME/core.log" 2>&1 & core=$!
quickshell -p "$HOME/ui/test.qml" >"$HOME/probe.log" 2>&1 & shell=$!
call(){ quickshell ipc --pid "$shell" call test "$@"; }
ready(){ busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s org.freedesktop.Notifications |grep -q 'b true'; }
until_ok(){
    for ((i=0;i<55;i++)); do
        if "$@"; then return; fi
        sleep .04
    done
    echo "Timeout: $*" >&2
    call cards || true
    exit 1
}
cards(){ [[ $(call cards) == "$1" ]]; }
until_ok ready
"$bin" config get | jq -e '.config.preferences.banner_seconds==5' >/dev/null
notify-send -t 0 First
id=$(notify-send -p -t 0 Second)
notify-send -t 0 Third
notify-send -t 0 Fourth
until_ok cards Fourth,Third,Second
notify-send -r "$id" -t 0 Updated
until_ok cards Updated,Fourth,Third
[[ $(call size) == 4 ]]
call dismiss
until_ok cards Fourth,Third
call visible DP-1 true
call visible DP-2 true
call visible DP-1 false
notify-send -t 0 Hidden
until_ok cards ""
call visible DP-2 false
notify-send -t 0 Older
sleep .35
notify-send -t 1100 Paused
until_ok cards Paused,Older
call pause true
sleep 3.1
cards Paused,Older
sleep 2
until_ok cards Paused
call pause false
until_ok cards ""
"$bin" notifications list |jq -e '.notifications | length == 6' >/dev/null
notify-send -t 0 -A read=Прочитать Action >"$HOME/action.log" &
until_ok cards Action
call invoke
until_ok grep -q read "$HOME/action.log"
until_ok cards ""
notify-send -t 0 Remove
until_ok cards Remove
"$bin" config set do_not_disturb true >/dev/null
until_ok cards ""
notify-send -t 0 Quiet
until_ok cards ""
call clear
"$bin" config set do_not_disturb false >/dev/null
"$bin" config set preferences '{"persist_notifications":true}' >/dev/null
notify-send -t 0 -A read=Прочитать Later >"$HOME/later.log" &
until_ok cards Later
call later
until_ok cards ""
[[ $(call size) == 0 && ! -s "$HOME/later.log" ]]
history="$XDG_STATE_HOME/hoshira/notifications/history.json"
jq -e '.snoozed[0].summary=="Later" and .notifications==[]' "$history" >/dev/null
kill "$core"
wait "$core" || true
# Advance the test fixture only while the writer is stopped. Keep file mode 0600.
data=$(jq '.snoozed[0].remind_ms = (now * 1000 | floor) - 100' "$history")
printf '%s' "$data" >"$history"
"$bin" core >>"$HOME/core.log" 2>&1 &
until_ok cards Later
[[ $(call size) == 0 ]]
"$bin" notifications list | jq -e '.snoozed==[] and .unread_count==1 and (.notifications|length)==1 and (.notifications[0].reminder_pending|not)' >/dev/null
call pause true
call pause false
call dismiss
until_ok cards ""
kill "$shell"
wait "$shell" || true
if grep -E 'ERROR|TypeError|ReferenceError|Unable to assign|Binding loop' "$HOME/probe.log"; then exit 1;fi
echo NOTIFICATION_BANNERS_PASS

cp tests/notification-center.qml "$HOME/ui/center.qml"
timeout 14 quickshell -p "$HOME/ui/center.qml" 2>&1 | tee "$HOME/center.log"
grep -q NOTIFICATION_CENTER_PASS "$HOME/center.log"
! grep -E 'ERROR|TypeError|ReferenceError|Unable to assign|Binding loop|WARN scene' "$HOME/center.log"
