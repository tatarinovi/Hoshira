#!/usr/bin/env bash
# Isolated install; optional argument is an already built pre-migration checkout.
set -euo pipefail
project=$PWD
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export HOME=$root XDG_CONFIG_HOME=$root/config XDG_STATE_HOME=$root/state XDG_RUNTIME_DIR=$root
unset WAYLAND_DISPLAY DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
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
"${1:-$project}/tools/install-session"
if [[ $# == 0 ]]; then
    [[ $bin/hoshira -ef $bin/sorae ]]
    unlink "$bin/hoshira"
fi
mkdir -p "$XDG_CONFIG_HOME/sorae" "$XDG_STATE_HOME/sorae"
echo '{"show_seconds":true}' >"$XDG_CONFIG_HOME/sorae/config.json"
echo '{}' >"$XDG_STATE_HOME/sorae/activity.json"
sha256sum "$XDG_CONFIG_HOME/sorae/config.json" "$XDG_STATE_HOME/sorae/activity.json" >"$root/sums"
cp -a "$HOME/.local" "$root/previous"
cp -a "$units" "$root/units"
for pass in 1 2; do
    tools/install-session "$lib/quickshell"
    [[ -f $bin/sorae && ! -L $bin/sorae && $bin/hoshira -ef $bin/sorae ]]
    [[ $(readlink "$lib/ui") == "$project/ui" ]]
    hoshira --human help | grep 'Hoshira Shell' >/dev/null
    cmp <(hoshira --json help) <(sorae --json help)
    sha256sum -c "$root/sums"
done
hoshira --json start
hoshira --json stop
for action in start stop; do
    grep -Fx -- "--user $action sorae-core.service sorae-ui.service" "$root/calls"
done
unlink "$bin/hoshira"
cp -aT "$root/previous" "$HOME/.local"
cp -aT "$root/units" "$units"
[[ ! -e $bin/hoshira && ! -L $bin/hoshira ]]
cmp "$bin/sorae" "$root/previous/bin/sorae"
[[ $(readlink "$lib/ui") == "$(readlink "$root/previous/lib/sorae/ui")" ]]
sorae --json help >/dev/null
sha256sum -c "$root/sums"
