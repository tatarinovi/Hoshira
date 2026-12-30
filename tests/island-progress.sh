#!/usr/bin/env bash
set -euo pipefail
if [[ ${1:-} != --session ]]; then
    home=$(mktemp -d /tmp/hoshira-progress.XXXXXXXX)
    trap 'rm -rf -- "$home"' EXIT
    export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config XDG_CACHE_HOME=$home/cache
    export XDG_DATA_HOME=$home/data XDG_STATE_HOME=$home/state QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
    unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP
    unset SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
    mkdir -m700 "$home/run"
    cp -a ui "$home/"
    cp tests/island-progress.qml "$home/ui/test.qml"
    timeout 30 dbus-run-session -- bash "$0" --session
    exit
fi
[[ "$HOME" == /tmp/hoshira-progress.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]]
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
bin=${CARGO_TARGET_DIR:-target}/debug/hoshira
"$bin" core >"$HOME/core.log" 2>&1 & core=$!
quickshell -p "$HOME/ui/test.qml" >"$HOME/ui.log" 2>&1 & shell=$!
trap 'kill "$shell" "$core" 2>/dev/null || true; wait || true; tail -20 "$HOME/ui.log"' EXIT
call() { quickshell ipc --pid "$shell" call progress "$@"; }
expect() {
    for _ in {1..50}; do
        if call state 2>/dev/null | grep "^{" | jq -e "$1" |grep -q true; then return; fi
        sleep .05
    done
    echo "Expected $1"; call state; exit 1
}
expect '.ready'
finish() { quickshell ipc --pid "$shell" call kitty finished "$@"; }
finish 15100 0
expect '.kitty==false'
"$bin" config set preferences '{"integrations":{"fish":true}}' | jq -e .ok
expect '.fish'
finish 10000 0
expect '.kitty==false'
finish 10001 0
expect '.kitty and .phase=="Kitty · готово" and .elapsed=="00:10"'
finish 3661000 2
expect '.phase=="Kitty · ошибка" and .elapsed=="1:01:01"'
call share true
expect '.phase==""'
call share false
expect '.phase=="Kitty · ошибка"'
call open
expect '.kitty==false and .phase==""'
finish 15000 0
expect '.kitty'
sleep 5.2
expect '.kitty==false'
notify() { notify-send -a Files -t 0 "$@"; }
id=$(notify -p -h int:value:0 Copy)
expect '.values==[0] and .banner=="" and .task==0'
notify -r "$id" -h int:value:41 Copy
expect '.values==[41] and .count==1'
call share true
expect '.values==[] and .banner=="" and .task==-1'
call share false
expect '.values==[41] and .task==41'
[[ $("$bin" notifications list | jq '.notifications | length') == 1 ]]
"$bin" config set do_not_disturb true >/dev/null
expect '.task==-1'
"$bin" config set do_not_disturb false >/dev/null
expect '.task==41'
call record true
expect '.values==[41]'
expect '.task==41'
call record false
expect '.task==41'
notify -r "$id" -h int:value:100 Done
expect '.values==[] and .banner=="Done"'
call share true
expect '.values==[] and .banner==""'
notify -r "$id" -u critical Hidden
expect '.values==[] and .banner==""'
call share false
expect '.banner==""'
notify -h int:value:80 Volume
expect '.banner=="Volume" and .values==[]'
notify -h int:value:32 -h string:x-dunst-stack-tag:job Archive
expect '.values==[32]'
notify -h int:value:56 -h string:x-dunst-stack-tag:job --action=stop=Stop Archive >"$HOME/action" &
expect '.values==[56] and .count==3'
notify-send -a Other -t 0 -h int:value:22 -h string:x-dunst-stack-tag:job Second -p >"$HOME/second"
expect '.values==[22,56]'
notify-send -a Other -t 0 -h int:value:100 -r "$(cat "$HOME/second")" Second
expect '.values==[56]'
call open
expect '.pane=="tasks"'
for _ in {1..30}; do
    if call invoke | grep -q true; then break; fi
    sleep .05
done
expect '.values==[]'
grep -q '^stop$' "$HOME/action"
"$bin" config set preferences '{"notice_rules":{"Files":{"history":true,"sound":true,"banner":true,"progress":false}}}' | jq -e '.ok'
notify -h int:value:75 Disabled
expect '.values==[] and .banner=="Disabled"'
"$bin" config set preferences '{"island":{"hidden":["tasks"]}}' | jq -e '.ok'
expect '.hidden'
download() { notify-send -a Downloads -t 0 "$@"; }
id=$(download -p -h int:value:25 Download)
expect '.values==[] and .banner=="Download"'
download -r "$id" -h int:value:32 Updated
expect '.values==[] and .banner=="Updated"'
call share true
download -r "$id" -h int:value:46 Private
expect '.values==[] and .banner==""'
call share false
"$bin" config set do_not_disturb true | jq -e '.ok'
download -r "$id" -h int:value:50 Quiet
expect '.values==[] and .banner==""'
"$bin" config set do_not_disturb false | jq -e '.ok'
"$bin" config set preferences '{"island":{"hidden":[]}}' | jq -e '.ok'
expect '(.hidden | not)'
download -r "$id" -h int:value:64 Resumed
expect '.values==[64] and .banner==""'
! grep -E 'TypeError|ReferenceError|Unable to assign|Binding loop|ERROR' "$HOME/ui.log"
echo ISLAND_PROGRESS_PASS
