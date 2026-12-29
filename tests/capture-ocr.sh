#!/usr/bin/env bash
# Real OCR on a synthetic crop. Use only an offscreen Qt clipboard.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-ocr.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS TESSDATA_PREFIX
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
mkdir -m700 "$XDG_RUNTIME_DIR" "$tmp/bin"
cp -a ui "$tmp/"
cp tests/capture-ocr.qml "$tmp/ui/test.qml"
run() {
    OCR_TEST=$1 timeout 17 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
    grep -q "SHOT_OCR_PASS $1" "$tmp/log"
    if grep -E 'ERROR|TypeError|ReferenceError|Unable to assign|Binding loop|WARN scene' "$tmp/log"; then exit 1; fi
}
image() {
    ffmpeg -y -v error -f lavfi -i color=white:size=1200x800 -vf "$1" -threads 1 -frames:v 1 "$tmp/frame.png"
}
sample="drawtext=text='OUTSIDE':x=160:y=10:fontsize=42,drawtext=text='HELLO HOSHIRA':x=180:y=206:fontsize=55"
cat >"$tmp/bin/local-test" <<'TEST'
#!/bin/sh
case "$1 $2" in
    "models list") echo '{"ok":true,"models":[{"id":"en_ru","installed":true},{"id":"ru_en","installed":false}]}' ;;
    "translate en_ru")
        cat >"$HOME/received"
        echo '{"ok":true,"text":"Привет"}'
        ;;
    *) exit 1 ;;
esac
TEST
chmod +x "$tmp/bin/local-test"
image "$sample"
run fragment
[[ $(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$tmp/result.png") == 750,375 ]]
run full
[[ ! -f $tmp/received ]]
run translation
[[ $(cat "$tmp/received") == HELLO ]]
run direct
[[ $(cat "$tmp/received") == "HELLO HOSHIRA" ]]
if [[ -n ${HOSHIRA_TEST_RUS:-} ]]; then
    models="$XDG_DATA_HOME/hoshira/tessdata"
    mkdir -p "$models"
    ln -s /usr/share/tessdata/eng.traineddata "$models/"
    ln -s "$HOSHIRA_TEST_RUS" "$models/rus.traineddata"
    image "$sample,drawtext=text='ПРИВЕТ':x=180:y=310:fontsize=55"
    run dual
fi
image null
run empty
printf '#!/bin/sh\nexit 127\n' >"$tmp/bin/tesseract"
chmod +x "$tmp/bin/tesseract"
PATH="$tmp/bin:$PATH" run missing
