#!/usr/bin/env bash
# Run after cargo build. Only private, synthetic workspaces and windows are used.
set -euo pipefail
cd "$(dirname "$0")/.."
project=${HOSHIRA_TEST_PROJECT:-$PWD}
bin=$(realpath "${CARGO_TARGET_DIR:-$project/target}/debug/hoshira")
test -x "$bin"
command -v quickshell >/dev/null
command -v gtk-launch >/dev/null
dir=$(mktemp -d /tmp/hoshira-workspace.XXXXXXXX)
cleanup() {
    local status=$?
    if (( status )); then
        tail -n 18 "$dir"/*.log || true
        if [[ -S ${NIRI_SOCKET:-} ]]; then
            niri msg -j windows || true
            niri msg -j workspaces || true
        fi
    fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
    rm -rf -- "$dir"
}
export HOME=$dir XDG_RUNTIME_DIR=$dir/run XDG_CONFIG_HOME=$dir/config XDG_CACHE_HOME=$dir/cache
export XDG_DATA_HOME=$dir/data XDG_STATE_HOME=$dir/state XDG_CURRENT_DESKTOP=hoshira XDG_SESSION_TYPE=wayland
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY NIRI_SOCKET NIRI_CONFIG DBUS_STARTER_ADDRESS SESSION_MANAGER
unset KDE_FULL_SESSION QT_QPA_PLATFORMTHEME CODEX_HOME OPENROUTER_API_KEY
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$dir/no-bus DBUS_SESSION_BUS_ADDRESS=unix:path=$dir/no-bus
export NIRI_BACKEND=headless LIBGL_ALWAYS_SOFTWARE=1 QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
trap cleanup EXIT
cfg=$XDG_CONFIG_HOME/niri
mkdir -pm700 "$XDG_RUNTIME_DIR" "$cfg/cfg" "$HOME/.local/bin" "$XDG_DATA_HOME/applications"
cp "$bin" "$HOME/.local/bin/hoshira"
install -Dm644 "$project/integrations/switcher/hoshira-switcher.kdl" "$HOME/.local/lib/hoshira/hoshira-switcher.kdl"
export PATH="$HOME/.local/bin:$PATH"

cat >"$cfg/config.kdl" <<'KDL'
xwayland-satellite { off; }
hotkey-overlay { skip-at-startup; }
animations { off; }
include "cfg/autostart.kdl"
include "~/.local/lib/hoshira/hoshira-switcher.kdl"
KDL
for name in Initial Assigned Direct Manual; do
    cat >"$dir/$name.qml" <<QML
import QtQuick
import Quickshell
ShellRoot { FloatingWindow { visible: true; title: "$name" } }
QML
done
# Same app-id, separate processes. The first is a legacy entry that must stay put.
printf 'spawn-at-startup "quickshell" "-p" "%s/Initial.qml"\n' "$dir" >"$cfg/cfg/autostart.kdl"
cat >"$XDG_DATA_HOME/applications/org.quickshell.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Hoshira test
Exec=quickshell -p $dir/Assigned.qml
DESKTOP
save() {
    local revision
    revision=$(hoshira --json preset "$1" | jq -er .revision)
    hoshira --json preset "$1" "$revision" "$2" | jq -e '.ok and .changed' >/dev/null
}
save workspaces '{"index":-1,"name":"Main"}'
save workspaces '{"index":-1,"name":"Мой код"}'
save workspaces '{"index":-1,"name":"Third"}'
save autostart '{"index":-1,"workspace":"Мой код","delay":1,"app_id":"org.quickshell","shell":false,"command":"[\"gtk-launch\",\"org.quickshell.desktop\"]"}'
save autostart '{"index":-1,"workspace":"Мой код","enabled":false,"command":"touch \"$HOME/unexpected\""}'
save autostart "$(jq -cn --arg path "$dir/Direct.qml" '{
    index:-1, workspace:"Third", shell:false, command:(["quickshell","-p",$path] | tojson)
}')"
hoshira --json preset autostart | jq -e '
    .value[1].workspace == "Мой код" and .value[1].delay == 1
    and .value[1].app_id == "org.quickshell" and (.value[2].enabled | not)' >/dev/null
until_ok() {
    for _ in {1..150}; do
        if "$@"; then return; fi
        sleep .05
    done
    echo "Timeout: $*" >&2
    return 1
}
niri -c "$cfg/config.kdl" >"$dir/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET="$dir/run/niri.wayland-1.$compositor.sock"
until_ok test -S "$NIRI_SOCKET"
until_ok test -S "$dir/run/wayland-1"
workspace_id() { niri msg -j workspaces | jq -er --arg name "$1" '.[] | select(.name==$name) | .id'; }
main=$(workspace_id Main)
other=$(workspace_id "Мой код")
third=$(workspace_id Third)
placed() {
    niri msg -j windows | jq -e --arg title "$1" --argjson id "$2" '
        [.[] | select(.title==$title) | .workspace_id] == [$id]' >/dev/null
}
until_ok placed Initial "$main"
until_ok placed Direct "$third"
until_ok placed Assigned "$other"
placed Initial "$main"
niri msg -j workspaces | jq -e --argjson id "$main" '.[] | select(.id==$id) | .is_focused' >/dev/null
quickshell -p "$dir/Manual.qml" >"$dir/manual.log" 2>&1 &
until_ok placed Manual "$main"
placed Assigned "$other"
placed Direct "$third"
test ! -e "$HOME/unexpected"
app=$(niri msg -j windows | jq -er '.[] | select(.title=="Manual") | .app_id')
niri msg -j windows | jq -e 'length == 4' >/dev/null
hoshira --json open-app "$app" --workspace Third --focus | jq -e '.ok and .focused' >/dev/null
niri msg -j windows | jq -e 'length == 4' >/dev/null
placed Manual "$main"
sed 's/Assigned/Shortcut/g' "$dir/Assigned.qml" > "$dir/Shortcut.qml"
sed 's/Assigned/Shortcut/g' "$XDG_DATA_HOME/applications/org.quickshell.desktop" > "$XDG_DATA_HOME/applications/org.test.shortcut.desktop"
hoshira --json open-app org.test.shortcut --focus --workspace "Мой код" | jq -e '.ok and (.focused|not) and .window' >/dev/null
until_ok placed Shortcut "$other"
placed Manual "$main"
echo WORKSPACE_STARTUP_PASS
