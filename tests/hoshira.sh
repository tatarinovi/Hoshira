#!/usr/bin/env bash
# Clean install, reinstallation and rollback in a disposable profile.
set -euo pipefail
project=$PWD
root=$(mktemp -d)
core=
stop_core() {
    if [[ -n $core ]]; then
        kill "$core" 2>/dev/null || true
        wait "$core" || true
        core=
    fi
}
trap 'stop_core; rm -rf -- "$root"' EXIT
start_core() {
    "$1" core >"$root/core.log" 2>&1 & core=$!
    for _ in {1..100}; do
        if "$1" --json config get >/dev/null 2>&1; then return; fi
        sleep .05
    done
    cat "$root/core.log" >&2
    exit 1
}
export HOME=$root XDG_CONFIG_HOME=$root/config XDG_STATE_HOME=$root/state XDG_RUNTIME_DIR=$root
export XDG_DATA_HOME=$root/data XDG_CACHE_HOME=$root/cache
unset WAYLAND_DISPLAY DISPLAY WAYLAND_SOCKET NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
bin=$HOME/.local/bin
lib=$HOME/.local/lib/hoshira
units=$XDG_CONFIG_HOME/systemd/user
mkdir -p "$bin" "$root/mock"
export PATH="$root/mock:$bin:$PATH"
cat >"$root/mock/systemctl" <<'EOF'
#!/bin/sh
echo "$*" >>"$HOME/calls"
EOF
printf '#!/bin/sh\ntest "$1" = --private-check-compat\n' >"$root/mock/quickshell"
printf '#!/bin/sh\ntest -f "$3" && test -f "$4"\n' >"$root/mock/systemd-analyze"
chmod +x "$root/mock/"*
# Refuse an unrelated executable before publishing anything.
echo occupied >"$bin/hoshira"
chmod +x "$bin/hoshira"
if tools/install-session; then exit 1; fi
[[ ! -e $lib/quickshell && $(cat "$bin/hoshira") == occupied ]]
mv "$bin/hoshira" "$root/occupied"
for target in missing "$root/occupied" $'hoshira\n'; do
    ln -sT "$target" "$bin/hoshira"
    if tools/install-session; then exit 1; fi
    [[ -L $bin/hoshira && ! -e $lib/quickshell ]]
    unlink "$bin/hoshira"
done
# A conflicting file can appear between checking and reserving the name.
cat >"$root/mock/ln" <<'EOF'
#!/bin/bash
if [[ ${!#} == "$HOME/.local/bin/hoshira" ]]; then echo occupied >"${!#}"; fi
exec /usr/bin/ln "$@"
EOF
chmod +x "$root/mock/ln"
if tools/install-session; then exit 1; fi
[[ ! -e $lib/quickshell && $(cat "$bin/hoshira") == occupied ]]
unlink "$root/mock/ln"
unlink "$bin/hoshira"
tools/install-session
[[ -x $bin/hoshira && ! -L $bin/hoshira && $(stat -c %h "$bin/hoshira") == 1 ]]
cmp target/release/hoshira "$bin/hoshira"
[[ $(find "$bin" -mindepth 1 -printf '%f\n') == hoshira ]]
[[ $(find "$units" -name '*.service' -printf '%f\n' | sort) == $'hoshira-core.service\nhoshira-ui.service' ]]
grep -Fx 'ExecStart=%h/.local/bin/hoshira core' "$units/hoshira-core.service"
grep -Fq 'call hoshiraDev reload' "$units/hoshira-ui.service"
[[ $(cat "$root/calls") == '--user daemon-reload' ]]
mkdir -p "$XDG_CONFIG_HOME/hoshira" "$XDG_STATE_HOME/hoshira"
start_core "$bin/hoshira"
"$bin/hoshira" --json config set show_seconds true | jq -e .ok
"$bin/hoshira" --json config get | jq -eS '.config | select(.show_seconds)' >"$root/config-before"
stop_core
echo '{}' >"$XDG_STATE_HOME/hoshira/activity.json"
echo '{"counts":{"fixture":3},"recent":["fixture"]}' >"$XDG_STATE_HOME/hoshira/launcher.json"
sha256sum "$XDG_CONFIG_HOME/hoshira/config.json" "$XDG_STATE_HOME/hoshira/"{activity,launcher}.json >"$root/sums"
cp -a "$HOME/.local" "$root/previous"
cp -a "$units" "$root/units"
# A different executable in an existing installation must stay untouched.
cp "$root/occupied" "$bin/hoshira"
if tools/install-session; then exit 1; fi
cmp "$root/occupied" "$bin/hoshira"
cp target/release/hoshira "$bin/hoshira"
printf 'prior build' >>"$bin/hoshira"
cat >"$root/mock/busctl" <<'EOF'
#!/bin/sh
test "$*" = "--user --timeout=1s call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ListActivatableNames" || exit 1
printf 'as 1 "org.freedesktop.impl.portal.desktop.%s"\n' "$PORTAL"
EOF
chmod +x "$root/mock/busctl"
for pass in 1 2; do
    portal=gtk
    if [[ $pass == 2 ]]; then portal=gnome; fi
    XDG_CURRENT_DESKTOP=niri PORTAL=$portal tools/install-session "$lib/quickshell" 2>"$root/warnings"
    if [[ $pass == 1 ]]; then
        grep -Fq xdg-desktop-portal-gnome "$root/warnings"
    elif grep -Fq xdg-desktop-portal-gnome "$root/warnings"; then
        exit 1
    fi
    [[ -x $bin/hoshira && ! -L $bin/hoshira && $(readlink "$lib/ui") == "$project/ui" ]]
    cmp target/release/hoshira "$bin/hoshira"
    hoshira --human help | grep 'Hoshira Shell' >/dev/null
    hoshira --json help | jq -e '.ok and (.commands | length > 40)'
    start_core "$bin/hoshira"
    hoshira --json config get | jq -eS .config | cmp "$root/config-before" -
    hoshira --json launcher history | jq -e '.history.counts.fixture == 3'
    [[ -S $root/hoshira.sock && -f $root/hoshira.lock && -f $XDG_CONFIG_HOME/hoshira/config.json ]]
    stop_core
    sha256sum -c "$root/sums"
done
hoshira --json start
hoshira --json stop
for action in start stop; do
    grep -Fx -- "--user $action hoshira-core.service hoshira-ui.service" "$root/calls"
done
mkdir "$root/after"
mv "$bin/hoshira" "$root/after/cli"
mv "$lib" "$root/after/lib"
cp -a "$root/previous/bin/hoshira" "$bin/"
cp -a "$root/previous/lib/hoshira" "$lib"
cp -a "$root/units"/hoshira-{core,ui}.service "$units/"
diff -qr --no-dereference "$root/previous/lib/hoshira" "$lib"
diff -qr "$root/units" "$units"
[[ -x $bin/hoshira && ! -L $bin/hoshira ]]
cmp "$bin/hoshira" "$root/previous/bin/hoshira"
[[ $(readlink "$lib/ui") == "$(readlink "$root/previous/lib/hoshira/ui")" ]]
start_core "$bin/hoshira"
hoshira --json config get | jq -eS .config | cmp "$root/config-before" -
hoshira --json launcher history | jq -e '.history.counts.fixture == 3'
stop_core
sha256sum -c "$root/sums"
echo HOSHIRA_INSTALL_PASS
