#!/usr/bin/env bash
# Finished synthetic files only. No screencast, account, clipboard or desktop.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-compress.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_STATE_HOME=$tmp/state
export XDG_DATA_HOME=$tmp/data XDG_CACHE_HOME=$tmp/cache
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS SESSION_MANAGER
mkdir -m700 "$tmp/run" "$tmp/bin"
bin=$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")
source="$tmp/Тест 1.mkv"
ffmpeg -v error -f lavfi -i testsrc2=size=960x540:rate=30:duration=4 -f lavfi -i sine=d=4 \
    -c:v libx264 -threads 2 -preset ultrafast -crf 10 -c:a libopus "$source"
ffmpeg -v error -i "$source" -c:v copy -an "$tmp/silent.mkv"
sha256sum "$source" "$tmp/silent.mkv" >"$tmp/before"
reject() {
    local code=$1
    shift
    if "$@" >"$tmp/error.json"; then echo "Unexpected success"; exit 1; fi
    jq -e --arg code "$code" '.ok == false and .error.code == $code' "$tmp/error.json" >/dev/null
    [[ ! $(find "$tmp" -name '*.part' -print -quit) ]]
}
compress=("$bin" capture compress "$source")
"${compress[@]}" 20 | jq -e --arg path "$source" '.event == "fits" and .path == $path'
reject invalid_value "${compress[@]}" 0
reject invalid_value "${compress[@]}" 2001
ln -s "$source" "$tmp/link.mkv"
reject invalid_value "$bin" capture compress "$tmp/link.mkv" 1
reject unavailable env PATH="$tmp/bin" "${compress[@]}" 1
ln -s "$(command -v ffprobe)" "$tmp/bin/"
reject unavailable env PATH="$tmp/bin" "${compress[@]}" 1
# Reproduce a filesystem denying further writes without filling the disk.
(ulimit -c 0; ulimit -f 64; reject encode_failed "${compress[@]}" 1)
[[ ! $(find "$tmp" -name '*.mp4' -print -quit) ]]
ffmpeg -v error -i "$source" -c:v copy -c:a aac "$tmp/Запись.mp4"
ffmpeg -v error -i "$source" -c:v libvpx -deadline realtime -cpu-used 8 -threads 2 -b:v 6M -c:a copy "$tmp/Запись.webm"
videos=("$source" "$tmp/silent.mkv" "$tmp/Запись.mp4" "$tmp/Запись.webm")
sha256sum "$tmp/Запись.mp4" "$tmp/Запись.webm" >>"$tmp/before"
ln -s "$source" "$tmp/link.mp4"
reject invalid_value "$bin" capture compress "$tmp/link.mp4" 1
reject invalid_value "$bin" capture compress "$tmp/Запись.avi" 1
cp "$source" "$tmp/wrong.mp4"
reject invalid_video "$bin" capture compress "$tmp/wrong.mp4" 1
printf 'existing' >"$tmp/Тест 1-1MB.mp4"
for video in "${videos[@]}"; do
    "$bin" capture compress "$video" 20 | jq -e --arg path "$video" '.event == "fits" and .path == $path'
    reply=$("$bin" capture compress "$video" 1)
    copy=$(jq -er 'select(.event == "compressed" and .bytes <= 1000000) | .path' <<<"$reply")
    [[ $copy != "$video" && $copy == *.mp4 && $(stat -c %a "$copy") == 600 && $(stat -c %s "$copy") -le 1000000 ]]
    types=$(ffprobe -v error -show_entries stream=codec_name -of csv=p=0 "$copy")
    if [[ $video == "$source" ]]; then [[ $copy == "$tmp/Тест 1-1MB-2.mp4" ]]; fi
    if [[ $video == "$tmp/silent.mkv" ]]; then
        [[ $types == h264 ]]
    else
        [[ $types == $'h264\naac' ]]
    fi
    ffmpeg -v error -xerror -i "$copy" -f null -
done
[[ $(cat "$tmp/Тест 1-1MB.mp4") == existing ]]
[[ ! $(find "$tmp" -name '*.part' -print -quit) ]]
sha256sum -c "$tmp/before"
echo "CAPTURE_COMPRESS_PASS"
