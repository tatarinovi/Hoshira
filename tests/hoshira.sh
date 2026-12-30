#!/usr/bin/env bash
# Exercise real release snapshots with no host profile, package manager or session bus.
set -euo pipefail
root=$(mktemp -d /tmp/hoshira-install.XXXXXXXX)
trap 'rm -rf -- "$root"' EXIT
export CARGO_HOME=${CARGO_HOME:-$HOME/.cargo} RUSTUP_HOME=${RUSTUP_HOME:-$HOME/.rustup} CARGO_NET_OFFLINE=true
export HOME=$root XDG_CONFIG_HOME=$root/config XDG_STATE_HOME=$root/state XDG_RUNTIME_DIR=$root/run
export XDG_DATA_HOME=$root/data XDG_CACHE_HOME=$root/cache
unset WAYLAND_DISPLAY DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET DBUS_SESSION_BUS_ADDRESS
bin=$HOME/.local/bin
lib=$HOME/.local/lib/hoshira
units=$XDG_CONFIG_HOME/systemd/user
mkdir -pm700 "$bin" "$root/mock" "$root/run"
export PATH="$root/mock:$bin:$PATH"
cat >"$root/mock/systemctl" <<'SH'
#!/bin/sh
echo "$*" >>"$HOME/calls"
case "$*" in *is-active*) exit 3;; esac
SH
cat >"$root/mock/quickshell" <<'SH'
#!/bin/sh
if [ "$1" = ipc ]; then echo "$*"; else test "$1" = --private-check-compat; fi
SH
printf '#!/bin/sh\ntest -f "$3" && test -f "$4" && test ! -e "$HOME/fail"\n' >"$root/mock/systemd-analyze"
cat >"$root/mock/busctl" <<'SH'
#!/bin/bash
printf 'as 1 "org.freedesktop.impl.portal.desktop.%s"\n' "${PORTAL:-gtk}"
SH
chmod +x "$root/mock/"*
candidate=$(tools/install-session --stage)
activate() { tools/install-session --activate "$candidate"; }
[[ ! -e $lib/current && ! -e $bin/hoshira ]]
[[ $(cat "$candidate/revision") == "$(git rev-parse HEAD)" ]]
cmp "$candidate/ui/services/CoreLink.qml" <(git show HEAD:ui/services/CoreLink.qml)
echo occupied >"$bin/hoshira"
chmod +x "$bin/hoshira"
if activate; then exit 1; fi
[[ ! -e $lib/quickshell && $(cat "$bin/hoshira") == occupied ]]
mv "$bin/hoshira" "$root/occupied"
for target in missing "$root/occupied" $'hoshira\n'; do
    ln -sT "$target" "$bin/hoshira"
    if activate; then exit 1; fi
    [[ -L $bin/hoshira && ! -e $lib/quickshell ]]
    unlink "$bin/hoshira"
done
cat >"$root/mock/ln" <<'SH'
#!/bin/bash
if [[ ${!#} == "$HOME/.local/bin/hoshira" ]]; then echo occupied >"${!#}"; fi
exec /usr/bin/ln "$@"
SH
chmod +x "$root/mock/ln"
if activate; then exit 1; fi
[[ ! -e $lib/quickshell && $(cat "$bin/hoshira") == occupied ]]
unlink "$root/mock/ln"
unlink "$bin/hoshira"
touch "$root/fail"
if activate; then exit 1; fi
[[ ! -L $lib/current && ! -L $bin/hoshira && ! -L $units/hoshira-core.service ]]
unlink "$root/fail"
XDG_CURRENT_DESKTOP=niri activate 2>"$root/warnings"
grep -Fq xdg-desktop-portal-gnome "$root/warnings"
[[ $bin/hoshira -ef $candidate/hoshira && $lib/ui -ef $candidate/ui ]]
[[ $(find "$units" -name '*.service' -printf '%f\n' | sort) == $'hoshira-core.service\nhoshira-ui.service' ]]
grep -F 'current/hoshira --json __release core' "$units/hoshira-core.service"
grep -F 'current/hoshira --json __release ui' "$units/hoshira-ui.service"
grep -F 'call hoshiraDev reload' "$units/hoshira-ui.service"
hoshira --json help | jq -e '.ok and (.commands | length > 40)'
hoshira --human help | grep 'Hoshira Shell' >/dev/null
if hoshira --json start; then exit 1; fi
if grep -q 'user start' "$root/calls"; then exit 1; fi
tools/install-session --rollback
[[ ! -L $lib/current && ! -L $bin/hoshira ]]
# Both legacy launchers and Niri's explicit IPC paths must converge, without config edits.
legacy=$HOME/.local/lib/hoshira-umbriel
mkdir -p "$legacy" "$XDG_CONFIG_HOME"/{hoshira,umbriel,niri} "$XDG_STATE_HOME/hoshira"
cp "$candidate/hoshira" "$bin/hoshira"
cp "$candidate/hoshira" "$legacy/hoshira"
echo old >"$legacy/revision"
echo hoshira-umbriel-start.lock >"$legacy/session"
ln -s "$PWD/ui" "$lib/ui"
echo 'autostart=[]' >"$XDG_CONFIG_HOME/umbriel/config.toml"
echo 'input {}' >"$XDG_CONFIG_HOME/niri/config.kdl"
echo '{"version":1,"show_seconds":true}' >"$XDG_CONFIG_HOME/hoshira/config.json"
echo '{"counts":{"fixture":3},"recent":["fixture"]}' >"$XDG_STATE_HOME/hoshira/launcher.json"
sha256sum "$XDG_CONFIG_HOME"/*/config.* "$XDG_STATE_HOME/hoshira/launcher.json" >"$root/sums"
XDG_CURRENT_DESKTOP=niri PORTAL=gnome activate 2>"$root/warnings" || { cat "$root/warnings"; exit 1; }
if grep -Fq xdg-desktop-portal-gnome "$root/warnings"; then exit 1; fi
[[ $legacy/hoshira -ef $bin/hoshira ]]
expected="ipc -p $candidate/ui call launcher toggle"
[[ $("$legacy/session" ipc launcher toggle) == "$expected" ]]
[[ $("$lib/quickshell" ipc -p "$PWD/ui" call launcher toggle) == "$expected" ]]
[[ $("$lib/quickshell" ipc -p /other call other test) == 'ipc -p /other call other test' ]]
# Wrong schema, modified UI and mismatched API all fail before pointer change.
other=$lib/releases/other
cp -a "$candidate" "$other"
sed -i 's/requiredApi: [0-9]*/requiredApi: 1/' "$other/ui/services/CoreLink.qml"
if tools/install-session --activate "$other"; then exit 1; fi
cp "$candidate/ui/services/CoreLink.qml" "$other/ui/services/"
echo '// damage' >>"$other/ui/shell.qml"
if tools/install-session --activate "$other"; then exit 1; fi
cp "$candidate/ui/shell.qml" "$other/ui/"
cp "$XDG_CONFIG_HOME/hoshira/config.json" "$root/profile"
echo '{"version":100000}' >"$XDG_CONFIG_HOME/hoshira/config.json"
if tools/install-session --activate "$other"; then exit 1; fi
grep 100000 "$XDG_CONFIG_HOME/hoshira/config.json"
mv "$root/profile" "$XDG_CONFIG_HOME/hoshira/config.json"
[[ $(readlink "$lib/current") == "$candidate" ]]
tools/install-session --rollback
[[ ! -L $bin/hoshira && ! -L $legacy/hoshira && $(readlink "$lib/ui") == "$PWD/ui" ]]
grep -qx hoshira-umbriel-start.lock "$legacy/session"
sha256sum -c "$root/sums"
echo HOSHIRA_PASS
