#!/usr/bin/env bash
# Offscreen settings client, private Rust Core and no connections to the desktop.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-home.XXXXXXXX)
cleanup(){
    if [[ -n ${core:-} ]]; then kill "$core" 2>/dev/null || true; wait "$core" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_STATE_HOME=$tmp/state
export XDG_DATA_HOME=$tmp/data XDG_CACHE_HOME=$tmp/cache PIPEWIRE_RUNTIME_DIR=$tmp/run
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/stub DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/stub
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET XDG_SESSION_DESKTOP XDG_CURRENT_DESKTOP SESSION_MANAGER KDE_FULL_SESSION QT_QPA_PLATFORMTHEME
mkdir -m700 "$tmp/run" "$tmp/bin"
cp -r ui "$tmp/"
cp tests/home.qml "$tmp/ui/test.qml"
cp ui/assets/dusk.png "$tmp/Вечер #1 %.png"
cp ui/assets/dusk.png "$tmp/.face"
for tool in nmcli busctl; do
    printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/$tool"
    chmod +x "$tmp/bin/$tool"
done
export PATH="$tmp/bin:$PATH"
# The offscreen backend cannot create the Wayland screen-number overlay.
printf 'import QtQuick\nQtObject { required property var connectors; function identify() {} }\n' >"$tmp/ui/settings/DisplayNumbers.qml"
# Supply only the values the home page needs, without opening audio or Bluetooth.
cat >"$tmp/ui/services/StatusService.qml" <<'QML'
import QtQuick
QtObject {
    required property CoreLink link
    readonly property WireGuard wireguard: WireGuard {link: parentService.link}
    id: parentService
    readonly property Throne throne: Throne {}
    readonly property NGate ngate: NGate {}
    readonly property var rows: [{icon:"wired", title:"Ethernet", value:"eth0"}]
    readonly property string keyboard: "Russian"
    function layoutLabel(name) {return name.slice(0,2).toUpperCase()}
}
QML
run_home() {
    "${CARGO_TARGET_DIR:-target}/debug/hoshira" core >"$tmp/core.log" 2>&1 & core=$!
    timeout 18 quickshell -p "$tmp/ui/test.qml" 2>&1 |tee "$tmp/log"
    grep -q HOME_PASS "$tmp/log"
    if grep -E 'ERROR|WARN scene|TypeError|Binding loop|Unable to assign' "$tmp/log"; then exit 1; fi
    kill "$core"
    wait "$core" || true
    core=
}
run_home
mkdir -p "$XDG_CONFIG_HOME/umbriel"
printf '[input.keyboard]\nlayout="us,ru"\n' > "$XDG_CONFIG_HOME/umbriel/config.toml"
export XDG_CURRENT_DESKTOP=Umbriel
run_home
