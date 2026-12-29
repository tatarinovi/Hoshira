#!/usr/bin/env bash
# Use only a disposable profile. The compositor validates files without a session.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-umbriel-config.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_CONFIG_HOME=$tmp/config XDG_RUNTIME_DIR=$tmp XDG_CURRENT_DESKTOP=Umbriel
unset NIRI_SOCKET UMBRIEL_SOCKET XDG_SESSION_DESKTOP WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS
cli=${CARGO_TARGET_DIR:-target}/debug/hoshira
conf="$XDG_CONFIG_HOME/umbriel/config.toml"
mkdir -p "$(dirname "$conf")"
get() { "$cli" --json umbriel get; }
apply() { "$cli" --json umbriel apply "$1"; }
get | jq -e '.ok and (.exists|not)' >/dev/null
test ! -e "$conf"
cat >"$tmp/inherited.toml" <<'TOML'
[input.keyboard]
layout = "us"
[keybinds]
"Mod+Return" = { action = "spawn kitty", repeat = false }
[[window_rule]]
match.app_id = "kitty"
TOML
cat >"$conf" <<'TOML'
[include]
files = ["$HOME/inherited.toml"]
[include.optional]
files = ["missing.toml"]
[input.keyboard]
layout = "us,ru" # keep the trailing comment
# the following section is unchanged
[keybinds]
"Mod+Q" = { action = "window-close", repeat = false }
TOML
cp "$conf" "$tmp/before"
cp "$tmp/inherited.toml" "$tmp/base"
info=$(get)
jq -e '.local.input.keyboard.layout=="us,ru" and .inherited.input.keyboard.layout=="us" and .inherited.keybinds["Mod+Return"].repeat==false and .inherited.window_rule[0].match.app_id=="kitty"' <<<"$info" >/dev/null
rev=$(jq -r .revision <<<"$info")
echo '[{"path":["input","keyboard","layout"],"value":"us,de"},{"path":["keybinds","Mod+Q","repeat"],"value":true}]' | apply "$rev" | jq -e '.changed and .local.keybinds["Mod+Q"].repeat' >/dev/null
cmp "$conf.hoshira-backup" "$tmp/before"
grep -F 'layout = "us,de" # keep the trailing comment' "$conf"
grep -F '# the following section is unchanged' "$conf"
cp "$conf" "$tmp/current"
if echo '[{"path":["input","keyboard","layout"]}]' | apply "$rev" >"$tmp/error"; then exit 1; fi
jq -e '.error.code=="conflict"' "$tmp/error" >/dev/null
rev=$(get|jq -er .revision)
if echo '[{"path":["input","keyboard","repeat_rate"],"value":-500}]' | apply "$rev" >"$tmp/error"; then exit 1; fi
jq -e '.error.code=="validation"' "$tmp/error" >/dev/null
cmp "$conf" "$tmp/current"
screen='[{"path":["output","TEST-1","scale"],"value":1.5}]'
echo "$screen" | apply "$rev" >"$tmp/events"
jq -se '.[0].event=="preview" and .[1].reverted' "$tmp/events" >/dev/null
cmp "$conf" "$tmp/current"
printf '%s\nconfirm\n' "$screen" | apply "$rev" | jq -se '.[1].changed and .[1].local.output["TEST-1"].scale==1.5' >/dev/null
rev=$(get | jq -er .revision)
echo '[{"path":["input","keyboard","layout"]},{"path":["window_rule"],"value":[{"match":{"app_id":"firefox"}}]}]' | apply "$rev" |
    jq -e '.changed and .local.input.keyboard.layout==null and .inherited.input.keyboard.layout=="us" and .local.window_rule[0].match.app_id=="firefox"' >/dev/null
cmp "$tmp/inherited.toml" "$tmp/base"
rev=$(get | jq -er .revision)
echo '# external change' >> "$tmp/inherited.toml"
if echo '[{"path":["input","keyboard","layout"],"value":"us"}]' | apply "$rev" >"$tmp/error"; then exit 1; fi
jq -e '.error.code=="conflict"' "$tmp/error" >/dev/null
echo UMBRIEL_CONFIG_PASS
