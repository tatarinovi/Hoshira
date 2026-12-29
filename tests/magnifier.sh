#!/usr/bin/env bash
# Biri only. Never send keyboard events to the desktop.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export CARGO_HOME="${CARGO_HOME:-$HOME/.cargo}" RUSTUP_HOME="${RUSTUP_HOME:-$HOME/.rustup}"
export HOME=$tmp XDG_CONFIG_HOME=$tmp/config XDG_RUNTIME_DIR=$tmp/run
unset NIRI_SOCKET DISPLAY WAYLAND_DISPLAY NIRI_CONFIG
root=$XDG_CONFIG_HOME/niri
keys=$root/cfg/keybinds.kdl
state=$root/cfg/hoshira-magnifier.kdl
helper=$HOME/.local/lib/hoshira/hoshira-magnifier
mkdir -m700 -p "$root/cfg" "$XDG_RUNTIME_DIR"
echo 'include "cfg/keybinds.kdl"' > "$root/config.kdl"
cat > "$keys" <<'KDL'
binds {
    Mod+WheelScrollUp { focus-workspace-up; }
    Mod+Shift+WheelScrollDown { focus-column-right; }
    Alt+Space { toggle-overview; }
    Mod+Ctrl+Escape { toggle-keyboard-shortcuts-inhibit; }
}
KDL
tools/install-magnifier --check
[[ ! -e $state && ! -e $helper ]]
tools/install-magnifier
tools/install-magnifier
[[ $(grep -c 'hoshira-magnifier' "$keys") == 1 ]]
[[ $(grep -c 'hoshira-magnifier' "$root/config.kdl") == 1 ]]
grep -q 'Alt+Space' "$keys"
off() { grep -Fxq '// Hoshira magnifier off' "$state" && ! grep -q 'Escape' "$state"; }
on() {
    "$helper" render active | cmp "$state" -
    [[ $(grep -c 'WheelScroll' "$state") == 4 ]]
    ! grep -q niri_time "$state"
    niri validate -c "$root/config.kdl"
}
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
file=$root/cfg/hoshira-magnifier.kdl
if grep -q 'magnifier off' "$file"; then
    echo off
else
    grep -q 'hide-after-inactive-ms 0' "$file"
    grep -q 'opacity 0.0' "$file"
    if grep -q 'niri_time / 0.160' "$file"; then
        echo in
    elif grep -q 'niri_time / 0.130' "$file"; then
        echo out
    else
        grep -q 'redraw "on-damage"' "$file"
        echo active
    fi
fi >> "$HOME/sequence"
SCRIPT
chmod +x "$tmp/bin/niri"
(
    export NIRI_SOCKET="$tmp/test.sock" PATH="$tmp/bin:$PATH"
    double
    "$helper" off
)
printf '%s\n' in active out off | cmp - "$tmp/sequence"
off
"$helper" zoom-in
"$helper" grow
off
mkdir -p "$XDG_CONFIG_HOME/hoshira"
prefs=$XDG_CONFIG_HOME/hoshira/config.json
echo '{"preferences":{"magnifier":{"zoom":300,"size":320,"shape":"square","crisp":true}}}' > "$prefs"
cp "$prefs" "$tmp/original"
double
on
grep -q 'cursor-radius 168' "$state"
grep -q 'if (!true)' "$state"
grep -q 'if (true)' "$state"
grep -q 'mix(1.0, 3.00, progress)' "$state"
"$helper" zoom-in
"$helper" grow
grep -q 'cursor-radius 178' "$state"
grep -q 'mix(1.0, 4.00, progress)' "$state"
"$helper" zoom-out
"$helper" shrink
on
# A burst must preserve every step across processes and keep both axes independent.
pids=()
for tick in grow zoom-in grow zoom-in; do
    "$helper" "$tick" &
    pids+=("$!")
done
for pid in "${pids[@]}"; do wait "$pid"; done
grep -q 'cursor-radius 188' "$state"
grep -q 'mix(1.0, 6.00, progress)' "$state"
niri validate -c "$root/config.kdl"
double
off
double
on
"$helper" shrink &
pid=$!
"$helper" off
wait "$pid"
off
cmp "$prefs" "$tmp/original"
echo '{"preferences":{"magnifier":{"zoom":1200,"size":900,"shape":"circle","crisp":false}}}' > "$prefs"
double
"$helper" grow
"$helper" zoom-in
on
grep -q 'cursor-radius 458' "$state"
grep -q 'mix(1.0, 12.00, progress)' "$state"
"$helper" off
echo '{"preferences":{"magnifier":{"zoom":150,"size":120,"shape":"circle","crisp":false}}}' > "$prefs"
double
"$helper" shrink
"$helper" zoom-out
on
grep -q 'cursor-radius 68' "$state"
grep -q 'mix(1.0, 1.50, progress)' "$state"
"$helper" off
echo '{"preferences":{"magnifier":{"zoom":0,"size":20,"shape":"circle","crisp":false}}}' > "$prefs"
double
on
grep -q 'cursor-radius 148' "$state"
grep -q 'mix(1.0, 2.00, progress)' "$state"
"$helper" off
"$helper" render in > "$state"
"$helper" off
off
echo '    Shift+WheelScrollDown { focus-column-left; }' > "$root/cfg/animation.kdl"
if double; then exit 1; fi
off
# Respect other shaders and refuse to replace a hand-edited include.
echo 'global-shader { enable; }' > "$root/cfg/animation.kdl"
if double; then exit 1; fi
off
echo '// user' > "$state"
if "$helper" off; then exit 1; fi
grep -Fxq '// user' "$state"
echo 'MAGNIFIER_PASS'
