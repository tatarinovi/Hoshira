#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-shelf.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
export DBUS_SESSION_BUS_ADDRESS="unix:path=$tmp/unavailable"
mkdir -m700 "$tmp/run"
cp -a ui "$tmp/"
cp tests/shelf-preview.qml "$tmp/ui/test.qml"
# Never invoke a desktop file handler in a test.
sed -i 's/Qt.openUrlExternally(entry.uri)/pane.testOpen(entry.uri)/; /id: pane$/a\    property string opened: ""; function testOpen(url: string): bool {opened = url; return true;}' "$tmp/ui/modules/island/ShelfPane.qml"
export HOSHIRA_TEST_BIN="$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")"
cat >"$tmp/reader" <<'SH'
#!/bin/sh
if [ "$3" = "$HOME/slow.txt" ]; then
    touch "$HOME/reading"
    sleep .4
fi
exec "$HOSHIRA_TEST_BIN" "$@"
SH
chmod +x "$tmp/reader"
printf 'Outdated' >"$tmp/slow.txt"
printf '<b>Текст</b>' >"$tmp/текст #1.txt"
if command -v ffmpeg >/dev/null; then
    export HOSHIRA_TEST_FRAME=1
    cp ui/assets/dusk.png "$tmp/frame.png"
    ffmpeg -v error -f lavfi -i color=red:size=80x80 -frames:v 1 -c:v mpeg4 -threads 1 "$tmp/clip.mp4"
fi
timeout 20 quickshell -p "$tmp/ui/test.qml" 2>&1 |tee "$tmp/log"
grep -q SHELF_PREVIEW_PASS "$tmp/log"
test -f "$tmp/reading"
! grep -E 'WARN|ERROR' "$tmp/log"
