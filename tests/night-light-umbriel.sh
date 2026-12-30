#!/usr/bin/env bash
# Только виртуальные экраны и пустое окружение композитора.
set -euo pipefail
source tests/umbriel-headless.inc </dev/null
await_state() {
    local state
    for _ in {1..100}; do
        state=$("$cli" --json config get | jq '.night_light')
        if jq -e "$1" <<<"$state" >/dev/null; then return; fi
        sleep .03
    done
    echo "$state" >&2
    return 1
}
shader=$tmp/run/hoshira-night-light.glsl
check_effect() {
    umbriel effects --json | jq -e '
        any(.presets[]; .name=="hoshira_night_light" and .state=="compiled")
        and ([.owners[] | select(.type=="output").slots.screen.name] == ["hoshira_night_light","hoshira_night_light"])'
}
check_reset() {
    [[ ! -e $shader ]]
    umbriel effects --json | jq -e '(.presets | length)==0 and all(.owners[] | select(.type=="output"); .slots.screen.name=="")'
}

# На виртуальных выходах без аппаратной гаммы тёплый свет использует шейдер.
start_core
change '{"night_mode":"on","night_filter":"warm","night_kelvin":3500}'
await_state '.applied and .backend=="shader" and .kelvin==3500'
check_effect
cp "$shader" "$tmp/warm"
change '{"night_kelvin":4200}'
await_state '.applied and .backend=="shader" and .kelvin==4200'
check_effect
if cmp -s "$tmp/warm" "$shader"; then exit 1; fi
change '{"night_filter":"mono"}'
await_state '.applied and .backend=="shader" and .kelvin==6500'
check_effect
cp "$shader" "$tmp/mono"
# При штатном завершении возвращаются исходные цвета. Новое ядро читает выбор с диска.
kill -TERM "$core"
wait "$core"
core=
check_reset
start_core
await_state '.applied and .backend=="shader" and .kelvin==6500'
check_effect
cmp "$tmp/mono" "$shader"
change '{"night_filter":"warm","night_kelvin":4800}'
await_state '.applied and .backend=="shader" and .kelvin==4800'
check_effect
if cmp -s "$tmp/mono" "$shader"; then exit 1; fi
change '{"night_mode":"off"}'
for _ in {1..100}; do [[ ! -e $shader ]] && break; sleep .03; done
check_reset

# Имеющийся эффект пользователя должен остаться на обоих выходах.
echo 'vec4 screen(vec2 uv) {return umbriel_sample(uv)*0.9;}' >"$tmp/user.glsl"
umbriel config set effects.preset.user "{kind='screen',shader='$tmp/user.glsl'}"
umbriel config set effects.screen "'user'"
change '{"night_mode":"on","night_filter":"mono"}'
await_state '.active and (.applied|not) and .error!=""'
umbriel effects --json | jq -e 'all(.owners[] | select(.type=="output"); .slots.screen.name=="user")'
[[ ! -e $shader && ! -s $tmp/config.toml ]]
echo NIGHT_LIGHT_UMBRIEL_PASS
