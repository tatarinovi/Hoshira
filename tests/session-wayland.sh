#!/usr/bin/env bash
# Exercise a staged release against two isolated Wayland servers. No host user bus.
set -euo pipefail
if [[ ${1:-} != --inside ]]; then
    release=$(readlink -e "${1:?Укажите каталог подготовленного выпуска}")
    root=$(mktemp -d /tmp/hoshira-session.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    mkdir -m700 "$root/run"
    cat > "$root/bus.conf" <<'BUS'
<busconfig><type>session</type><listen>unix:tmpdir=/tmp</listen>
<policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy></busconfig>
BUS
    env -i LANG=C.UTF-8 PATH=/usr/bin HOME="$root" XDG_RUNTIME_DIR="$root/run" XDG_CONFIG_HOME="$root/config" \
        XDG_CACHE_HOME="$root/cache" XDG_DATA_HOME="$root/data" XDG_STATE_HOME="$root/state" \
        LIBGL_ALWAYS_SOFTWARE=1 QT_QUICK_BACKEND=software GALLIUM_DRIVER=llvmpipe LP_NUM_THREADS=2 \
        XDG_SESSION_TYPE=wayland timeout -k 5 120 dbus-run-session --config-file="$root/bus.conf" \
        -- bash "$0" --inside "$release"
    exit
fi
[[ $HOME == /tmp/hoshira-session.* && $XDG_RUNTIME_DIR == "$HOME/run" ]]
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
mkdir -p "$HOME/bin" "$HOME/empty" "$HOME/.local/lib/hoshira/releases" "$XDG_CONFIG_HOME/umbriel"
export PATH="$HOME/bin:$PATH"
for name in loginctl ddcutil powerprofilesctl wpctl pactl nmcli opencode bluetoothctl; do
    printf '#!/bin/sh\nexit 1\n' >"$HOME/bin/$name"
done
# Only the manager is substituted. ExecStart runs the real core and Quickshell.
cat >"$HOME/bin/systemctl" <<'MANAGER'
#!/usr/bin/env bash
set -eu
stop() {
    for item in ui core; do
        file="$HOME/$item.pid"
        if [[ -f $file ]]; then
            pid=$(cat "$file")
            kill "$pid" 2>/dev/null || :
            for _ in {1..80}; do
                if ! kill -0 "$pid" 2>/dev/null || grep -q '^State:.*Z' /proc/"$pid"/status; then break; fi
                sleep .04
            done
            unlink "$file"
        fi
    done
}
case "$*" in
    "--user stop hoshira-ui.service hoshira-core.service") stop; exit 0;;
    "--user restart hoshira-core.service hoshira-ui.service")
        stop
        if [[ -f $HOME/refuse ]]; then
            unlink "$HOME/refuse"
            exit 1
        fi;;
    "--user daemon-reload") exit 0;;
    "--user is-active --quiet hoshira-core.service hoshira-ui.service") exit 3;;
    "--user start hoshira-core.service hoshira-ui.service") ;;
    *) exit 1;;
esac
set -a
source "$XDG_RUNTIME_DIR/hoshira-session.env"
set +a
for key in NIRI_CONFIG NIRI_SOCKET UMBRIEL_CONFIG UMBRIEL_SOCKET; do
    if [[ -z ${!key} ]]; then unset "$key"; fi
done
for item in core ui; do
    "$HOME/.local/lib/hoshira/current/hoshira" --json __release "$item" >"$HOME/$item.log" 2>&1 </dev/null 9>&- &
    echo $! >"$HOME/$item.pid"
done
MANAGER
chmod +x "$HOME/bin/"*
cleanup() {
    ret=$?
    if ((ret)); then
        for file in "$HOME"/*.log; do echo "$file" >&2; tail -12 "$file" >&2; done
    fi
    for f in "$HOME"/*.pid; do if [[ -s $f ]]; then kill "$(cat "$f")" 2>/dev/null || :; fi; done
}
trap cleanup EXIT
release="$HOME/.local/lib/hoshira/releases/test"
cp -a "$2" "$release"
"$release/install-session" --activate "$release"
cli="$HOME/.local/bin/hoshira"
await_socket() {
    for _ in {1..150}; do [[ -S $1 ]] && return; sleep .06; done
    return 1
}
stop_pid() {
    local pid
    pid=$(cat "$HOME/$1.pid")
    kill "$pid" 2>/dev/null || :
    for _ in {1..80}; do
        if ! kill -0 "$pid" 2>/dev/null || grep -q '^State:.*Z' /proc/"$pid"/status; then
            unlink "$HOME/$1.pid"
            return
        fi
        sleep .05
    done
    return 1
}
check_session() {
    "$cli" --json start
    "$cli" --json __release health
    "$cli" --json doctor | jq -ce --arg backend "$1" '
        select(.compatibility.matched and .compatibility.ui_api==.core.ui_api and .compatibility.cli_revision==.core.revision and .core.compositor==$backend and .core.desktop_connected) |
        .core | {compositor,ui_api,revision,capabilities}'
    grep -qx "$2=\"\"" "$XDG_RUNTIME_DIR/hoshira-session.env"
    if [[ -f $HOME/shared ]]; then
        "$cli" --json config get | jq -e '.config.preferences.glass_material=="prism"' >/dev/null
    else
        "$cli" --json config set preferences '{"glass_material":"prism"}' >/dev/null
        touch "$HOME/shared"
    fi
    # Leave the UI up across loss of the shared IPC socket.
    stop_pid core
    "$cli" --json __release core >"$HOME/core.log" 2>&1 & echo $! >"$HOME/core.pid"
    "$cli" --json __release health
    if [[ $1 == niri ]]; then
        local next=$HOME/.local/lib/hoshira/releases/second
        cp -a "$release" "$next"
        touch "$HOME/refuse"
        if HOSHIRA_EXPECTED_RELEASE=$release "$release/install-session" --apply "$next"; then exit 1; fi
        [[ ! -e $HOME/refuse && $cli -ef $release/hoshira ]]
        "$cli" --json __release health
        "$cli" --json config get | jq -e '.config.preferences.glass_material=="prism"'
        printf '%s\n' '{"v":1,"op":"notify","key":"demo","app":"test","summary":"Hello","body":""}' | socat - UNIX-CONNECT:"$XDG_RUNTIME_DIR/hoshira.sock" >/dev/null
        HOSHIRA_EXPECTED_RELEASE=$release "$release/install-session" --apply "$next" >"$HOME/publish"
        jq -es 'any(.[]; .transferred==true)' "$HOME/publish"
        "$cli" --json notifications list | jq -e 'any(.notifications[]; .key=="demo")'
        [[ $cli -ef $next/hoshira ]]
        stop_pid niri
        # Simulate a login manager that keeps the user bus alive across logouts.
        local pid
        pid=$(cat "$HOME/core.pid")
        for _ in {1..70}; do
            if ! kill -0 "$pid" 2>/dev/null || grep -q '^State:.*Z' /proc/"$pid"/status; then break; fi
            sleep .06
        done
        flock -n "$XDG_RUNTIME_DIR/hoshira.lock" true
        echo SESSION_END_PASS
    fi
    stop_pid ui
    stop_pid core
}
: >"$XDG_CONFIG_HOME/umbriel/config.toml"
env -u WAYLAND_DISPLAY WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_LIBINPUT_NO_DEVICES=1 \
    PATH="$HOME/empty" /usr/bin/umbriel -c "$XDG_CONFIG_HOME/umbriel/config.toml" >"$HOME/umbriel.log" 2>&1 &
echo $! >"$HOME/umbriel.pid"
export WAYLAND_DISPLAY=wayland-0 UMBRIEL_SOCKET=$XDG_RUNTIME_DIR/umbriel-wayland-0.sock
export XDG_CURRENT_DESKTOP=umbriel NIRI_SOCKET=$XDG_RUNTIME_DIR/stale.sock
await_socket "$UMBRIEL_SOCKET"
check_session umbriel NIRI_SOCKET

echo 'hotkey-overlay { skip-at-startup; }' >"$HOME/config.kdl"
export XDG_CURRENT_DESKTOP=niri
niri -c "$HOME/config.kdl" >"$HOME/niri.log" 2>&1 &
pid=$!
echo $pid >"$HOME/niri.pid"
for _ in {1..150}; do
    sockets=("$XDG_RUNTIME_DIR"/niri.wayland-*."$pid".sock)
    [[ -S ${sockets[0]} ]] && break
    kill -0 "$pid"
    sleep .05
done
export NIRI_SOCKET=${sockets[0]}
[[ -S $NIRI_SOCKET ]]
name=${NIRI_SOCKET##*/niri.}
export WAYLAND_DISPLAY=${name%.*.sock}
check_session niri UMBRIEL_SOCKET
export WAYLAND_DISPLAY=wayland-0 XDG_CURRENT_DESKTOP=umbriel
check_session umbriel NIRI_SOCKET
echo SESSION_WAYLAND_PASS
