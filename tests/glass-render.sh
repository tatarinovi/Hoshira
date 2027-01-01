#!/usr/bin/env bash
# Render only our own QML items on an isolated pair of virtual outputs.
set -euo pipefail
temp=$(mktemp -d /tmp/hoshira-glass-test.XXXXXXXX)
trap 'if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi; rm -rf -- "$temp"' EXIT
export HOME=$temp XDG_RUNTIME_DIR=$temp/run XDG_CONFIG_HOME=$temp/config
export XDG_DATA_HOME=$temp/data XDG_CACHE_HOME=$temp/cache XDG_STATE_HOME=$temp/state
export DBUS_SESSION_BUS_ADDRESS=unix:path=$temp/none DBUS_SYSTEM_BUS_ADDRESS=unix:path=$temp/none
export PIPEWIRE_RUNTIME_DIR=$temp/run XDG_SESSION_TYPE=wayland XDG_CURRENT_DESKTOP=Umbriel
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET SESSION_MANAGER NIRI_SOCKET UMBRIEL_SOCKET QT_QUICK_BACKEND QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl QT_QPA_PLATFORM=wayland
export HOSHIRA_GLASS_DIR=${HOSHIRA_GLASS_DIR:-$temp}
mkdir -m700 "$temp/run" "$temp/empty"
touch "$temp/test.toml"
# No D-Bus or systemd environment publication, autostart or physical input.
env -i HOME="$HOME" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" XDG_CONFIG_HOME="$XDG_CONFIG_HOME" \
    XDG_CACHE_HOME="$XDG_CACHE_HOME" XDG_DATA_HOME="$XDG_DATA_HOME" XDG_STATE_HOME="$XDG_STATE_HOME" \
    DBUS_SESSION_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SYSTEM_BUS_ADDRESS" \
    WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=2 WLR_LIBINPUT_NO_DEVICES=1 LIBGL_ALWAYS_SOFTWARE=1 \
    PATH="$temp/empty" "$(command -v umbriel)" -c "$temp/test.toml" > "$temp/server.log" 2>&1 &
pid=$!
for i in {1..100}; do [[ -S $temp/run/wayland-0 ]] && break; kill -0 "$pid" 2>/dev/null || break; sleep .05; done
if [[ ! -S $temp/run/wayland-0 ]]; then tail -35 "$temp/server.log"; exit 1; fi
export WAYLAND_DISPLAY=wayland-0
cp -r ui "$temp/probe"
cp tests/glass-render.qml "$temp/probe/test.qml"
timeout 18 quickshell -p "$temp/probe/test.qml" 2>&1 | tee "$temp/glass.log"
grep -q EDGE_MATERIALS_PASS "$temp/glass.log"
grep -q GLASS_PASS "$temp/glass.log"
if grep -E 'ERROR|WARN:.*ShaderEffect|TypeError|Binding loop|ReferenceError|Unable to assign|Failed to create|Failed to build' "$temp/glass.log"; then exit 1; fi
