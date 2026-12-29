#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export XDG_CACHE_HOME="$tmp/cache"
bin=${CARGO_TARGET_DIR:-target}/debug/hoshira
file="$tmp/обои #1.png"
ffmpeg -v error -f lavfi -i testsrc=size=1920x1080 -frames:v 1 -compression_level 0 -threads 1 "$file"
thumb() { "$bin" wallpaper thumbnails "$file" "$tmp/absent.png" | jq -er 'select(.files[1] == null) | .files[0]'; }
first=$(thumb)
[[ -s $first && $(stat -c %a "$first") == 600 ]]
[[ $(ffprobe -v error -show_entries stream=width,height -of csv=p=0:s=x "$first") == 512x288 ]]
[[ $(PATH=/nonexistent "$bin" wallpaper thumbnails "$file" | jq -r '.files[0]') == "$first" ]]
touch -d '2001-01-01' "$file"
second=$(thumb)
[[ -s $second && $first != "$second" ]]
if "$bin" wallpaper thumbnails relative.png >/dev/null; then exit 1; fi
dir=$(dirname "$first")
for i in {1..256}; do printf -v key '%016x' "$i"; touch "$dir/$key.jpg"; done
touch "$dir/user.jpg"
touch "$file"
third=$(thumb)
[[ -s $third && -f $dir/user.jpg && $(find "$dir" -name '*.jpg' | wc -l) == 257 ]]
echo THUMBNAILS_PASS
