#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_CACHE_HOME=$tmp/cache
preview() { timeout 8 target/debug/hoshira shelf preview "$1"; }
reject() {
    local code=0
    preview "$1" > "$tmp/error" || code=$?
    [[ $code == 1 ]]
    jq -e '.ok == false and (.error.message | length > 0)' "$tmp/error" >/dev/null
}
printf 'Лиса <b>тест</b>' >"$tmp/тест #1.txt"
preview "$tmp/тест #1.txt" | jq -e '.kind=="text" and .text=="Лиса <b>тест</b>"'
for ext in jpg png webp mp4 mkv; do
    kind=image
    if [[ $ext == mp4 || $ext == mkv ]]; then kind=video; fi
    ffmpeg -v error -f lavfi -i color=red:size=1200x480 -frames:v 1 -threads 1 "$tmp/sample.$ext"
    preview "$tmp/sample.$ext" | jq -er --arg kind "$kind" 'select(.kind == $kind) | .source | split(",")[1]' | base64 -d >"$tmp/sample.jpeg"
    ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$tmp/sample.jpeg" | grep '^1024,410$'
done
mkfifo "$tmp/fifo"
printf 'not an image' >"$tmp/invalid.png"
truncate -s 65537 "$tmp/large"
truncate -s 33M "$tmp/huge.png"
printf '\0' >"$tmp/binary"
for file in fifo invalid.png large huge.png binary missing .; do reject "$tmp/$file"; done
reject "$tmp/missing"
jq -e '.error.code == "invalid_file" and (.error.message | startswith("Файл не найден"))' "$tmp/error" >/dev/null
reject relative
echo SHELF_CLI_PASS
