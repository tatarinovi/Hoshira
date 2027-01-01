#!/usr/bin/env bash
set -euo pipefail
d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT
export HOME=$d XDG_RUNTIME_DIR=$d XDG_CONFIG_HOME=$d/config XDG_DATA_HOME=$d/data XDG_CACHE_HOME=$d/cache XDG_STATE_HOME=$d/state
unset WAYLAND_SOCKET WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS UMBRIEL_SOCKET NIRI_SOCKET
cp -r ui "$d/"
cp tests/phone-card.qml "$d/ui/"
cat >"$d/mock" <<'SH'
#!/bin/sh
case "$*" in
"__phone watch")
    if [ -f "$HOME/off" ]; then exit 1; fi
    echo $$ >"$HOME/pid"
    echo '{"restricted":true,"devices":[{"id":"other","paired":false,"online":true},{"id":"one","paired":true,"online":true,"charge":0,"can":["ring"],"name":"Pixel"},{"id":"two","paired":true,"online":false,"can":["ring"],"name":"Offline"}]}'
    exec sleep 12;;
"__phone action")
    read -r msg
    echo "$msg" >>"$HOME/actions";;
*) exit 1;;
esac
SH
chmod +x "$d/mock"
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 10 quickshell -p "$d/ui/phone-card.qml" >"$d/log" 2>&1 || { tail -15 "$d/log";exit 1; }
grep PHONE_CARD_PASS "$d/log"
if grep -E 'WARN|ERROR' "$d/log";then exit 1;fi
jq -se '. == [{"cmd":"poke","dev":"one"},{"cmd":"ring","dev":"one"}]' "$d/actions"
test ! -e "/proc/$(cat "$d/pid")"
touch "$d/off"
HOSHIRA_OFF=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 10 quickshell -p "$d/ui/phone-card.qml" >"$d/off.log" 2>&1
grep PHONE_OFF_PASS "$d/off.log"
if grep -E 'WARN|ERROR' "$d/off.log";then exit 1;fi
