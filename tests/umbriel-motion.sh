#!/usr/bin/env bash
# Запускает обе страницы с черновиком в памяти и проверяет его через Umbriel.
set -euo pipefail
qs=${QUICKSHELL:-$HOME/.local/lib/hoshira/quickshell}
[[ -x $qs ]] || qs=$(command -v quickshell)
tmp=$(mktemp -d /tmp/hoshira-umbriel-motion.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
mkdir -m700 "$tmp/run"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET UMBRIEL_SOCKET NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/umbriel-motion.qml "$tmp/ui/test.qml"
timeout 20 "$qs" -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q UMBRIEL_MOTION_DRAFT "$tmp/log"
if grep -E 'ERROR|WARN|FAIL' "$tmp/log"; then exit 1; fi

cat > "$tmp/custom.toml" <<'TOML'
[include]
files = ["/usr/share/umbriel/effects/border/pulse/effect.toml"]
[effects]
border = "pulse"
[effects.pool.edges]
kind = "border"
choose = ["pulse"]
[animation.springs.gentle]
damping = 1.0
stiffness = 800.0
[animation.beziers]
quick = [0.2, 0.0, 0.1, 1.0]
[animation.windows_out]
duration_ms = 350
TOML
sed -n 's/^.*UMBRIEL_MOTION_DRAFT //p' "$tmp/log" |
    jq -er 'to_entries[] | "\(.key) = \(.value | @json)"' > "$tmp/config.toml"
umbriel config validate -c "$tmp/config.toml"
