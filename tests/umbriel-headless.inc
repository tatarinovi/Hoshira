# Запуск двух выходов с тестовым config.toml из stdin.
cli=${CARGO_TARGET_DIR:-target}/debug/hoshira
tmp=$(mktemp -d /tmp/hoshira-headless.XXXXXXXX)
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
cat > "$tmp/config.toml"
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
