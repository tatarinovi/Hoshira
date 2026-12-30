#!/usr/bin/env bash
# Только виртуальные экраны и пустое окружение композитора.
set -euo pipefail
cli=${CARGO_TARGET_DIR:-target}/debug/hoshira
tmp=$(mktemp -d /tmp/hoshira-night-umbriel.XXXXXXXX)
core= server=
cleanup() {
    local status=$?
    if (( status )); then tail -40 "$tmp/server.log" >&2; fi
    for pid in "${core:-}" "${server:-}"; do
        if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    done
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_DATA_HOME=$tmp/data XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state
export DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET UMBRIEL_SOCKET NIRI_SOCKET SESSION_MANAGER
mkdir -m700 "$tmp/run" "$tmp/empty"
touch "$tmp/config.toml"
env -i HOME="$HOME" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" XDG_CONFIG_HOME="$XDG_CONFIG_HOME" \
    XDG_CACHE_HOME="$XDG_CACHE_HOME" XDG_DATA_HOME="$XDG_DATA_HOME" XDG_STATE_HOME="$XDG_STATE_HOME" \
    DBUS_SESSION_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SYSTEM_BUS_ADDRESS" \
    WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=2 WLR_LIBINPUT_NO_DEVICES=1 LIBGL_ALWAYS_SOFTWARE=1 \
    PATH="$tmp/empty" "$(command -v umbriel)" -c "$tmp/config.toml" >"$tmp/server.log" 2>&1 &
server=$!
export WAYLAND_DISPLAY=wayland-0 UMBRIEL_SOCKET=$tmp/run/umbriel-wayland-0.sock
for _ in {1..150}; do [[ -S $UMBRIEL_SOCKET ]] && break; kill -0 "$server"; sleep .05; done
[[ -S $UMBRIEL_SOCKET && -S $tmp/run/wayland-0 ]]

start_core() {
    "$cli" core & core=$!
    for _ in {1..100}; do
        if "$cli" --json config get >/dev/null 2>&1; then return; fi
        kill -0 "$core"
        sleep .03
    done
    return 1
}
change() { "$cli" --json config set preferences "$1" >/dev/null; }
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
