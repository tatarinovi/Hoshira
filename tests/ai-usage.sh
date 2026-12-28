#!/usr/bin/env bash
# Test the limits view without an account, user profile, or network.
set -euo pipefail
tmp=$(mktemp -d /tmp/sorae-usage.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/ai-usage.qml "$tmp/ui/test.qml"
cat > "$tmp/backend" <<'SH'
#!/usr/bin/env bash
set -eu
echo "$*" >>"$HOME/calls"
if [ "$*" = "--json ai-usage --codex-only" ]; then
    sleep 0.1
    echo '{"ok":true,"codex":{"primary":{"remaining":43,"minutes":300}}}'
elif [ "$*" = "--json ai-usage" ]; then
    echo '{"ok":true,"codex":{"primary":{"remaining":68,"minutes":300,"reset":'$(($(date +%s)+3000))'},"secondary":{"remaining":42,"minutes":10080,"reset":'$(($(date +%s)+300000))'}},"openrouter":{"daily":1.24,"weekly":7.83,"monthly":18.60,"limit":50,"remaining":31.40}}'
else
    exit 1
fi
SH
chmod +x "$tmp/backend"
timeout 12 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q AI_USAGE_PASS "$tmp/log"
! grep -E 'ERROR|WARN scene|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/log"
[[ $(cat "$tmp/calls") == $'--json ai-usage --codex-only\n--json ai-usage\n--json ai-usage --codex-only\n--json ai-usage' ]]
