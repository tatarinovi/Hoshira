#!/usr/bin/env bash
# Fish emits fish_postexec only on an interactive terminal.
set -euo pipefail
home=$(mktemp -d /tmp/hoshira-kitty.XXXXXXXX)
trap 'rm -rf -- "$home"' EXIT
export HOME=$home XDG_CONFIG_HOME=$home/config XDG_DATA_HOME=$home/data XDG_CACHE_HOME=$home/cache
export XDG_RUNTIME_DIR=$home/run XDG_STATE_HOME=$home/state KITTY_WINDOW_ID=1 TERM=dumb
unset SSH_CONNECTION DISPLAY WAYLAND_DISPLAY NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS
mkdir -p "$home/.local/lib/hoshira/ui" "$home/run"
cat >"$home/.local/lib/hoshira/quickshell" <<'STUB'
#!/bin/sh
echo "$@" >> "$HOME/args"
STUB
chmod +x "$home/.local/lib/hoshira/quickshell"
cp integrations/fish/kitty-finish.fish "$home/hook.fish"
{
    sleep .35
    printf '%s\n' 'source $HOME/hook.fish' 'echo quick' 'sleep 10.1; echo private; false' 'sleep .3' 'exit'
} |timeout 18 script -eqc 'fish -N -i' /dev/null >"$home/tty.log"
[[ $(wc -l <"$home/args") -eq 1 ]]
grep -Eq "^ipc -p $home/.local/lib/hoshira/ui call kitty finished [0-9]+ 1$" "$home/args"
echo KITTY_FINISH_PASS
