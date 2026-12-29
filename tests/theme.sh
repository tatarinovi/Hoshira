#!/usr/bin/env bash
# Keep the Core, its client and QtTest away from personal settings.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-theme.XXXXXXXX)
cleanup() {
    if [[ -n ${core:-} ]]; then
        kill "$core" 2>/dev/null || true
        wait "$core" || true
    fi
    rm -rf -- "$home"
}
trap cleanup EXIT
export HOME=$home XDG_RUNTIME_DIR=$home/run XDG_CONFIG_HOME=$home/config
export XDG_CACHE_HOME=$home/cache XDG_STATE_HOME=$home/state XDG_DATA_HOME=$home/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$home/"
cp tests/ConfigObserver.qml "$home/ui/"
cp tests/theme.qml "$home/ui/test.qml"
printf 'P3\n8 1\n255\n255 255 255  255 255 255  255 255 255  0 0 0  0 0 0  255 255 255  255 255 255  255 255 255\n' > "$home/ui/stripe.ppm"
"${CARGO_TARGET_DIR:-target}/debug/hoshira" core & core=$!
timeout 20 quickshell -p "$home/ui/test.qml" 2>&1 | tee "$home/test.log"
grep -q THEME_PASS "$home/test.log"
if grep -E 'ERROR|WARN|FAIL' "$home/test.log"; then exit 1; fi

# A PATH marker makes detection reproducible on machines without Starship.
mkdir -p "$home/bin" "$XDG_CONFIG_HOME"
ln -s /usr/bin/true "$home/bin/starship"
export PATH="$home/bin:$PATH"
printf '# custom\nadd_newline = false\n' > "$home/original.toml"
cp "$home/original.toml" "$XDG_CONFIG_HOME/starship.toml"
cp tests/integration-page.qml "$home/ui/integration-page.qml"
timeout 25 quickshell -p "$home/ui/integration-page.qml" 2>&1 | tee "$home/integrations.log"
grep -q INTEGRATIONS_PAGE_PASS "$home/integrations.log"
if grep -E 'ERROR|WARN|FAIL' "$home/integrations.log"; then exit 1; fi
cmp "$home/original.toml" "$XDG_CONFIG_HOME/starship.toml"

# Exercise discovery and restore without launching any user applications.
bin=${CARGO_TARGET_DIR:-target}/debug/hoshira
for app in fish bat zeditor strata; do ln -s /usr/bin/true "$home/bin/$app"; done
cfg=$XDG_CONFIG_HOME
mkdir -p "$cfg"/{zed,strata,bat}
printf '// retain\n{"theme":"One Dark","tab_size":3,}\n' >"$cfg/zed/settings.json"
printf 'mode = "theme"\ntheme = "tokyo-night"\nshow_hidden = false\n' >"$cfg/strata/settings.toml"
printf '%s\n' '--style=plain' >"$cfg/bat/config"
cp "$cfg/zed/settings.json" "$home/zed.original"
cp "$cfg/bat/config" "$home/bat.original"
"$bin" integrations list | jq -e '.installed|.fish and .bat and .zed and .strata'
apps(){
    "$bin" config set preferences "{\"integrations\":{\"fish\":$1,\"bat\":$1,\"zed\":$1,\"strata\":$1}}" |jq -e .ok
}
sync_colors(){
    "$bin" integrations sync "[\"$1\",\"#125566\",\"#101010\",\"#eeeeee\",\"#bbbbbb\",\"#ddaaaa\"]" | jq -e '.ok and .issues=={}'
}
apps true
sync_colors '#badbee'
grep -q badbee "$cfg/fish/conf.d/hoshira-colors.fish"
grep -q -- '--theme=ansi' "$cfg/bat/config"
grep -q retain "$cfg/zed/settings.json"
grep -q 'theme = "hoshira"' "$cfg/strata/settings.toml"
sed -i 's/show_hidden = false/show_hidden = true/' "$cfg/strata/settings.toml"
sync_colors '#ffabce'
sync_colors '#ffabce'
grep -q ffabce "$cfg/strata/themes/hoshira.toml"
grep -qi ffabce "$cfg"/zed/themes/*.json
# Resolved and cached light/dark palettes must track the automatic theme.
"$bin" config set preferences '{"theme_mode":"schedule"}' | jq -e .ok
for light in true false; do
    "$bin" integrations sync "{\"light\":$light,\"colors\":[\"#ffabce\",\"#125566\",\"#101010\",\"#eeeeee\",\"#bbbbbb\",\"#ddaaaa\"]}" | jq -e .ok
    "$bin" integrations sync | jq -e .ok
    jq -e --argjson light "$light" '.themes[0].appearance == (if $light then "light" else "dark" end)' "$cfg/zed/themes/hoshira.json"
done
apps false
sync_colors '#ffabce'
cmp "$home/zed.original" "$cfg/zed/settings.json"
cmp "$home/bat.original" "$cfg/bat/config"
grep -q 'theme = "tokyo-night"' "$cfg/strata/settings.toml"
grep -q 'show_hidden = true' "$cfg/strata/settings.toml"
[[ ! -e "$cfg/fish/conf.d/hoshira-colors.fish" && ! -e "$cfg/strata/themes/hoshira.toml" ]]
echo APPS_RESTORE_PASS
