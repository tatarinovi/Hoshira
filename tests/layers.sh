#!/usr/bin/env bash
# Optional real balanced profile. Requires a prepared venv and both pinned models.
set -euo pipefail
runtime=${1:?absolute path to directory containing env and models}
[[ "$runtime" == /* ]]
"$runtime/env/bin/python" -IB tests/layer-input.py
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CACHE_HOME=$tmp/cache XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET UMBRIEL_SOCKET DBUS_SESSION_BUS_ADDRESS
base=$tmp/.local/lib/hoshira/layers
mkdir -m700 -p "$base" "$tmp/run"
ln -s "$runtime/env/pyvenv.cfg" "$base/pyvenv.cfg"
ln -s "$runtime/env/lib" "$base/lib"
ln -s "$runtime/env/bin" "$base/bin"
ln -s "$runtime/models" "$base/models"
cp -r ui "$tmp/"
cp tests/layers.qml "$tmp/ui/"
sha256sum "$tmp/ui/assets/dusk.png" >"$tmp/hash"
timeout 100 quickshell -p "$tmp/ui/layers.qml" >"$tmp/log" 2>&1 || { tail -24 "$tmp/log"; exit 1; }
if grep -E 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign' "$tmp/log"; then exit 1; fi
sha256sum -c "$tmp/hash"
test -s "$tmp/layers.png"
if [[ -n ${2:-} ]]; then cp "$tmp/layers.png" "$2"; fi
echo LAYER_RENDER_PASS
"$runtime/env/bin/python" -IB - "$tmp" <<'PY'
from pathlib import Path
import sys
from PIL import Image
import numpy as np
root = Path(sys.argv[1])
plain = np.asarray(Image.open(root/'plain.png').convert('RGB'),dtype=int)
masked = np.asarray(Image.open(root/'layers.png').convert('RGB'),dtype=int)
mask = Image.open(next((root/'cache/hoshira/layers').glob('*/mask.png')))
alpha = np.asarray(mask.resize((plain.shape[1],plain.shape[0])))
changed = np.max(abs(plain-masked), axis=2)>60
# Actual occlusion, not just a loaded image or an opaque clock.
assert np.count_nonzero(changed & (alpha>180)) > 50
assert np.count_nonzero(changed & (alpha<30)) < 20
back = np.asarray(Image.open(root/'note-back.png').convert('RGB'),dtype=int)
front = np.asarray(Image.open(root/'note-front.png').convert('RGB'),dtype=int)
note = np.max(abs(back-front), axis=2)>60
assert np.count_nonzero(note & (alpha>180)) > 500
assert np.count_nonzero(note & (alpha<30)) < 20
print('LAYER_OCCLUSION_PASS')
PY
