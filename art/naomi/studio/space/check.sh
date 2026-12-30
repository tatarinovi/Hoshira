#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d /tmp/hoshira-space.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$tmp/run"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET SESSION_MANAGER
export DBUS_SESSION_BUS_ADDRESS="unix:path=$tmp/none" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$tmp/none"
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
node test.cjs
cp ../../../../ui/{services/NaomiPerch.qml,layout/PanelLayout.js} HoshiraSpace.qml check.qml space.js "$tmp/"
cd "$tmp"
lint=/usr/lib/qt6/bin/qmllint
if [[ ! -x $lint ]]; then lint=qmllint; fi
"$lint" -W 0 HoshiraSpace.qml check.qml
timeout 8 qs -p "$tmp/check.qml" 2>&1 | tee "$tmp/log"
grep -q NAOMI_SPACE_QML_PASS "$tmp/log"
if grep -Eq 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign|WARN scene|Socket error' "$tmp/log"; then exit 1; fi
