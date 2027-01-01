#!/usr/bin/env bash
# Use only the private headless Wayland pair and synthetic content.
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
CONF
start_core
cp -r ui "$tmp/"
cp tests/clipboard-target.qml "$tmp/ui/shell.qml"
cat >"$tmp/check.inc" <<'QML'
    TestCase {
        id: fixture
        when: false
        function exercise() {
            tryCompare(picker,"width",2560);
            tryCompare(picker,"height",720);
            tryCompare(frozenImage,"status",Image.Ready);
            if (Quickshell.env("SHOT_WINDOW") === "1") {
                tryVerify(() => picker.windows.length > 0);
                const hit = picker.windows[0];
                if (hit.x < picker.viewport.x || hit.x >= picker.viewport.right) return;
                mouseClick(picker, hit.x+40, hit.y+90);
                tryVerify(() => picker.isolated);
                const windowEditor = findChild(picker, "shotEditor");
                verify(windowEditor && windowEditor.controlsVisible);
                compare(windowEditor.leftPx, 0);
                compare(windowEditor.pixelsWide, windowImage.sourceSize.width);
                mouseDrag(picker, hit.x+30, hit.y+50, 90, 80);
                compare(windowEditor.marks.length, 1);
                wait(1100);
                windowEditor.save(true);
                return;
            }
            if (picker.viewport.x !== 0) return;
            picker.shared.output = picker.output;
            tryVerify(() => dock.enabled);
            mouseClick(findChild(dock, "shotScreen"));
            compare(picker.selection.width,1280);
            picker.reset();
            picker.forceActiveFocus();
            mouseClick(findChild(dock, "shotAllScreens"));
            compare(picker.selection.width,2560);
            picker.reset();
            mousePress(picker, 1200, 180);
            mouseMove(picker, 1360, 380);
            mouseRelease(picker, 1360, 380);
            compare(picker.selection.width,160);
            compare(picker.selection.height,200);
            const ed = findChild(picker,"shotEditor");
            verify(ed && ed.controlsVisible);
            compare(ed.pixelsWide,240);
            compare(ed.pixelsHigh,300);
            mouseDrag(picker,1220,225,105,80);
            compare(ed.marks.length,1);
            wait(160);
            ed.save(false);
        }
    }
    Timer {
        interval: 600
        running: true
        onTriggered: {
            try { fixture.exercise(); }
            catch(e) { console.error(e.stack); Qt.exit(1); }
        }
    }
QML
sed -i -e '/^import QtQuick$/a import QtTest' -e "/^    id: picker$/r $tmp/check.inc" "$tmp/ui/modules/RegionPicker.qml"
export SHOT_WINDOW=0
quickshell -p "$tmp/ui" >"$tmp/ui.log" 2>&1 & shell=$!
trap 'kill "$shell" 2>/dev/null || :;tail -16 "$tmp/ui.log";cleanup' EXIT
for _ in {1..80}; do
    if quickshell ipc --pid "$shell" call desktop current >/dev/null 2>&1; then break; fi
    sleep .08
done
sleep .45
quickshell ipc --pid "$shell" call desktop screenshot
for _ in {1..100}; do
    kill -0 "$shell"
    if compgen -G "$tmp/Pictures/Screenshots/*.png" >/dev/null; then break; fi
    sleep .08
done
sleep .2
size=$(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$tmp"/Pictures/Screenshots/*.png)
[[ $size == 240,300 ]]
if grep -E 'TypeError|ReferenceError|Binding loop|Unable to assign|ERROR qml' "$tmp/ui.log"; then exit 1; fi
kill "$shell"
wait "$shell" || :
export SHOT_WINDOW=1
quickshell -p "$tmp/ui" >"$tmp/ui.log" 2>&1 & shell=$!
for _ in {1..80}; do
    if quickshell ipc --pid "$shell" call desktop current >/dev/null 2>&1; then break; fi
    sleep .08
done
sleep .6
quickshell ipc --pid "$shell" call desktop screenshot
for _ in {1..100}; do
    kill -0 "$shell"
    files=("$tmp"/Pictures/Screenshots/*.png)
    if [[ ${#files[@]} == 2 && ! -s "$tmp/original.png" ]]; then
        timeout 1 wl-paste -n -t image/png >"$tmp/original.png" 2>/dev/null || :
    fi
    if [[ ${#files[@]} == 3 ]]; then break; fi
    sleep .08
done
sleep .3
[[ ${#files[@]} == 3 ]]
cmp "$tmp/original.png" "${files[1]}"
timeout 2 wl-paste -n -t image/png | cmp - "${files[2]}"
size() { ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$1"; }
[[ $(size "${files[1]}") == "$(size "${files[2]}")" ]]
if cmp -s "${files[1]}" "${files[2]}"; then exit 1; fi
if grep -E 'TypeError|ReferenceError|Binding loop|Unable to assign|ERROR qml' "$tmp/ui.log"; then exit 1; fi
echo CANVAS_UI_PASS
