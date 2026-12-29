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
revision=$("$HOSHIRA_CLI" --json preset autostart | jq -er .revision)
"$HOSHIRA_CLI" --json preset autostart "$revision" \
    '{"index":-1,"shell":false,"command":"[\"gtk-launch\",\"test.hoshira.desktop\"]","app_id":"test.hoshira","workspace":"Код"}' >/dev/null
cp -r ui "$tmp"
cp tests/workspace-pages.qml "$tmp/ui/test.qml"
timeout 20 quickshell -p "$tmp/ui/test.qml" 2>&1 |tee "$tmp/test.log"
grep -q WORKSPACE_PAGES_PASS "$tmp/test.log"
if grep -E 'ERROR|WARN' "$tmp/test.log"; then exit 1; fi
"$HOSHIRA_CLI" --json preset autostart | jq -e '(.value|length) == 2 and .value[0].workspace == "" and .value[1].workspace == "" and .value[1].delay == 3' >/dev/null
