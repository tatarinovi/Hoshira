#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
qs=${HOSHIRA_QUICKSHELL:-$HOME/.local/lib/hoshira/quickshell}
tmp=$(mktemp -d /tmp/hoshira-umbriel-startup-test.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data
export XDG_CONFIG_DIRS=$tmp/etc XDG_DATA_DIRS=$tmp/share XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
unset UMBRIEL_SOCKET NIRI_SOCKET XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP
mkdir -m700 -p "$tmp/run" "$tmp/bin" "$tmp/data/applications" "$tmp/share" "$tmp/etc"
printf '%s\n' '#!/bin/sh' 'touch "$HOME/launched"' > "$tmp/bin/gtk-launch"
chmod +x "$tmp/bin/gtk-launch"
export PATH="$tmp/bin:$PATH"
cat > "$tmp/data/applications/test.editor.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Тестовый редактор
Exec=gtk-launch
DESKTOP

cp /usr/share/umbriel/config.toml "$tmp/base.toml"
umbriel config validate -c "$tmp/base.toml"
cat > "$tmp/include.toml" <<'TOML'
include.files = ["base.toml"]
general.autostart = ["/opt/Hoshira/dev umbriel", "kitty"]
[output."DP.1"]
workspaces = ["Чат", "Код"]
[[workspace]]
name = "Код"
home_output = "DP.1"
TOML
cat > "$tmp/config.toml" <<'TOML'
include.files = ["include.toml"]
include.optional.files = ["missing.toml"]
general.autostart = ["gtk-launch test.editor.desktop", "/opt/Hoshira/dev umbriel"]
[workspaces]
empty_above = true
back_and_forth = true
cross_output_switch = "pull"
[output.HDMI-A-1]
workspaces = "dynamic"
min_workspaces = 3
cyclic_workspaces = true
workspace_axis = "horizontal"
[[workspace]]
name = "Игры"
home_output = "HDMI-A-1"
order = -2
persistent = false
layout.mode = "dwindle"
[[workspace]]
index = 2
output = "DP.1"
layout.gap = 0
TOML
umbriel config validate -c "$tmp/config.toml"
printf '[[workspace]]\nname="Код"\n' >> "$tmp/config.toml"
if umbriel config validate -c "$tmp/config.toml" >"$tmp/negative" 2>&1; then exit 1; fi
grep -q 'duplicates workspace' "$tmp/negative"

cp -r ui "$tmp/"
cp tests/umbriel-startup.qml "$tmp/ui/test.qml"
timeout 15 "$qs" -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q UMBRIEL_STARTUP_PASS "$tmp/log"
if grep -E 'ERROR|WARN|TypeError|ReferenceError|Binding loop|Unable to assign' "$tmp/log"; then exit 1; fi
[[ ! -e "$tmp/launched" ]]
