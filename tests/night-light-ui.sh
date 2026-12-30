#!/usr/bin/env bash
# Настоящие Core и CoreLink, без D-Bus, Wayland и конфигурации пользователя.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-night-light.XXXXXXXX)
cleanup() {
    if [[ -n ${core:-} ]]; then
        kill "$core" 2>/dev/null || true
        wait "$core" || true
    fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET UMBRIEL_SOCKET NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME
unset XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP KDE_FULL_SESSION
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/night-light.qml "$tmp/ui/test.qml"
cp tests/ConfigObserver.qml "$tmp/ui/"
"${CARGO_TARGET_DIR:-target}/debug/hoshira" core & core=$!
for _ in {1..100}; do [[ -S $XDG_RUNTIME_DIR/hoshira.sock ]] && break; sleep .03; done
timeout 15 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q NIGHT_LIGHT_PASS "$tmp/log"
if grep -E 'ERROR|WARN|FAIL' "$tmp/log"; then exit 1; fi
