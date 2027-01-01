#!/usr/bin/env bash
set -euo pipefail
qs=${QUICKSHELL:-$HOME/.local/lib/hoshira/quickshell}
[[ -x $qs ]] || qs=quickshell
home=$(mktemp -d /tmp/hoshira-umbriel-rules.XXXXXXXX)
trap 'rm -rf -- "$home"' EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET UMBRIEL_SOCKET NIRI_SOCKET SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$home/"
cp tests/umbriel-rules.qml "$home/ui/test.qml"
timeout 20 "$qs" -p "$home/ui/test.qml" 2>&1 | tee "$home/log"
grep -q UMBRIEL_RULES_PASS "$home/log"
if grep -E 'ERROR|WARN' "$home/log"; then exit 1; fi

if command -v umbriel >/dev/null; then
    cp /usr/share/umbriel/config.toml "$home/base.toml"
    cat > "$home/main.toml" <<'TOML'
[include]
files = ["base.toml"]
[[window_rule]]
match.app_id = '^(?![\s\S]*(?:^org\.example$))[\s\S]*$'
match.title = ["^a$", "^b$"]
default_position = { x = 0, y = -30, anchor = "bottom_right" }
default_floating = true
tearing = true
TOML
    umbriel config validate -c "$home/main.toml"
    printf '[[window_rule]]\nmatch.title = "["\n' >> "$home/base.toml"
    if umbriel config validate -c "$home/main.toml" --json > "$home/error"; then exit 1; fi
    grep -q 'invalid regex' "$home/error"
    printf 'window_rule = []\n[include]\nfiles = ["base.toml"]\n' > "$home/main.toml"
    umbriel config validate -c "$home/main.toml"
fi
