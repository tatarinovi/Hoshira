#!/usr/bin/env bash
# Private offscreen shell with a controllable clock and a silent test player.
set -euo pipefail
if [[ ${1:-} != --private ]]; then
    tmp=$(mktemp -d /tmp/hoshira-media-idle.XXXXXXXX)
    trap 'rm -rf -- "$tmp"' EXIT
    mkdir -m700 "$tmp/run"
    env -i PATH="$PATH" LANG=C.UTF-8 HOME="$tmp" XDG_RUNTIME_DIR="$tmp/run" \
        XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_DATA_HOME="$tmp/data" \
        XDG_STATE_HOME="$tmp/state" PIPEWIRE_RUNTIME_DIR="$tmp/run" \
        QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
        timeout 20 dbus-run-session -- bash "$0" --private
    exit
fi
[[ $HOME == /tmp/hoshira-media-idle.* && $XDG_RUNTIME_DIR == "$HOME/run" ]]
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
pipewire >"$HOME/audio.log" 2>&1 & audio=$!
trap 'kill "$audio" 2>/dev/null || true; wait "$audio" || true' EXIT
cp -a ui "$HOME/"
cp tests/media-idle.qml "$HOME/ui/test.qml"
# Same fixture seam as yandex-restore.sh. No external MPRIS client or account.
sed -i 's/readonly property var players: playerModel.values.filter(p => !!p.trackTitle)/property var players: []/' "$HOME/ui/services/island/IslandMedia.qml"
for _ in {1..60}; do [[ -S $XDG_RUNTIME_DIR/pipewire-0 ]] && break; sleep .03; done
timeout 14 quickshell -p "$HOME/ui/test.qml" 2>&1 | tee "$HOME/log"
grep -q MEDIA_IDLE_PASS "$HOME/log"
if grep -E 'ERROR|WARN scene|TypeError|Binding loop|ReferenceError|Unable to assign' "$HOME/log"; then exit 1; fi
