#!/usr/bin/env bash
# Real editor and PNG exporter, entirely synthetic input, no desktop connection.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-editor.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset UMBRIEL_SOCKET XDG_SESSION_DESKTOP DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/capture-editor.qml "$tmp/ui/test.qml"
for scale in 100 125; do
    w=$((960*scale/100)); h=$((640*scale/100))
    ffmpeg -y -v error -f lavfi -i "testsrc=size=${w}x${h}" -frames:v 1 "$tmp/frame.png"
    timeout 12 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
    grep -q SHOT_EDITOR_PASS "$tmp/log"
    if grep -E "TypeError|ReferenceError|Unable to assign|Binding loop|ERROR scene|WARN scene" "$tmp/log"; then exit 1;fi
    w=$((600*scale/100)); h=$((300*scale/100))
    [[ $(ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$tmp/marked.png") == "$w,$h" ]]
    ffmpeg -y -v error -i "$tmp/frame.png" -vf "format=rgb24,crop=$w:$h:$scale:$((80*scale/100))" -frames:v 1 -f rawvideo "$tmp/base.rgb"
    ffmpeg -y -v error -i "$tmp/marked.png" -pix_fmt rgb24 -frames:v 1 -f rawvideo "$tmp/marked.rgb"
    python3 - "$tmp/base.rgb" "$tmp/marked.rgb" "$scale" <<'PY'
import sys
a,b = (open(p,'rb').read() for p in sys.argv[1:3])
scale=int(sys.argv[3])/100
width,height=int(600*scale),int(300*scale)
assert len(a)==len(b)==width*height*3
def changes(left,top,right,bottom):
    i=(n*width+m for n in range(int(top*scale),int(bottom*scale)) for m in range(int(left*scale),int(right*scale)))
    return sum(a[k*3:k*3+3]!=b[k*3:k*3+3] for k in i)
for region in [(42,42,170,120),(210,35,345,120),(360,39,490,110),
               (490,40,530,80),(535,50,575,90),(410,175,510,225),(42,190,322,250)]:
    assert changes(*region)>40, region
# No stale pixels at old arrow start or selection handles during export.
assert changes(24,22,40,40)==0
assert changes(206,31,213,38)==0
print("Shot editor: edits and crop OK",width,height)
PY
    if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then cp "$tmp/marked.png" "$HOSHIRA_TEST_SHOTS/marked-$scale.png"; fi
done
