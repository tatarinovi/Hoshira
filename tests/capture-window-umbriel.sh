#!/usr/bin/env bash
set -euo pipefail
if [[ ${1:-} != --private ]]; then
    exec env -i PATH="$PATH" LANG=C.UTF-8 CARGO_TARGET_DIR="$(realpath "${CARGO_TARGET_DIR:-target}")" bash "$0" --private
fi
export XDG_CURRENT_DESKTOP=Umbriel QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
source tests/umbriel-headless.inc <<'CONF'
[output.HEADLESS-1]
mode="1280x720@60"
[output.HEADLESS-2]
mode="1920x1080@60"
scale=1.5
[[window_rule]]
match.title="^Private$"
block_capture=true
CONF
cat >"$tmp/client.qml" <<'QML'
import QtQuick
import Quickshell
ShellRoot {
    FloatingWindow {
        title: Quickshell.env("TEST_TITLE")
        color: Quickshell.env("TEST_COLOR")
        implicitWidth: 320
        implicitHeight: 240
        visible: true
    }
}
QML
clients=()
finish() {
    for pid in "${clients[@]}"; do kill "$pid" 2>/dev/null || :; done
    cleanup
}
trap finish EXIT
launch() {
    TEST_COLOR=$1 TEST_TITLE=$2 quickshell -p "$tmp/client.qml" >>"$tmp/client.log" 2>&1 &
    clients+=("$!")
    for _ in {1..100}; do
        if umbriel focused-window --json 2>/dev/null | jq -e --argjson pid "$!" '.pid==$pid' >/dev/null; then break; fi
        sleep .05
    done
    umbriel focused-window --json | jq -e --argjson pid "$!" '.pid==$pid' >/dev/null
    sleep .5
}
red() {
    local path size
    path=$("$cli" --json capture shot window "$@" |jq -er .path)
    test "$(stat -c %a "$path")" = 600
    size=$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$path")
    echo "$size"
    case $(umbriel focused-window --json | jq -r .output) in
        HEADLESS-1) [[ $size == 320,* ]] ;;
        HEADLESS-2) [[ $size == 480,* ]] ;;
        *) exit 1 ;;
    esac
    ffmpeg -loglevel error -i "$path" -pix_fmt rgb24 -f rawvideo - | python3 -c '
import sys
p=sys.stdin.buffer.read()
assert p and min(p[::3])>245 and max(p[1::3])<10 and max(p[2::3])<10'
}
reject() {
    local before
    before=$(find "$tmp/Pictures" -name '*.png' | wc -l)
    if "$cli" --json capture shot window false "$1" >"$tmp/reply"; then exit 1; fi
    jq -e '.ok==false and .error.code=="capture_failed"' "$tmp/reply"
    test "$before" = "$(find "$tmp/Pictures" -name '*.png' | wc -l)"
}
launch red Test
id=$(umbriel focused-window --json|jq -er .id)
first=$(umbriel focused-window --json|jq -er .output)
red false
umbriel msg window-move-to-output-next
sleep .6
test "$(umbriel focused-window --json|jq -er .output)" != "$first"
red true "$id"
launch blue Test
reject "$id"
umbriel msg window-toggle-floating
umbriel msg window-focus "$id"
sleep .6
umbriel windows --json | jq -e '
    length==2 and any(.floating) and any(.active and (.floating|not)) and
    (.[0] as $a | .[1] as $b | $a.output==$b.output and
      $a.x < $b.x+$b.w and $b.x < $a.x+$a.w and
      $a.y < $b.y+$b.h and $b.y < $a.y+$a.h)'
red false "$id"
# First hit is the floating blue window even though the red tile has focus.
output=$(umbriel focused-window --json | jq -er .output)
pick() {
    printf 'window %s\n' "$1" | "$cli" --json capture freeze "$output" false >"$tmp/pick"
}
pick 0
jq -es '.[0].windows | length == 2 and all(.[]; .x>=0 and .x+.w<=1280 and .y>=0 and .y+.h<=720 and (has("id")|not))' "$tmp/pick"
blue=$(jq -ser '.[1].path' "$tmp/pick")
ffmpeg -loglevel error -i "$blue" -pix_fmt rgb24 -f rawvideo - | python3 -c '
import sys
p=sys.stdin.buffer.read()
assert p and min(p[2::3])>245 and max(p[1::3])<10 and max(p[::3])<10'
test "$(umbriel focused-window --json|jq -er .id)" = "$id"
printf 'edit-window 0\ncancel\n' | "$cli" --json capture freeze "$output" false >"$tmp/edit"
jq -es '.[0].window_editor and .[1].event=="window-saved" and .[1].index==0 and .[2].event=="cancelled"' "$tmp/edit"
original=$(jq -ser '.[1].path' "$tmp/edit")
test -s "$original" && test "$original" != "$blue"
cmp "$blue" "$original"
kill "${clients[0]}"
wait "${clients[0]}" || :
sleep .3
reject "$id"
kill "${clients[1]}"
wait "${clients[1]}" || :
launch green Private
reject "$(umbriel focused-window --json|jq -er .id)"
if pick 0; then exit 1; fi
jq -es '(.[0].windows | length) == 1 and .[1].ok == false' "$tmp/pick"
echo WINDOW_CAPTURE_PASS
