#!/usr/bin/env bash
# No network access. Only the isolated fake rawlinectl can be executed.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-throne.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/settings
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS THRONE_KEY THRONE_KEY_FILE
mkdir -m700 -p "$tmp/run" "$tmp/bin" "$tmp/settings/hoshira" "$tmp/.local/lib/hoshira"
mkdir "$tmp/services"
cp -r ui/i18n "$tmp/"
cp ui/services/Throne.qml "$tmp/services/"
cat > "$tmp/test.qml" <<'QML'
import QtQuick
import QtTest
import Quickshell
import "services"
ShellRoot {
    Throne { id: vpn }
    Timer {
        interval: 60
        running: true
        onTriggered: {
            try { test.check(); } catch (e) { console.error(e.stack); }
            Qt.quit();
        }
    }
    TestCase {
        id: test
        when: false
        function idle() { tryCompare(vpn, "busy", false); }
        function check() {
            const scenario = Quickshell.env("SCENARIO");
            vpn.refresh();
            idle();
            if (["missing", "insecure", "absent", "malformed", "badkey"].includes(scenario)) {
                verify(!vpn.available && !!vpn.error);
                compare(vpn.needsKey, ["missing","insecure","badkey"].includes(scenario));
                verify(!vpn.error.includes("do-not-log"));
            } else {
                verify(vpn.available && !vpn.active && !vpn.tunEnabled);
                vpn.toggle();
                vpn.toggle();
                idle();
                if (scenario === "picker") {
                    compare(vpn.choices.length, 2);
                    verify(!vpn.tunEnabled);
                    vpn.chooseProfile(99);
                    verify(!vpn.busy);
                    vpn.chooseProfile(42);
                    idle();
                }
                if (["conflict","empty","privileges"].includes(scenario)) {
                    verify(!vpn.active && !!vpn.error && !vpn.tunEnabled);
                    if (scenario === "privileges") verify(vpn.error.includes("отклонил TUN") && !vpn.error.includes("CAP_NET_ADMIN"));
                } else {
                    verify(vpn.active && vpn.tunEnabled && !vpn.error);
                    compare(vpn.profileName, "Helsinki");
                    vpn.setTunEnabled(false);
                    idle();
                    verify(vpn.active && !vpn.tunEnabled);
                    vpn.setTunEnabled(true);
                    idle();
                    verify(vpn.active && vpn.tunEnabled);
                    vpn.toggle();
                    idle();
                    verify(!vpn.active && vpn.tunEnabled);
                    compare(vpn.profileName, "");
                }
            }
            console.log("THRONE_PASS", scenario);
        }
    }
}
QML
cat > "$tmp/bin/rawlinectl" <<'MOCK'
#!/bin/sh
set -eu
[ "$THRONE_KEY_FILE" = "$XDG_CONFIG_HOME/hoshira/throne.key" ]
[ -z "${THRONE_KEY:-}" ]
[ "$1 $2 $3 $4" = "--addr 127.0.0.1:9095 --json --timeout" ]
shift 5
echo "$*" >>"$HOME/calls"
case "$SCENARIO" in
    badkey) echo "key is probably wrong do-not-log" >&2; exit 1;;
    malformed) echo "do-not-log"; exit 0;;
esac
state=idle tun=false last=7
if [ -f "$HOME/state.txt" ]; then read -r state tun < "$HOME/state.txt"; fi
if [ "$SCENARIO" = empty ] || [ "$SCENARIO" = picker ]; then last=-1; fi
case "$*" in
    status) ;;
    profiles)
        if [ "$SCENARIO" = picker ]; then echo '{"profiles":[{"id":7,"name":"A"},{"id":42,"name":"Helsinki"}]}'
        else echo '{"profiles":[]}'; fi
        exit 0 ;;
    "connect 42") [ "$tun" = true ]; state=running ;;
    "tun on") if [ "$SCENARIO" = privileges ]; then echo "needs_privileges" >&2; exit 1; fi; if [ "$SCENARIO" = conflict ]; then echo "tun_conflict" >&2; exit 1; fi; tun=true ;;
    "tun off") tun=false ;;
    "connect last") [ "$tun" = true ]; state=running ;;
    disconnect) state=idle ;;
    *) exit 3 ;;
esac
echo "$state $tun" > "$HOME/state.txt"
if [ "$SCENARIO" = pending ]; then
    case "$*" in
        "connect last") state=connecting ;;
        "tun on" | disconnect) state=stopping ;;
    esac
fi
printf '{"state":"%s","tun":%s,"last_profile_id":%s,"profile":{"name":"Helsinki"}}\n' "$state" "$tun" "$last"
MOCK
chmod 700 "$tmp/bin/rawlinectl"
for util in stat sh; do ln -s "$(command -v "$util")" "$tmp/bin/$util"; done
qs=$(command -v quickshell)
check(){
    : > "$tmp/calls"
    PATH="$tmp/bin" THRONE_KEY="do-not-log" SCENARIO="$1" /usr/bin/timeout 12 "$qs" -p "$tmp/test.qml" >"$tmp/session.log" 2>&1 || { cat "$tmp/session.log"; exit 1; }
    grep "THRONE_PASS $1" "$tmp/session.log" || { cat "$tmp/session.log"; exit 1; }
    if grep -E 'do-not-log|WARN scene|TypeError|Binding loop' "$tmp/session.log"; then exit 1; fi
}
mv "$tmp/bin/rawlinectl" "$tmp/client"
check absent
mv "$tmp/client" "$tmp/bin/rawlinectl"
check missing
[[ ! -s $tmp/calls ]]
echo test > "$tmp/settings/hoshira/throne.key"
chmod 644 "$tmp/settings/hoshira/throne.key"
check insecure
[[ ! -s $tmp/calls ]]
chmod 600 "$tmp/settings/hoshira/throne.key"
check badkey
check malformed
check empty
[[ $(cat "$tmp/calls") == $'status\nstatus\nprofiles' ]]
check picker
[[ $(cat "$tmp/calls") == $'status\nstatus\nprofiles\nstatus\ntun on\nconnect 42\ntun off\ntun on\ndisconnect' ]]
echo "idle false" > "$tmp/state.txt"
check privileges
check conflict
[[ $(cat "$tmp/calls") == $'status\nstatus\ntun on\nstatus' ]]
check normal
[[ $(cat "$tmp/calls") == $'status\nstatus\ntun on\nconnect last\ntun off\ntun on\ndisconnect' ]]
mv "$tmp/bin/rawlinectl" "$tmp/.local/lib/hoshira/rawlinectl"
echo "idle false" > "$tmp/state.txt"
check pending
[[ $(cat "$tmp/calls") == $'status\nstatus\ntun on\nstatus\nconnect last\nstatus\ntun off\ntun on\nstatus\ndisconnect\nstatus' ]]
