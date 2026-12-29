#!/usr/bin/env bash
# Isolated install; optional argument is an already built pre-migration checkout.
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
lib=$HOME/.local/lib/sorae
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
if tools/install-session; then exit 1; fi
[[ ! -e $bin/sorae && $(cat "$bin/hoshira") == occupied ]]
mv "$bin/hoshira" "$root/occupied"
for target in missing "$root/occupied" $'sorae\n'; do
    ln -sT "$target" "$bin/hoshira"
    if tools/install-session; then exit 1; fi
    [[ ! -e $bin/sorae && -L $bin/hoshira && ! -e $lib/quickshell ]]
    unlink "$bin/hoshira"
done
ln -sT "$root/occupied" "$bin/sorae"
if tools/install-session; then exit 1; fi
[[ -L $bin/sorae && ! -L $bin/hoshira && ! -e $lib/quickshell ]]
unlink "$bin/sorae"
# A conflicting file can appear between checking and reserving the name.
cat >"$root/mock/ln" <<'EOF'
#!/bin/bash
if [[ ${!#} == "$HOME/.local/bin/hoshira" ]]; then echo occupied >"${!#}"; fi
exec /usr/bin/ln "$@"
EOF
chmod +x "$root/mock/ln"
if tools/install-session; then exit 1; fi
[[ ! -e $bin/sorae && ! -e $lib/quickshell && $(cat "$bin/hoshira") == occupied ]]
unlink "$root/mock/ln"
unlink "$bin/hoshira"
"${1:-$project}/tools/install-session"
if [[ $# == 0 ]]; then
    [[ $bin/hoshira -ef $bin/sorae ]]
    unlink "$bin/hoshira"
fi
mkdir -p "$XDG_CONFIG_HOME/sorae" "$XDG_STATE_HOME/sorae"
start_core "$bin/sorae"
"$bin/sorae" --json config set show_seconds true | jq -e .ok
"$bin/sorae" --json config get | jq -eS '.config | select(.show_seconds)' >"$root/config-before"
stop_core
echo '{}' >"$XDG_STATE_HOME/sorae/activity.json"
echo '{"counts":{"fixture":3},"recent":["fixture"]}' >"$XDG_STATE_HOME/sorae/launcher.json"
sha256sum "$XDG_CONFIG_HOME/sorae/config.json" "$XDG_STATE_HOME/sorae/"{activity,launcher}.json >"$root/sums"
cp -a "$HOME/.local" "$root/previous"
cp -a "$units" "$root/units"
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
    [[ -f $bin/sorae && ! -L $bin/sorae && $bin/hoshira -ef $bin/sorae ]]
    [[ $(readlink "$lib/ui") == "$project/ui" ]]
    hoshira --human help | grep 'Hoshira Shell' >/dev/null
    [[ $(readlink "$bin/hoshira") == sorae ]]
    hoshira --json help >"$root/help"
    sorae --json help | cmp "$root/help" -
    start_core "$bin/hoshira"
    for cli in hoshira sorae; do
        "$cli" --json config get | jq -eS .config | cmp "$root/config-before" -
        "$cli" --json launcher history | jq -e '.history.counts.fixture == 3'
    done
    [[ -S $root/sorae.sock && ! -e $root/hoshira.sock && ! -e $XDG_CONFIG_HOME/hoshira ]]
    stop_core
    sha256sum -c "$root/sums"
done
hoshira --json start
hoshira --json stop
for action in start stop; do
    grep -Fx -- "--user $action sorae-core.service sorae-ui.service" "$root/calls"
done
mkdir "$root/after"
mv "$bin/hoshira" "$root/after/"
mv "$bin/sorae" "$root/after/cli"
mv "$lib" "$root/after/lib"
cp -a "$root/previous/bin/sorae" "$bin/"
cp -a "$root/previous/lib/sorae" "$lib"
cp -a "$root/units"/sorae-{core,ui}.service "$units/"
diff -qr --no-dereference "$root/previous/lib/sorae" "$lib"
diff -qr "$root/units" "$units"
[[ ! -e $bin/hoshira && ! -L $bin/hoshira ]]
cmp "$bin/sorae" "$root/previous/bin/sorae"
[[ $(readlink "$lib/ui") == "$(readlink "$root/previous/lib/sorae/ui")" ]]
start_core "$bin/sorae"
sorae --json config get | jq -eS .config | cmp "$root/config-before" -
sorae --json launcher history | jq -e '.history.counts.fixture == 3'
stop_core
sha256sum -c "$root/sums"
