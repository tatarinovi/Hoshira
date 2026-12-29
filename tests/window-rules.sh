#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET NIRI_CONFIG DBUS_SESSION_BUS_ADDRESS
export HOSHIRA_CLI="$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")"
cfg=$XDG_CONFIG_HOME/niri
mkdir -p "$cfg/cfg"
printf 'include "cfg/autostart.kdl"\nworkspace "Код" { open-on-output "DP-3"; }\nworkspace "Связь" { open-on-output "DP-4"; }\n' >"$cfg/config.kdl"
touch "$cfg/cfg/autostart.kdl"
cat >>"$cfg/config.kdl" <<'KDL'
window-rule {
    match app-id="^test\\.hoshira$"
    open-on-workspace "Связь"
}
KDL
cp -r ui "$tmp"
cat > "$tmp/ui/services/CoreLink.qml" <<'QML'
import QtQuick
import Quickshell
QtObject {
    readonly property string executable: Quickshell.env("HOSHIRA_CLI")
    readonly property var windows: [{app_id:"test.new",title:"Test [123]"}]
    readonly property var wallpapers: ({})
}
QML
for task in window-rules rule-preview; do
    cp "tests/$task.qml" "$tmp/ui/test.qml"
    timeout 20 quickshell -p "$tmp/ui/test.qml" 2>&1 |tee "$tmp/$task.log"
    if grep -E 'ERROR|WARN' "$tmp/$task.log"; then exit 1; fi
done
grep -q RULES_PASS "$tmp/window-rules.log"
grep -q RULE_PREVIEW_PASS "$tmp/rule-preview.log"
"$HOSHIRA_CLI" --json preset rules | jq -e '(.value|length) == 2 and .value[0].workspace == "Связь" and .value[1].workspace == "Код" and .value[1].width == 520' >/dev/null
