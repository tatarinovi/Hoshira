#!/usr/bin/env bash
# Rebuild from source, then exercise the actual saved files with a fresh process.
set -euo pipefail
cd "$(dirname "$0")/.."
blender=${BLENDER_BIN:-$(command -v blender || true)}
blender=${blender:-"$HOME/.steam/steam/steamapps/common/Blender/blender"}
if [[ ! -x $blender ]]; then
    echo 'Укажите путь к Blender 5.3 в BLENDER_BIN' >&2
    exit 1
fi
tmp=$(mktemp -d /tmp/sorae-haori.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
export XDG_DATA_HOME="$tmp/data" XDG_RUNTIME_DIR="$tmp/run"
unset BLENDER_USER_CONFIG BLENDER_USER_SCRIPTS DISPLAY WAYLAND_DISPLAY NIRI_SOCKET
mkdir -m700 "$tmp/run"
run_blender() {
    "$blender" --background --factory-startup --disable-autoexec --threads 4 \
        --python-exit-code 1 --python "tools/naomi-3d (Archive)/$1.py" -- "$tmp/out" model "${@:2}"
}
for option in "" "--a2"; do
    run_blender build "$option" > "$tmp/log" 2>&1 || { tail -n 40 "$tmp/log"; exit 1; }
    run_blender verify "$option"
done
