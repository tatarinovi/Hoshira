#!/usr/bin/env bash
# Test the limits view without an account, user profile, or network.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-usage.XXXXXXXX)
cleanup() {
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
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
elif [ "$*" = "--json ai-usage --openrouter-only" ]; then
    echo '{"ok":true,"openrouter":{"balance":15.5,"daily":1.24,"weekly":7.83,"monthly":18.60}}'
elif [ "$*" = "--json ai-usage" ]; then
    echo '{"ok":true,"codex":{"primary":{"remaining":68,"minutes":300,"reset":'$(($(date +%s)+3000))'},"secondary":{"remaining":42,"minutes":10080,"reset":'$(($(date +%s)+300000))'}},"openrouter":{"daily":1.24,"weekly":7.83,"monthly":18.60,"limit":50,"remaining":31.40}}'
else
    exit 1
fi
SH
cat > "$tmp/secret-tool" <<'SH'
#!/bin/sh
test "$1" = store && test "$3 $4 $5 $6" = "service hoshira account openrouter" || exit 1
test "$(cat)" = "test-only" || exit 2
touch "$HOME/key-saved"
SH
cat >"$tmp/assistant" <<'SH'
#!/bin/sh
echo '{"event":"ready","id":"fresh","models":[{"id":"local/a","name":"Small"},{"id":"local/b","name":"Large"}],"model":"local/a"}'
while read -r line; do exit 1; done
SH
chmod +x "$tmp/backend" "$tmp/secret-tool" "$tmp/assistant"
export PATH="$tmp:$PATH"
bin="${CARGO_TARGET_DIR:-target}/debug/hoshira"
"$bin" core >"$tmp/core.log" 2>&1 </dev/null &
pid=$!
for _ in {1..100}; do [[ -S $XDG_RUNTIME_DIR/hoshira.sock ]] && break; sleep .03; done
timeout 12 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
test -e "$tmp/key-saved"
grep -q AI_USAGE_PASS "$tmp/log"
! grep -E 'ERROR|WARN scene|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/log"
[[ $(cat "$tmp/calls") == $'--json ai-usage --codex-only\n--json ai-usage\n--json ai-usage --codex-only\n--json ai-usage\n--json ai-usage --openrouter-only\n--json ai-usage --codex-only' ]]
