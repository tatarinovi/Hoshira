#!/usr/bin/env bash
# Test Qt Quick's old/new palette boundary on a private Mesa Wayland display.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    root=$(mktemp -d /tmp/hoshira-wave.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
    unset WAYLAND_SOCKET UMBRIEL_SOCKET DISPLAY WAYLAND_DISPLAY NIRI_SOCKET QT_QUICK_BACKEND SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
    export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl
    mkdir -m700 "$XDG_RUNTIME_DIR"
    printf '%s\n' '<busconfig><type>session</type><listen>unix:tmpdir=/tmp</listen><policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy></busconfig>' > "$root/dbus.conf"
    timeout 35 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-wave.* ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS PIPEWIRE_RUNTIME_DIR=$XDG_RUNTIME_DIR
kwin_wayland --virtual --socket virtual >"$HOME/kwin.log" 2>&1 &
kwin=$!
trap 'kill "$kwin" 2>/dev/null || true' EXIT
for i in {1..100}; do [[ -S "$XDG_RUNTIME_DIR/virtual" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=virtual
cp -r ui "$HOME/probe"
cp tests/theme-wave.qml "$HOME/probe/test.qml"
timeout 20 quickshell -p "$HOME/probe/test.qml" 2>&1 | tee "$HOME/log"
grep -q THEME_WAVE_PASS "$HOME/log"
if grep -Ei 'ERROR|TypeError|Binding loop|ReferenceError|Unable to assign|Failed to create|shader.*failed' "$HOME/log"; then exit 1; fi
