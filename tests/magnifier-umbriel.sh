#!/usr/bin/env bash
# Только виртуальные экраны. Все привязки и эффекты принадлежат тестовому сеансу.
set -euo pipefail
source tests/umbriel-headless.inc <<'TOML'
[keybinds]
"Alt" = "spawn hoshira magnifier tap"
"Mod+WheelUp" = "window-focus-left"
"Alt+Space" = "overview-toggle"

[effects]
cursor = "glow"
[effects.preset.glow]
kind = "cursor"
radius = 96
shader = "/usr/share/umbriel/effects/cursor/glow/shader.glsl"
TOML
shader=$tmp/run/hoshira-magnifier/lens.glsl
lens() { "$cli" --json magnifier "$1"; }
check_lens() {
    umbriel effects --json | jq -e '
        .cursor.name=="hoshira_magnifier" and
        any(.presets[]; .name=="hoshira_magnifier" and .kind=="cursor" and .state=="compiled")' >/dev/null
}
check_reset() {
    [[ ! -e $shader ]]
    umbriel effects --json | jq -e '
        .cursor.name=="glow" and all(.presets[]; .name!="hoshira_magnifier")' >/dev/null
    umbriel config get keybinds --json | cmp "$tmp/keys" -
    cmp "$tmp/original" "$tmp/config.toml"
}

cp "$tmp/config.toml" "$tmp/original"
umbriel config get keybinds --json >"$tmp/keys"
start_core
lens tap | jq -e '.magnifier.active==false'
sleep .4
lens tap | jq -e '.magnifier.active==false'
lens tap | jq -e '.magnifier.active and .magnifier.options.zoom==200'
check_lens
umbriel config get keybinds --json | jq -e '
    (.value | length)==8 and (.value.Escape|endswith(" magnifier off")) and
    (.value["Ctrl+WheelUp"]|endswith(" magnifier zoom-in")) and
    (.value["Shift+WheelDown"]|endswith(" magnifier shrink"))'
lens zoom-in | jq -e '.magnifier.options.zoom==300'
check_lens
grep -q '1.0 / 3.00' "$shader"
lens grow | jq -e '.magnifier.options.size==300'
umbriel config get effects.preset.hoshira_magnifier --json | jq -e '.value.radius==158'
lens tap
lens tap | jq -e '.magnifier.active==false'
check_reset

# Если пользователь переназначил Mod, сохраняем и эквивалентные сочетания.
umbriel config set general.mod_key '"Ctrl"'
lens on
umbriel config get keybinds --json | jq -e '.value["Ctrl+WheelUp"]==null and .value["Mod+WheelUp"]=="window-focus-left"'
lens off
umbriel config unset general.mod_key
check_reset

# После смены эффекта другим клиентом off должен оставить его выбор.
lens on
umbriel config set effects.cursor '"glow"'
lens off
umbriel config get effects.cursor --json | jq -e '.override and .value=="glow"'
umbriel config unset effects.cursor
check_reset

change '{"magnifier":{"zoom":1200,"size":900,"shape":"square","crisp":true}}'
lens toggle | jq -e '.magnifier.options=={zoom:1200,size:900,shape:"square",crisp:true}'
check_lens
grep -q 'if (!true)' "$shader"
grep -q 'if (true)' "$shader"
lens zoom-in | jq -e '.magnifier.options.zoom==1200'
lens grow | jq -e '.magnifier.options.size==900'
lens zoom-out | jq -e '.magnifier.options.zoom==800'
lens shrink | jq -e '.magnifier.options.size==880'
lens off
check_reset
lens on | jq -e '.magnifier.options.size==900 and .magnifier.options.zoom==1200'
kill -TERM "$core"
wait "$core"
core=
check_reset
start_core
lens on
kill -KILL "$core"
wait "$core" 2>/dev/null || true
core=
start_core
check_reset

# Конфликты при открытии и смена назначения другим клиентом.
umbriel config set 'keybinds."Control+WheelUp"' '"overview-open"'
umbriel config set 'global_shortcuts."org.example.App".stop' '"Escape"'
lens on
umbriel config get keybinds --json | jq -e '
    .value["Control+WheelUp"]=="overview-open" and .value.Escape==null and .value["Ctrl+WheelUp"]==null'
umbriel config set 'keybinds."Shift+WheelDown"' '"overview-close"'
lens off
umbriel config get keybinds --json | jq -e '
    .value["Shift+WheelDown"]=="overview-close" and .value["Control+WheelUp"]=="overview-open"'
umbriel config set effects.cursor '"glow"'
if lens toggle; then exit 1; fi
umbriel config get effects.cursor --json | jq -e '.override and .value=="glow"'
[[ ! -e $shader ]]
umbriel config unset effects.cursor
echo '// вручную' > "$shader"
if lens on; then exit 1; fi
grep -Fxq '// вручную' "$shader"
cmp "$tmp/original" "$tmp/config.toml"
echo MAGNIFIER_UMBRIEL_PASS
