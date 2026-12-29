#!/usr/bin/env bash
# No system bus, no real identity lookup, no password prompt.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-account.XXXXXXXX)
cleanup() {
    if [[ -n ${core:-} ]]; then
        kill "$core" 2>/dev/null || true
        wait "$core" || true
    fi
    rm -rf -- "$home"
}
trap cleanup EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
mkdir -m700 "$XDG_RUNTIME_DIR" "$home/bin"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$home/unavailable"
export USER=fixture LOGNAME=fixture
cp -a ui "$home/"
cp ui/assets/dusk.png "$home/Profile #1.png"
cat > "$home/bin/id" <<'STUB'
#!/bin/sh
if [ "$1" = -un ]; then echo fixture; else echo 9911; fi
STUB
cat > "$home/bin/hostname" <<'STUB'
#!/bin/sh
echo example-host
STUB
cat > "$home/bin/busctl" <<'STUB'
#!/bin/sh
case "$*" in
    *"get-property org.freedesktop.Accounts /org/freedesktop/Accounts/User9911 org.freedesktop.Accounts.User IconFile")
        printf '{"type":"s","data":"%s/Profile #1.png"}\n' "$HOME" ;;
    *) touch "$HOME/unexpected"; exit 1 ;;
esac
STUB
cat > "$home/bin/kcmshell6" <<'STUB'
#!/bin/sh
touch "$HOME/unexpected"
exit 1
STUB
chmod +x "$home/bin/"*
export PATH="$home/bin:$PATH"
cat >"$home/ui/test.qml" <<'QML'
import QtQuick
import Quickshell
import "services"
import "settings"
import "settings/Navigation.js" as Nav
ShellRoot {
    CoreLink { id: core }
    Window {
        visible: true
        width: 650
        height: 500
        Account { width: parent.width; link: core }
        Timer {
            running: true
            interval: 100
            repeat: true
            onTriggered: {
                if (!core.ready || core.account.busy || !core.account.hostname) return;
                if (core.account.username !== "fixture" || core.account.hostname !== "example-host"
                        || !decodeURIComponent(core.account.avatar.toString()).endsWith("Profile #1.png")
                        || Nav.account !== 15 || Nav.order.includes(15)
                        || Nav.find("аватар", false).some(row => row[0] === Nav.account)
                        || Nav.find("пароль", true).some(row => row[0] === Nav.account)) Qt.exit(2);
                else { console.log("ACCOUNT_PASS"); Qt.quit(); }
            }
        }
    }
}
QML
"${CARGO_TARGET_DIR:-target}/debug/hoshira" core & core=$!
timeout 10 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/test.log"
grep -q ACCOUNT_PASS "$home/test.log"
[[ ! -e "$home/unexpected" ]]
if grep -E 'ERROR|WARN' "$home/test.log"; then exit 1; fi
