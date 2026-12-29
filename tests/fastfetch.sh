#!/usr/bin/env bash
# Exercise the installed Fastfetch with a disposable Core and profile only.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-fastfetch.XXXXXXXX)
cleanup() {
    if [[ -n ${core:-} ]]; then
        kill "$core" 2>/dev/null || true
        wait "$core" || true
    fi
    rm -rf -- "$home"
}
trap cleanup EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME="$home/config [test] 'stars'"
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$home/no-bus" SHELL=/bin/bash LC_ALL=C.UTF-8
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER
mkdir -m700 "$XDG_RUNTIME_DIR"
bin=${CARGO_TARGET_DIR:-target}/debug/hoshira
"$bin" core & core=$!
for _ in {1..100}; do
    [[ -S "$XDG_RUNTIME_DIR/hoshira.sock" ]] && break
    sleep 0.02
done
config=$XDG_CONFIG_HOME/fastfetch/config.jsonc
stars=$XDG_CONFIG_HOME/fastfetch/hoshira
enable() {
    "$bin" config set preferences "{\"integrations\":{\"fastfetch\":$1,\"logo\":\"$2\"}}" | jq -e .ok >/dev/null
    "$bin" integrations sync | jq -e '.ok and .issues=={}' >/dev/null
}
"$bin" integrations preview fastfetch | jq -e '.files | length==11' >/dev/null
[[ ! -e "$config" && ! -e "$stars" ]]
enable true hoshira
cp "$config" "$home/default"
for i in {0..9}; do
    fastfetch --file "$stars/$i.txt" --pipe true -s break >"$home/logo"
    grep -Fq 'H O S H I R A' "$home/logo"
    grep -Fq "$(tail -1 "$stars/$i.txt" | sed 's/^[$]2 *//; s/ *$//')" "$home/logo"
done
# Confirm the normal command rerolls the logo without rewriting the profile.
for _ in {1..24}; do
    fastfetch --pipe true -s break | awk '/H O S H I R A/ { getline; print }'
done | sort -u >"$home/rolls"
[[ $(wc -l <"$home/rolls") -gt 1 ]]
cmp "$home/default" "$config"
fastfetch --pipe false >"$home/color"
grep -Fq '38;2;' "$home/color"
grep -Fq 'H O S H I R A' "$home/color"

for width in 32 49 57 58 76 115; do
    script -qec "stty cols $width rows 60; fastfetch --pipe true" /dev/null | tr -d '\r' >"$home/output"
    awk -v width="$width" '
        length > width || /[{}]/ { exit 1 }
        /H O S H I R A/ { logo=NR }
        /╭─/ { top=NR; left=index($0,"╭") }
        /│|╰|├/ && NR>top && top && length != left+31 { exit 1 }
        END { if (!top || !logo || (width<58) != (logo<top)) exit 1 }
    ' "$home/output"
    grep -q '│ Kern  ' "$home/output"
    grep -q '│ CPU   ' "$home/output"
    grep -q '│ RAM   ' "$home/output"
done
fish -n integrations/hoshira.fish
fish --no-config -i -c '
    function fish_greeting
        fastfetch --pipe true
    end
    source integrations/hoshira.fish
    fish_greeting
' >"$home/fish"
[[ $(grep -c 'H O S H I R A' "$home/fish") == 1 ]]
enable true none
[[ ! -e "$stars/0.txt" ]]
enable true system
[[ ! -e "$stars/9.txt" ]]
enable true hoshira
cmp "$home/default" "$config"
enable false hoshira
[[ ! -e "$config" ]]

# Own modules and pre-existing files must survive a theme change and removal.
printf '%s\n' '// personal' '{"modules":["os",],"display":{"separator":" = "}}' >"$config"
printf 'original\n' >"$stars/2.txt"
cp "$config" "$home/personal"
enable true hoshira
"$bin" integrations sync '["#badbee","#125566","#101010","#eeeeee","#bbbbbb","#ddaaaa"]' | jq -e .ok >/dev/null
grep -q '#badbee' "$config"
grep -Fq '"modules":["os",]' "$config"
grep -Fq '// personal' "$config"
cp "$stars/2.txt" "$home/chart"
printf 'manual\n' > "$stars/2.txt"
if "$bin" integrations sync >"$home/conflict"; then exit 1; fi
jq -e '.issues.fastfetch != null' "$home/conflict" >/dev/null
grep -qx manual "$stars/2.txt"
cp "$home/chart" "$stars/2.txt"
enable false hoshira
cmp "$home/personal" "$config"
grep -qx original "$stars/2.txt"
[[ ! -e "$stars/1.txt" ]]
echo FASTFETCH_PASS
