#!/usr/bin/env bash
# Offline publish and rollback of the actual release. Live handover is in session-wayland.sh.
set -euo pipefail
project=$PWD
root=$(mktemp -d /tmp/hoshira-rebuild.XXXXXXXX)
trap 'rm -rf -- "$root"' EXIT
export CARGO_HOME=${CARGO_HOME:-$HOME/.cargo} RUSTUP_HOME=${RUSTUP_HOME:-$HOME/.rustup} CARGO_NET_OFFLINE=true
export HOME=$root XDG_CONFIG_HOME=$root/config XDG_STATE_HOME=$root/state XDG_RUNTIME_DIR=$root/run
export XDG_CACHE_HOME=$root/cache
unset WAYLAND_DISPLAY DISPLAY NIRI_SOCKET UMBRIEL_SOCKET DBUS_SESSION_BUS_ADDRESS
export PATH="$root/bin:$PATH"
mkdir -pm700 "$root/bin" "$root/run"
printf '#!/bin/sh\ncase "$*" in *is-active*) exit 3;; *daemon-reload*) exit 0;; *) exit 1;; esac\n' >"$root/bin/systemctl"
printf '#!/bin/sh\ntest "$1" = --private-check-compat\n' >"$root/bin/quickshell"
printf '#!/bin/sh\ntest ! -e "$HOME/reject"\n' >"$root/bin/systemd-analyze"
chmod +x "$root/bin/"*
tools/install-session
lib=$HOME/.local/lib/hoshira
bin=$HOME/.local/bin/hoshira
old=$(readlink "$lib/current")
cd "$root"
for arg in help --help -h; do
    "$bin" "$arg" >help.txt
    grep -q 'desktop screenshot' help.txt
    grep -q 'rebuild' help.txt
done
"$bin" help --json | jq -e '.commands | length > 40 and (map(.usage) | unique | length) == length'
if RUSTC=/nonexistent/compiler "$bin" rebuild >failed; then exit 1;fi
jq -e '.error.code=="build" and (.error.message | contains("unbound variable") | not)' failed
if compgen -G "$lib/releases/.build.*" >/dev/null; then
    echo "Failed build left a staging directory" >&2
    exit 1
fi
[[ $(readlink "$lib/current") == "$old" ]]
touch reject
if "$bin" rebuild >failed; then exit 1; fi
jq -e '.error.code=="rebuild"' failed
[[ $(readlink "$lib/current") == "$old" && $bin -ef $old/hoshira && $lib/ui -ef $old/ui ]]
unlink reject
"$bin" --json rebuild | jq -e --arg head "$(git -C "$project" rev-parse HEAD)" '.ok and .revision==$head'
[[ $(readlink "$lib/current") != "$old" && $bin -ef $lib/current/hoshira && $lib/ui -ef $lib/current/ui ]]
"$lib/current/install-session" --rollback
[[ $(readlink "$lib/current") == "$old" && $bin -ef $old/hoshira && $lib/ui -ef $old/ui ]]
echo REBUILD_PASS
