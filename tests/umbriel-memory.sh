#!/usr/bin/env bash
# Compare fresh UI processes in an isolated Umbriel with two 1440p outputs.
set -euo pipefail
if [[ ${1:-} != --private ]]; then
    exec env -i LANG=C.UTF-8 PATH="$PATH" CARGO_TARGET_DIR="$(realpath "${CARGO_TARGET_DIR:-target}")" bash "$0" --private "$@"
fi
shift
if (( ! $# )); then set -- services one both no-input no-input both; fi
export XDG_CURRENT_DESKTOP=Umbriel QT_QPA_PLATFORM=wayland HOSHIRA_MOTION=0 XDG_SESSION_TYPE=wayland
first= second=
if [[ $1 == cycle ]]; then
    [[ $# == 1 ]] || exit 2
    first='workspaces=["A","B"]'
    second='workspaces=["C","D"]'
fi
source tests/umbriel-headless.inc <<TOML
[output.HEADLESS-1]
$first
mode="2560x1440@60"
[output.HEADLESS-2]
$second
mode="2560x1440@60"
TOML
printf '{"cmd":"outputs"}\n'|socat - UNIX-CONNECT:"$UMBRIEL_SOCKET" |jq -c '.ok[]|{name,logical_size}'
mkdir "$tmp/bin"
for name in loginctl systemctl nmcli ddcutil powerprofilesctl wpctl pactl opencode bluetoothctl; do
    printf '#!/bin/sh\nexit 1\n' >"$tmp/bin/$name"
    chmod +x "$tmp/bin/$name"
done
export PATH="$tmp/bin:$PATH"
stop_ui() {
    if [[ -n ${ui:-} ]]; then
        kill "$ui" 2>/dev/null || true
        wait "$ui" || true
        ui=
    fi
}
trap 'stop_ui; cleanup' EXIT
start_core
change '{"motion":0}'
if [[ $1 == cpu ]]; then
    cp -r "${3:-ui}" "$tmp/ui"
else
    cp -r ui "$tmp/"
fi
sed -i '/^    LoginSync {/d;s/city: core.preferences.weather_city ?? ""/city: ""/' "$tmp/ui/shell.qml"
if [[ $1 == cpu ]]; then
    source tests/desktop-cpu.inc
    exit
fi
if [[ $1 == cycle ]]; then
    source tests/desktop-cycle.inc
    exit
fi
cp "$tmp/ui/shell.qml" "$tmp/orig"
for stage in "$@"; do
  cp "$tmp/orig" "$tmp/ui/shell.qml"
  unset QT_QUICK_BACKEND
  case "$stage" in
    services) sed -i '/id: outputs$/{n;s/model: Quickshell.screens/model: []/;}' "$tmp/ui/shell.qml";;
    one) sed -i '/id: outputs$/{n;s/model: Quickshell.screens/model: Quickshell.screens.slice(0,1)/;}' "$tmp/ui/shell.qml";;
    no-input) sed -i "/^            WidgetWindow {/,/^            }/d" "$tmp/ui/shell.qml";;
    no-wallpaper) sed -i '/^            DesktopWindow {/a\                visible: false' "$tmp/ui/shell.qml";;
    software) export QT_QUICK_BACKEND=software;;
    both) ;;
    *) echo "Unknown scene $stage" >&2; exit 2;;
  esac
  echo "$stage"
  quickshell -p "$tmp/ui" >"$tmp/ui.log" 2>&1 & ui=$!
  sleep 4
  if ! grep -q 'Configuration Loaded' "$tmp/ui.log"; then tail -10 "$tmp/ui.log";exit 1;fi
  grep -E '^(Pss|Pss_Anon|Pss_File|Pss_Shmem|SwapPss):' "/proc/$ui/smaps_rollup" |xargs
  awk '/^[0-9a-f]+-/{gpu=($6~/^\/dev\/(nvidia|dri)/)} /^Pss:/ && gpu {pss+=$2} END{print "GPU mapped KiB",pss+0}' "/proc/$ui/smaps"
  # Refuse to compare an uninitialized UI or a stale fixture after a QML edit.
  layers=$(printf '{"cmd":"layers"}\n' | socat - UNIX-CONNECT:"$UMBRIEL_SOCKET")
  counts=$(jq -cer '[.ok[].namespace] as $n | ["hoshira-wallpaper","hoshira-widgets","quickshell"]
      | map(. as $name | [$n[] | select(. == $name)] | length)' <<< "$layers")
  echo "wallpaper, input, panel layers: $counts"
  case "$stage" in
    services) [[ $counts == '[0,0,0]' ]] ;;
    one) [[ $counts == '[1,1,1]' ]] ;;
    no-input) [[ $counts == '[2,0,2]' ]] ;;
    no-wallpaper) [[ $counts == '[0,2,2]' ]] ;;
    *) [[ $counts == '[2,2,2]' ]] ;;
  esac
  stop_ui
done
