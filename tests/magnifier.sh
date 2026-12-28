#!/usr/bin/env bash
# Biri only. Never send keyboard events to the desktop.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_CONFIG_HOME=$tmp/config XDG_RUNTIME_DIR=$tmp/run
unset NIRI_SOCKET DISPLAY WAYLAND_DISPLAY NIRI_CONFIG
root=$XDG_CONFIG_HOME/niri
keys=$root/cfg/keybinds.kdl
state=$root/cfg/sorae-magnifier.kdl
helper=$HOME/.local/lib/sorae/sorae-magnifier
mkdir -m700 -p "$root/cfg" "$XDG_RUNTIME_DIR"
echo 'include "cfg/keybinds.kdl"' > "$root/config.kdl"
cat > "$keys" <<'KDL'
binds {
    Alt+Space { toggle-overview; }
    Mod+Ctrl+Escape { toggle-keyboard-shortcuts-inhibit; }
}
KDL
tools/install-magnifier --check
[[ ! -e $state && ! -e $helper ]]
tools/install-magnifier
tools/install-magnifier
[[ $(grep -c 'sorae-magnifier' "$keys") == 1 ]]
[[ $(grep -c 'sorae-magnifier' "$root/config.kdl") == 1 ]]
grep -q 'Alt+Space' "$keys"
off() { grep -Fxq '// Sorae magnifier off' "$state" && ! grep -q 'Escape' "$state"; }
on() { cmp "$state" integrations/biri/magnifier.kdl; niri validate -c "$root/config.kdl"; }
double() { "$helper" tap; "$helper" tap; }
off
"$helper" tap
sleep 0.42
"$helper" tap
off
"$helper" tap
on
double
off
double
on
"$helper" tap
"$helper" off
off
"$helper" tap
off
"$helper" off
# Record only calls to the test compositor, and validate each intermediate state.
mkdir "$tmp/bin"
export REAL_NIRI=$(command -v niri)
cat > "$tmp/bin/niri" <<'SCRIPT'
#!/usr/bin/env bash
set -eu
[[ $* == "msg action load-config-file" ]]
root=$XDG_CONFIG_HOME/niri
"$REAL_NIRI" validate -c "$root/config.kdl"
file=$root/cfg/sorae-magnifier.kdl
if grep -q 'magnifier off' "$file"; then
    echo off
else
    grep -q 'hide-after-inactive-ms 0' "$file"
    grep -q 'opacity 0.0' "$file"
    sed -n 's|.*lib/sorae/\(magnifier.*\.frag\)".*|\1|p' "$file"
fi >> "$HOME/sequence"
SCRIPT
chmod +x "$tmp/bin/niri"
(
    export NIRI_SOCKET="$tmp/test.sock" PATH="$tmp/bin:$PATH"
    double
    "$helper" off
)
printf '%s\n' magnifier-in.frag magnifier.frag magnifier-out.frag off | cmp - "$tmp/sequence"
for direction in in out; do
    grep -q niri_time "$HOME/.local/lib/sorae/magnifier-$direction.frag"
done
! grep -q niri_time "$HOME/.local/lib/sorae/magnifier.frag"
off
# Respect other shaders and refuse to replace a hand-edited include.
echo 'global-shader { enable; }' > "$root/cfg/animation.kdl"
if double; then exit 1; fi
off
echo '// user' > "$state"
if "$helper" off; then exit 1; fi
grep -Fxq '// user' "$state"
echo 'MAGNIFIER_PASS'
