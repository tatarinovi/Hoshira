# Вложенный Umbriel с отдельным сокетом и пустым профилем.
touch "$HOME/test.toml"
umbriel -c "$HOME/test.toml" >"$HOME/umbriel.log" 2>&1 &
available() { compgen -G "$XDG_RUNTIME_DIR/umbriel-wayland-*.sock" >/dev/null; }
until_ok available
export UMBRIEL_SOCKET=$(echo "$XDG_RUNTIME_DIR"/umbriel-wayland-*.sock)
export WAYLAND_DISPLAY=$(basename "${UMBRIEL_SOCKET#"$XDG_RUNTIME_DIR"/umbriel-}" .sock)
quickshell -p "$HOME/probe" >"$HOME/probe.log" 2>&1 & ui=$!
ready() { umbriel windows --json | jq -e 'any(.title=="Test")' >/dev/null; }
until_ok ready
read -r output w h < <(umbriel outputs --json | jq -r '.[]|select(.focused)|[.name,.logical_size.width,.logical_size.height]|@tsv')
echo cancel | "$bin" capture freeze "$output" false | tee "$HOME/freeze.log" | jq -se 'map(.event)==["frozen","cancelled"]'
if compgen -G "$XDG_RUNTIME_DIR/hoshira-shot-*"; then exit 1; fi
size() { ffprobe -v error -select_streams v -show_entries stream=width,height -of csv=p=0 "$1"; }
shot=$("$bin" --json capture shot screen false | jq -er .path)
[[ $(size "$shot") == "$w,$h" ]]
bounds=(20 40 400 300 "$w" "$h")
crop=$("$bin" --json capture shot-region "$output" true "${bounds[@]}" | jq -er .path)
[[ $(size "$crop") == 400,300 ]]
if "$bin" capture shot-region "$output" false 0 0 400 300 400 300; then exit 1; fi
clip=$({ sleep 2; echo; } | "$bin" capture record-region "$output" false "${bounds[@]}" both | jq -ser 'select(map(.event)==["recording","saved"])|last.path')
[[ $(size "$clip") == 400,300 ]]
ffprobe -v error -show_streams -show_format -of json "$clip" |
 jq -e 'any(.streams[];.codec_name=="opus") and any(.streams[];.avg_frame_rate=="30/1") and (.format.duration|tonumber)>1'
panel() { quickshell ipc --pid "$ui" call captureTest "$@"; }
active() { [[ $(panel active) == true ]]; }
idle() { [[ $(panel busy) == false ]]; }
panel record 0
until_ok active
sleep 1.5
panel stop
until_ok idle
full=$(panel path)
[[ $(size "$full") == "$w,$h" ]]
ffmpeg -v error -i "$full" -f framemd5 - |
 awk -F, '!/^#/ {frames[$NF]=1} END {exit length(frames)<3}'
echo "Umbriel capture OK"
