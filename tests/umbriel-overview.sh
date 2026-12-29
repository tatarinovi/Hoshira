#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-overview-test.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset WAYLAND_DISPLAY DISPLAY UMBRIEL_SOCKET NIRI_SOCKET WAYLAND_SOCKET
export DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/missing DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/missing
cp -r ui "$tmp/"
cp tests/umbriel-overview.qml "$tmp/ui/test.qml"
timeout 9 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q UMBRIEL_OVERVIEW_PASS "$tmp/log"
if grep -E 'ERROR|WARN scene|ReferenceError|TypeError|Binding loop|Unable to assign' "$tmp/log"; then exit 1; fi

if command -v umbriel >/dev/null; then
    cat >"$tmp/config.toml" <<'TOML'
[overview]
zoom = 0.75
background_blur = false
workspace_wallpaper = true
scroll_factor_horizontal = 0.1
scroll_factor_vertical = 10.0
right_button_pan = true
shortcut_keys = "asdjkl"
shortcuts = true
titles = false
close_buttons = true
[overview.spread]
all_workspaces = false
all_outputs = false
workspace_strip = true
[general]
focus_on_activate = false
attach_modal_dialogs = true
honor_restored_maximize = true
show_cheatsheet = false
xwayland = true
xwayland_native_resolution = false
xwayland_xsettings = true
xwayland_primary_output = "DP-1"
nvidia_sync_workaround = true
[screencast]
disable_dynamic_confirmation = false
TOML
    for corner in top_left top_right bottom_left bottom_right; do
        printf '\n[hot_corners.%s]\nenabled = true\ndelay_ms = 0\naction = "overview-open spread"\n' "$corner" >>"$tmp/config.toml"
    done
    umbriel config validate -c "$tmp/config.toml"
fi
