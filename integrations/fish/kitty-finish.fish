# Only duration and exit status leave this shell, never argv or the working directory.
if status is-interactive; and set -q KITTY_WINDOW_ID; and not set -q SSH_CONNECTION
    function __hoshira_kitty_finish --on-event fish_postexec
        set -l exit_code $status
        test "$CMD_DURATION" -gt 10000; or return
        set -l lib "$HOME/.local/lib/hoshira"
        test -x "$lib/quickshell"; and test -d "$lib/ui"; or return
        command timeout 1 "$lib/quickshell" ipc -p (path resolve "$lib/ui") call kitty finished "$CMD_DURATION" "$exit_code" >/dev/null 2>&1 &
        disown $last_pid
    end
end
