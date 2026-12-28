#!/usr/bin/env bash
# Независимый Wayland-дисплей, локальная сборка Mist и копия настоящего UI.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d /tmp/sorae-mist.XXXXXXXX)
cleanup() {
    local status=$?
    if (( status != 0 )); then tail -n 40 "$tmp"/*.log >&2 || true; fi
    if [[ -n ${compositor:-} ]]; then
        kill "$compositor" 2>/dev/null || true
        wait "$compositor" || true
    fi
    rm -rf -- "$tmp"
    exit "$status"
}
trap cleanup EXIT

qs=$(command -v quickshell)
mkdir -m700 "$tmp/run"
out=${SORAE_TEST_SHOTS:-$tmp/shots}
mkdir -p "$out"
export SORAE_TEST_SHOTS
SORAE_TEST_SHOTS=$(realpath "$out")
unset SORAE_MIST_DIR
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none
export LIBGL_ALWAYS_SOFTWARE=1 QSG_RHI_BACKEND=opengl QT_QPA_PLATFORM=wayland QT_SCALE_FACTOR=1
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET NIRI_CONFIG SESSION_MANAGER
unset QT_QUICK_BACKEND QT_QPA_PLATFORMTHEME QT_SCREEN_SCALE_FACTORS KDE_FULL_SESSION
tools/build-mist "$tmp/target/naomi-mist" >"$tmp/build.log" 2>&1
cp -a ui "$tmp/"
cp tests/naomi-mist.qml "$tmp/ui/mist-test.qml"
# Полный путь через NaomiPointer. Команды теста поступают вместо событий мыши.
export SORAE_TEST_POINTER=$tmp/pointer
mkfifo "$tmp/positions"
cat >"$SORAE_TEST_POINTER" <<'POINTER'
#!/bin/sh
[ "$#" = 2 ] && [ "$1" = --position ] && [ "$2" = HEADLESS-1 ] || exit 1
exec cat <>"$HOME/positions"
POINTER
chmod +x "$SORAE_TEST_POINTER"
cat > "$tmp/niri.kdl" <<'KDL'
output "HEADLESS-1" { mode "1920x1080"; }
hotkey-overlay { skip-at-startup; }
animations { off; }
KDL
NIRI_BACKEND=headless niri -c "$tmp/niri.kdl" >"$tmp/niri.log" 2>&1 & compositor=$!
export WAYLAND_DISPLAY=wayland-1 NIRI_SOCKET=$tmp/run/niri.wayland-1.$compositor.sock
for i in {1..100}; do [[ -S $NIRI_SOCKET ]] && break; sleep .05; done
[[ -S $NIRI_SOCKET ]]
niri msg -j outputs | jq -e 'length == 1 and (.["HEADLESS-1"].logical |
    .width == 1920 and .height == 1080 and .scale == 1)' >/dev/null

timeout -k 3 55 "$qs" -p "$tmp/ui/mist-test.qml" >"$tmp/test.log" 2>&1
if grep -E 'ERROR|WARN|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/test.log"; then exit 1; fi
grep -q NAOMI_MIST_PASS "$tmp/test.log"
grep 'Mist, мс' "$tmp/test.log"
for shot in pulse mist pet lift listening reduced reduced-listening large; do
    [[ -s $SORAE_TEST_SHOTS/$shot.png ]]
done
# При отключённой анимации меняется только жест, поэтому это сравнение
# не может пройти за счёт соседних кадров дыхания или моргания.
if cmp -s "$SORAE_TEST_SHOTS/reduced.png" "$SORAE_TEST_SHOTS/reduced-listening.png"; then
    echo 'При включении музыки изображение Mist не изменилось' >&2
    exit 1
fi
echo NAOMI_MIST_PASS
