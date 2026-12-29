#!/usr/bin/env bash
# Use a private installation and a test service manager. No real session bus.
set -euo pipefail
project=$PWD
root=$(mktemp -d /tmp/sorae-rebuild.XXXXXXXX)
cleanup(){
    if [[ -s "$root/pid" ]]; then kill "$(cat "$root/pid")" 2>/dev/null || true; fi
    rm -rf -- "$root"
}
trap cleanup EXIT
export CARGO_HOME=${CARGO_HOME:-$HOME/.cargo} RUSTUP_HOME=${RUSTUP_HOME:-$HOME/.rustup} CARGO_NET_OFFLINE=true
export HOME=$root XDG_CONFIG_HOME=$root/config XDG_STATE_HOME=$root/state XDG_RUNTIME_DIR=$root
unset WAYLAND_DISPLAY DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
export PATH="$root/bin:$PATH"
mkdir -p "$root/bin" "$root/.local/lib/sorae" "$root/.local/bin"
ln -s "$project/ui" "$root/.local/lib/sorae/ui"
bin="$root/.local/bin/sorae"
cp "${CARGO_TARGET_DIR:-target}/debug/sorae" "$bin"
ln -s sorae "$root/.local/bin/hoshira"
public="$root/.local/bin/hoshira"
cat >"$root/bin/systemctl" <<'MANAGER'
#!/usr/bin/env bash
set -eu
[[ "$*" == "--user restart sorae-core.service" ]] || exit 2
if [[ -f "$HOME/reject" ]]; then
    mv "$HOME/reject" "$HOME/rejected"
    exit 1
fi
if [[ -s "$HOME/pid" ]]; then
    kill "$(cat "$HOME/pid")"
    sleep .2
fi
"$HOME/.local/bin/sorae" core >"$HOME/core.log" 2>&1 </dev/null &
echo $! >"$HOME/pid"
MANAGER
chmod +x "$root/bin/systemctl"
cd "$root"
for arg in help --help -h; do
    "$bin" "$arg" >help.txt
    grep -q 'desktop screenshot' help.txt
    grep -q 'rebuild' help.txt
done
"$bin" help --json | jq -e '.commands | length > 40 and (map(.usage) | unique | length) == length'
old=$(stat -c %i "$bin")
if RUSTC=/nonexistent/compiler "$bin" rebuild >failed; then exit 1;fi
jq -e '.error.code=="build"' failed
[[ $(stat -c %i "$bin") == "$old" && ! -f pid ]]
touch reject
if "$public" rebuild >failed; then exit 1;fi
jq -e '.error.code=="rebuild"' failed
[[ $(stat -c %i "$bin") == "$old" ]]
"$bin" config set show_seconds true >/dev/null
printf '%s\n' '{"v":1,"op":"notify","key":"demo","app":"test","summary":"Hello","body":""}' | socat - UNIX-CONNECT:"$root/sorae.sock" >/dev/null
"$bin" notifications list | jq -ce '[.notifications,.unread_count] | select(.[1]==1)' >before
for _ in {1..50}; do
    stamp=$("$bin" performance | jq -r '.performance[-1].time_ms // empty')
    [[ -z "$stamp" ]] || break
    sleep .1
done
[[ -n "$stamp" ]]
(cd "$project" && CARGO_TARGET_DIR="$project/target" ./dev rebuild) | jq -e '.ok and .pid>0 and .transferred'
[[ $(stat -c %i "$bin") != "$old" ]]
[[ ! -L $bin && $public -ef $bin ]]
"$public" config get | jq -e '.config.show_seconds'
"$bin" config get | jq -e '.config.show_seconds'
"$bin" performance | jq -e --argjson t "$stamp" 'any(.performance[]; .time_ms==$t)'
"$bin" notifications list | jq -c '[.notifications,.unread_count]' | cmp before -
[[ ! -e "$root/sorae.handover" ]]
echo "REBUILD_PASS"
