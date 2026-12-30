#!/usr/bin/env bash
# Run after cargo build. Keep the core, Quickshell and QtTest away from the session.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-pages.XXXXXXXX)
cleanup() {
    if [[ -n ${core:-} ]]; then
        kill "$core" 2>/dev/null || true
        wait "$core" || true
    fi
    rm -rf -- "$home"
}
trap cleanup EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
mkdir -m700 "$XDG_RUNTIME_DIR" "$HOME/Pictures"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET XDG_SESSION_DESKTOP XDG_CURRENT_DESKTOP SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$home/"
cp ui/assets/dusk.png "$HOME/Pictures/Вечер #1 %.png"
mkdir -p "$HOME/Pictures/Природа #1 %/Ночь" "$HOME/Pictures/Пусто"
cp ui/assets/dusk.png "$HOME/Pictures/Природа #1 %/Ночь/Горы.PNG"
for n in {1..9}; do
    ln "$HOME/Pictures/Вечер #1 %.png" "$HOME/Pictures/Природа #1 %/Ночь/Ясно $n.png"
done
if command -v ffmpeg >/dev/null; then export HOSHIRA_TEST_THUMBS=1; fi
cat > "$home/mock-biri" <<'SH'
#!/bin/sh
case "$*" in
    "effects detect") echo '{"biri":true}' ;;
    "preset input") echo '{"ok":true,"file":"cfg/input.kdl","value":{"mouse_speed":0,"mouse_accel":"flat"},"revision":"1"}' ;;
    *) exit 1 ;;
esac
SH
chmod +x "$home/mock-biri"
cp tests/personalization.qml "$home/ui/test.qml"
"${CARGO_TARGET_DIR:-target}/debug/hoshira" core & core=$!
timeout 20 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/test.log"
grep -q PERSONALIZATION_PASS "$home/test.log"
! grep -E 'ERROR|WARN' "$home/test.log"
