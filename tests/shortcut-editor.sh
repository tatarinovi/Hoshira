#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET NIRI_CONFIG DBUS_SESSION_BUS_ADDRESS
export HOSHIRA_CLI="$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")"
cfg=$XDG_CONFIG_HOME/niri
mkdir -p "$cfg/cfg"
mkdir -p "$XDG_DATA_HOME/applications"
printf 'include "cfg/keybinds.kdl"\nworkspace "Код"\n' >"$cfg/config.kdl"
cat >>"$cfg/config.kdl" <<'KDL'
window-rule {
    match app-id="^test\\.hoshira$"
    open-on-workspace "Код"
}
workspace "Другой"
KDL
printf 'binds {\n Mod+M { spawn "hoshira" "open-app" "test.hoshira" "--focus" "--workspace" "Другой"; }\n Mod+W { close-window; }\n Mod+WheelScrollDown cooldown-ms=150 { focus-workspace-down; }\n}\n' >"$cfg/cfg/keybinds.kdl"
printf '[Desktop Entry]\nType=Application\nName=Test Hoshira\nExec=/usr/bin/true\n' >"$XDG_DATA_HOME/applications/test.hoshira.desktop"
cp -r ui "$tmp"
cp tests/shortcut-editor.qml "$tmp/ui/test.qml"
timeout 20 quickshell -p "$tmp/ui/test.qml" 2>&1 |tee "$tmp/test.log"
grep -q EDITOR_PASS "$tmp/test.log"
grep -Fq 'Mod+Shift+WheelScrollDown cooldown-ms=150' "$cfg/cfg/keybinds.kdl"
grep -Fq '"open-app" "test.hoshira" "--focus"' "$cfg/cfg/keybinds.kdl"
if grep -Fq -- '--workspace' "$cfg/cfg/keybinds.kdl"; then exit 1; fi
if grep -E 'ERROR|WARN scene|TypeError|Binding loop|Unable to assign|ReferenceError' "$tmp/test.log"; then exit 1; fi
