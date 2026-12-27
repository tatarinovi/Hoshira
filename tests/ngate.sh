#!/usr/bin/env bash
set -euo pipefail
bin=$(realpath "${CARGO_TARGET_DIR:-target}/debug/sorae")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_RUNTIME_DIR="$tmp"
export PATH="$tmp:$PATH" DBUS_SESSION_BUS_ADDRESS=unix:path="$tmp/missing"
mkdir -p "$tmp/.local/lib/sorae/ngate"
cat > "$tmp/busctl" <<'SCRIPT'
#!/bin/sh
exit 0
SCRIPT
cat > "$tmp/secret-tool" <<'SCRIPT'
#!/bin/sh
case "$*" in *SYNTHETIC*) exit 5;; esac
case "$1" in
    store) test "$(cat)" = 'SYNTHETIC;a b';;
    lookup) echo 'SYNTHETIC;a b';;
esac
SCRIPT
cat > "$tmp/systemctl" <<'SCRIPT'
#!/bin/sh
case "$2" in
    is-active) test -f "$HOME/running";;
    stop) test "$3" = sorae-ngate.service && rm "$HOME/running";;
esac
SCRIPT
cat > "$tmp/systemd-run" <<'SCRIPT'
#!/bin/bash
set -eu
[[ "$*" != *SYNTHETIC* ]]
"${@: -3}"
touch "$HOME/running"
SCRIPT
cat > "$tmp/ip" <<'SCRIPT'
#!/bin/sh
if [ -f "$HOME/running" ]; then
    echo '[{"ifname":"tun9","addr_info":[{"scope":"global"}]},{"ifname":"tun0","addr_info":[{"scope":"global"}]}]'
else
    echo '[{"ifname":"tun0","addr_info":[{"scope":"global"}]}]'
fi
SCRIPT
cat > "$tmp/.local/lib/sorae/ngate/ngateconsoleclient" <<'SCRIPT'
#!/bin/sh
set -eu
test "$3" = /proc/self/fd/0
grep -Fxq 'password="SYNTHETIC;a b"' "$3"
touch "$HOME/checked"
SCRIPT
chmod +x "$tmp"/{ip,busctl,systemctl,systemd-run,secret-tool} "$tmp/.local/lib/sorae/ngate/ngateconsoleclient"
echo '{"url":"https://vpn.example.org","login":"test","password":"SYNTHETIC;a b"}' | "$bin" ngate save > "$tmp/out"
! grep -q SYNTHETIC "$tmp/out" "$tmp/config/sorae/ngate.json" || exit 1
"$bin" ngate connect | grep -q '"active":true'
test -f "$tmp/checked"
"$bin" ngate disconnect | grep -q '"active":false'
"$bin" ngate status | grep -q '"running":false'
echo NGATE_PASS
