#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-quick-net.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset WAYLAND_DISPLAY DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
mkdir "$tmp/modules" "$tmp/bin"
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$tmp/missing" PATH="$tmp/bin:$PATH"
cp ui/services/Sakura.qml "$tmp/modules/"
cat > "$tmp/bin/systemctl" <<'MOCK'
#!/bin/sh
set -eu
case "$*" in
    "--system show --property=Id,LoadState,ActiveState sakura.service ngatetun.service")
        for unit in sakura.service ngatetun.service; do
        echo Id=$unit
        echo LoadState=loaded
        if test -f "$HOME/off"; then echo ActiveState=inactive; else echo ActiveState=active; fi
        echo
        done;;
    "--system stop sakura.service ngatetun.service") touch "$HOME/off";;
    "--system start sakura.service ngatetun.service")
        if ! test -f "$HOME/denied"; then touch "$HOME/denied"; exit 1; fi
        rm "$HOME/off";;
    *) exit 2;;
esac
MOCK
chmod +x "$tmp/bin/systemctl"
cp -r ui/design ui/i18n ui/assets "$tmp/"
cp ui/modules/{NetworkQuickPage,BluetoothQuickPage,SoundPage,PanelIcon}.qml "$tmp/modules/"
cp tests/network-quick.qml "$tmp/test.qml"
timeout 12 quickshell -p "$tmp/test.qml" 2>&1 | tee "$tmp/output"
grep NETWORK_QUICK_PASS "$tmp/output"
if grep -E 'ERROR|WARN scene|TypeError|Binding loop|Unable to assign' "$tmp/output"; then exit 1; fi
