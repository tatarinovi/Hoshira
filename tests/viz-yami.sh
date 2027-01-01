#!/usr/bin/env bash
# Real ShaderEffect passes on an isolated Mesa/Wayland display.
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    root=$(mktemp -d /tmp/hoshira-fields.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config XDG_CACHE_HOME=$root/cache XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
    unset WAYLAND_SOCKET UMBRIEL_SOCKET DISPLAY WAYLAND_DISPLAY NIRI_SOCKET QT_QUICK_BACKEND SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
    export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl HOSHIRA_TEST_SHOTS=${HOSHIRA_TEST_SHOTS:-$root}
    mkdir -m700 "$XDG_RUNTIME_DIR"
    printf '%s\n' '<busconfig><type>session</type><listen>unix:tmpdir=/tmp</listen><policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy></busconfig>' > "$root/dbus.conf"
    timeout 55 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-fields.* ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS PIPEWIRE_RUNTIME_DIR=$XDG_RUNTIME_DIR
pipewire >"$HOME/pw.log" 2>&1 &
pw=$!
kwin_wayland --virtual --socket virtual >"$HOME/kwin.log" 2>&1 &
kwin=$!
trap 'kill "$kwin" "$pw" 2>/dev/null || true' EXIT
for i in {1..100}; do [[ -S "$XDG_RUNTIME_DIR/virtual" ]] && break; sleep .05; done
export WAYLAND_DISPLAY=virtual
cp -r ui "$HOME/probe"
cp tests/viz-yami.qml "$HOME/probe/test.qml"
timeout 35 quickshell -p "$HOME/probe/test.qml" 2>&1 | tee "$HOME/log"
grep -q RENDER_PASS "$HOME/log"
if grep -E 'ERROR|TypeError|Binding loop|ReferenceError|Unable to assign|Failed to create' "$HOME/log"; then exit 1; fi
for shot in preview active; do
    file="$HOSHIRA_TEST_SHOTS/scene-$shot.png"
    test -s "$file"
    if command -v magick >/dev/null; then
        for y in 0 200; do
            for x in 0 360 720; do
                [[ $(magick "$file" -crop "360x200+$x+$y" -format %k info:) -gt 4 ]] || { echo "Empty $shot $x,$y"; exit 1; }
            done
        done
    fi
done
