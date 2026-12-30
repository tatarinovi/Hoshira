#!/usr/bin/env bash
# No real field, input device, session bus, or user clipboard is involved.
set -euo pipefail
export XDG_CURRENT_DESKTOP=Umbriel QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
source tests/umbriel-headless.inc <<'TOML'
[input.keyboard]
layout = "ru,us"
TOML
export NIRI_SOCKET="$tmp/stale-niri.sock"
# Headless wlroots starts with no keyboard. Keep a virtual seat keyboard
# connected throughout the test. It checks the test server PID and sends no keys.
xml=tests/switcher/virtual-keyboard.xml
wayland-scanner private-code "$xml" "$tmp/virtual-keyboard.c"
wayland-scanner client-header "$xml" "$tmp/virtual-keyboard.h"
cc -Wall -Werror -I"$tmp" "-DTEST_RUNTIME=\"$XDG_RUNTIME_DIR\"" "-DTEST_PID=$server" "-DTEST_DISPLAY=\"$WAYLAND_DISPLAY\"" \
   tests/switcher/keys.c "$tmp/virtual-keyboard.c" $(pkg-config --cflags --libs wayland-client xkbcommon) -o "$tmp/keys"
mkfifo "$tmp/seat"
XKB_DEFAULT_LAYOUT=ru,us "$tmp/keys" <>"$tmp/seat" & keyboard=$!
end_test() {
    local rc=$? job
    if ((rc)) && [[ -f "$tmp/ui.log" ]]; then tail -16 "$tmp/ui.log" >&2; fi
    for job in "${shell:-}" "$keyboard"; do
        if [[ -n $job ]]; then kill "$job" 2>/dev/null || true; wait "$job" || true; fi
    done
    cleanup
    exit "$rc"
}
trap end_test EXIT
start_core
change '{"clipboard_history":true,"privacy":{"clipboard":false}}'
cp -r ui "$tmp"
cp tests/clipboard-target.qml "$tmp/ui/shell.qml"
cat >"$tmp/commands.inc" <<'QML'
        function chooseRow(index:int):void {
            const list = input.findChild(cardLoader.item, "historyList");
            const row = list.itemAtIndex(index);
            const shots = Quickshell.env("HOSHIRA_CLIPBOARD_SHOTS");
            if (shots && index === 1) input.grabImage(card).save(shots + "/history.png");
            input.mouseClick(row, 80, row.height / 2);
        }
        function loaded():bool { return cardLoader.item?.matches?.length === 2; }
        function targetId():string { return tools.clipboardTarget; }
        function count():int { return clips.rows.length; }
        function ready():bool { return clips.ready && tools.link.windows.some(w => w.focused); }
QML
sed -i -e '/^import QtQuick$/a import QtTest' -e '/^    id: tools$/a TestCase { id: input; when: false }' \
    -e "/target:\"desktop\"/r $tmp/commands.inc" "$tmp/ui/layout/DesktopTools.qml"
quickshell -p "$tmp/ui" >"$tmp/ui.log" 2>&1 & shell=$!
call(){ quickshell ipc --pid "$shell" call "$@"; }
wait_value(){
    local expected=$1 value; shift
    for _ in {1..55}; do
        if value=$(call "$@" 2>/dev/null) && [[ $value == "$expected" ]]; then return; fi
        sleep .04
    done
    echo "Timeout: $*"; call desktop current; call desktop targetId; return 1
}
wait_value true desktop ready
printf Hoshira-paste-123 | wl-copy --type "text/plain;charset=utf-8"
wait_value 1 desktop count
printf 'Другой текст' | wl-copy --type "text/plain;charset=utf-8"
wait_value 2 desktop count
open_panel() {
    call desktop clipboard
    wait_value true desktop loaded
    sleep .12
}
open_panel
call desktop chooseRow 1
wait_value Hoshira-paste-123 test value
if [[ -n ${HOSHIRA_CLIPBOARD_SHOTS:-} ]]; then call test capture; fi
echo UMBRIEL_PASTE_PASS
open_panel
call desktop chooseRow 0
wait_value Hoshira-paste-123Hoshira-paste-123 test value
echo UMBRIEL_PASTE_TWICE_PASS
open_panel
call test switchTarget
sleep .3
call desktop chooseRow 0
sleep .55
"$cli" --json desktop get | jq -e 'any(.desktop.windows[]; .focused and .title=="Other window")'
[[ $(call test changed) == false ]]
[[ $(call test value) == Hoshira-paste-123Hoshira-paste-123 ]]
echo UMBRIEL_PASTE_FOCUS_GUARD_PASS
