#!/usr/bin/env bash
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-motion.XXXXXXXX)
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
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export MOTION_BIN="$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")"
root=$XDG_CONFIG_HOME/niri
mkdir -p "$root/cfg"
printf 'include "cfg/animation.kdl"\n' > "$root/config.kdl"
file=$root/cfg/animation.kdl
cat > "$file" <<'KDL'
animations {
    // intact
    window-open { duration-ms 210; curve "ease-out-cubic"; }
    window-resize { spring damping-ratio=0.9 stiffness=730 epsilon=0.00001; }
}
KDL
cp "$file" "$home/original"
revision=$("$MOTION_BIN" effects get | jq -er .revision)
cp -a ui "$home/"
cp tests/ConfigObserver.qml "$home/ui/"
cp tests/motion-settings.qml "$home/ui/test.qml"
"$MOTION_BIN" core & core=$!
timeout 25 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/test.log"
grep -q MOTION_PASS "$home/test.log"
if grep -E 'ERROR|WARN|FAIL' "$home/test.log"; then exit 1; fi
cmp "$home/original" "$file.hoshira-backup"
grep -q '// intact' "$file"
niri validate -c "$root/config.kdl"
cp "$file" "$home/saved"
if "$MOTION_BIN" effects set "$revision" motion '{"speed":1.5}'; then exit 1; fi
cmp "$file" "$home/saved"
for patch in '{"unknown":1}' '{"fade":1001}' '{"menuReveal":-1}'; do
    if "$MOTION_BIN" config set preferences "{\"motion_durations\":$patch}"; then exit 1; fi
done
