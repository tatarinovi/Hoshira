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
CONF
cat >"$tmp/client.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Wayland
ShellRoot {
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { left: true; top: true; right: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            color: modelData.name === "HEADLESS-1" ? "red" : "blue"
        }
    }
    FloatingWindow {
        implicitWidth: 320
        implicitHeight: 240
        title: "Window"
        color: "#00ff00"
        visible: true
    }
}
QML
quickshell -p "$tmp/client.qml" >"$tmp/client.log" 2>&1 & core=$!
for _ in {1..100}; do
    if umbriel focused-window --json 2>/dev/null | jq -e --argjson pid "$core" '.pid==$pid' >/dev/null; then break; fi
    sleep .05
done
sleep .5
python3 - "$cli" <<'PY'
import json, pathlib, subprocess, sys, time
def rgb(path, width, height):
    raw = subprocess.check_output(["ffmpeg","-v","error","-i",path,"-pix_fmt","rgb24","-f","rawvideo","-"])
    assert len(raw)==width*height*3
    def pixel(x,y):
        start = 3*(width*y+x)
        return tuple(raw[start:start+3])
    return pixel

for i in range(2):
    if i:
        subprocess.run(["umbriel","msg","window-move-to-output-next"],check=True)
        time.sleep(.6)
    output = json.loads(subprocess.check_output(["umbriel","focused-window","--json"]))["output"]
    other = "HEADLESS-2" if output=="HEADLESS-1" else "HEADLESS-1"
    with subprocess.Popen([sys.argv[1],"--json","capture","freeze",other,"false","desktop"],stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True) as proc:
        frozen=json.loads(proc.stdout.readline())
        assert frozen["ok"], frozen
        frame=pathlib.Path(frozen["frame"])
        assert frame.stat().st_mode & 0o777 == 0o600
        assert [s["x"] for s in frozen["outputs"]]==[0,1280]
        pixel=rgb(frame,3840,1080)
        for s in frozen["outputs"]:
            assert pixel(round(s["x"]*1.5)+20,100)==((255,0,0) if s["name"]=="HEADLESS-1" else (0,0,255))
        hit, = frozen["windows"]
        x,y = round((hit["x"]+hit["w"]/2)*1.5),round((hit["y"]+hit["h"]/2)*1.5)
        assert max(pixel(x, y+dy)[1] for dy in (-180, 0, 180)) > 200
        proc.stdin.write("edit-window 0\n")
        proc.stdin.flush()
        window=json.loads(proc.stdout.readline())
        assert window["event"]=="window-saved",window
        assert rgb(window["path"],*( (320,700) if output=="HEADLESS-1" else (480,1050)))(30,30)==(0,255,0)
        proc.stdin.write("cancel\n")
        proc.stdin.flush()
        assert json.loads(proc.stdout.readline())["event"]=="cancelled"
        assert proc.wait(timeout=5)==0 and not frame.parent.exists()
print("DESKTOP_CAPTURE_PASS")
PY
