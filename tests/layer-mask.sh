#!/usr/bin/env bash
# Existing optional Pillow runtime only. No ONNX, downloads or personal wallpapers.
set -euo pipefail
py=${1:-$HOME/.local/lib/hoshira/layers/bin/python}
[[ $py == /* && -x $py ]]
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state
unset PIPEWIRE_RUNTIME_DIR PIPEWIRE_REMOTE PIPEWIRE_CORE WAYLAND_SOCKET WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS UMBRIEL_SOCKET NIRI_SOCKET XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP KDE_FULL_SESSION
cp -r ui "$tmp/"
cp tests/layer-mask.qml "$tmp/ui/"
mkdir -p "$tmp/.local/lib/hoshira/layers/bin"
printf '#!/bin/bash\nexec %q "$@"\n' "$py" >"$tmp/.local/lib/hoshira/layers/bin/python"
chmod +x "$tmp/.local/lib/hoshira/layers/bin/python"
MASK_INITIAL=$("$py" -IB tests/layer-mask.py)
export MASK_INITIAL
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 22 quickshell -p "$tmp/ui/layer-mask.qml" >"$tmp/log" 2>&1 || { tail -25 "$tmp/log"; exit 1; }
grep MASK_EDITOR_PASS "$tmp/log"
if grep -E 'ERROR|WARN|Binding loop|TypeError|ReferenceError' "$tmp/log"; then exit 1; fi
if [[ -n ${2:-} ]]; then cp "$tmp/preview.png" "$2"; fi
"$py" -IB - "$tmp/preview.png" <<'PY'
from PIL import Image
import sys
im = Image.open(sys.argv[1])
# Locate the actual preview bounds, including fractional DPR and font scaling.
bg = im.getpixel((0,0))
row = [x for x in range(im.width) if im.getpixel((x,im.height//3)) != bg]
x0, x1 = row[0], row[-1]
top = next(y for y in range(im.height) if im.getpixel((im.width//2,y)) != bg)
def green(u,v):
    return im.getpixel((round(x0+u*(x1-x0)),round(top+v*(x1-x0)*760/1120)))[1]
assert green(.5,.5)<100 and green(.5,.25)>110  # erase and unaffected area
assert green(.22,.5)>110 and green(.8,.45)>110  # brush and lasso
assert green(.1,.25)<100
PY
