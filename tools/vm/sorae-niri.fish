# Only the interactive login on tty1. Leave tty2 available for recovery.
if status is-interactive; and status is-login; and test -z "$WAYLAND_DISPLAY"; and test -z "$DISPLAY"; and test (tty) = /dev/tty1
    exec niri-session
end
