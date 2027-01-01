#!/usr/bin/env bash
# Private Core and test cutout. No personal configuration, ONNX or model downloads.
set -euo pipefail
py=${1:-$HOME/.local/lib/hoshira/layers/bin/python}
bin=${CARGO_TARGET_DIR:-$PWD/target}/debug/hoshira
[[ $py == /* && -x $py && -x $bin ]]
tmp=$(mktemp -d)
cleanup() {
    if [[ -n ${core:-} ]]; then kill "$core" 2>/dev/null || true; wait "$core" || true; fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state
unset PIPEWIRE_RUNTIME_DIR PIPEWIRE_REMOTE PIPEWIRE_CORE WAYLAND_SOCKET WAYLAND_DISPLAY DISPLAY DBUS_SESSION_BUS_ADDRESS UMBRIEL_SOCKET NIRI_SOCKET XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP KDE_FULL_SESSION
mkdir -m700 "$tmp/run"
cp -r ui "$tmp/"
cp tests/layer-gallery.qml "$tmp/ui/"
mkdir -p "$tmp/.local/lib/hoshira/layers/bin"
printf '#!/bin/bash\nexec %q "$@"\n' "$py" >"$tmp/.local/lib/hoshira/layers/bin/python"
chmod +x "$tmp/.local/lib/hoshira/layers/bin/python"
MASK_INITIAL=$("$py" -IB tests/layer-mask.py)
export MASK_INITIAL
"$bin" core >"$tmp/core.log" 2>&1 & core=$!
for _ in {1..100}; do [[ -S $tmp/run/hoshira.sock ]] && break; sleep .03; done
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software timeout 23 quickshell -p "$tmp/ui/layer-gallery.qml" >"$tmp/log" 2>&1 || { tail -20 "$tmp/log"; exit 1; }
grep LAYER_GALLERY_PASS "$tmp/log"
if grep -E 'ERROR|WARN|Binding loop|TypeError|ReferenceError' "$tmp/log"; then exit 1; fi
