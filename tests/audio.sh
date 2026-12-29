#!/usr/bin/env bash
# No real audio devices or services are accessed.
set -euo pipefail
bin=$(realpath "${CARGO_TARGET_DIR:-target}/debug/hoshira")
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export PATH="$tmp:$PATH"
export conf=$XDG_CONFIG_HOME/wireplumber/wireplumber.conf.d/90-hoshira-audio.conf
cat > "$tmp/pw-dump" <<'SH'
#!/usr/bin/env bash
set -eu
echo '[
{"info":{"props":{"node.name":"alsa_output.hdmi","device.api":"alsa","media.class":"Audio/Sink","node.description":"HDMI"}}},
{"info":{"props":{"node.name":"alsa_input.cam","device.api":"alsa","media.class":"Audio/Source","node.description":"Camera"}}},
{"info":{"props":{"node.name":"alsa_output.hdmi.split","device.api":"alsa","media.class":"Audio/Sink/Internal"}}},
{"info":{"props":{"node.name":"alsa_input.fake","media.class":"Audio/Source"}}}
]' | jq --argjson hidden "$(cat "$HOME/hidden" 2>/dev/null || echo '[]')" 'map(select(.info.props["node.name"] as $id | $hidden | index($id) == null))'
SH
cat > "$tmp/systemctl" <<'SH'
#!/usr/bin/env bash
set -eu
if [[ $2 == is-active ]]; then exit 0; fi
[[ $* == "--user restart wireplumber.service" ]]
echo restart >> "$HOME/restarts"
if [[ -e $HOME/ignore ]]; then mv "$HOME/ignore" "$HOME/ignored"; exit 0; fi
if [[ -e $HOME/fail ]]; then mv "$HOME/fail" "$HOME/failed"; exit 1; fi
if [[ -e $conf ]]; then
    tail -n+2 "$conf" | jq '[."monitor.alsa.rules"[].matches[0]["node.name"]]' > "$HOME/hidden"
else echo '[]' > "$HOME/hidden"; fi
SH
chmod +x "$tmp/systemctl" "$tmp/pw-dump"
ln -s "$bin" "$tmp/hoshira"
audio(){ "$bin" --json audio "$@"; }
audio list | jq -e '.ok and (.devices|length)==2'
if audio apply '{"unknown":false}'; then exit 1; fi
test ! -e "$conf"
touch "$tmp/ignore"
if audio apply '{"alsa_input.cam":false}'; then exit 1; fi
test ! -e "$conf"
test -e "$tmp/ignored"
: > "$HOME/restarts"
audio apply '{"alsa_input.cam":false,"alsa_output.hdmi":false}' | jq -e '.changed'
audio list | jq -e '(.devices|length)==2 and all(.devices[];.enabled==false)'
audio apply '{"alsa_input.cam":false}' | jq -e '.changed==false'
test "$(wc -l <"$HOME/restarts")" = 1
cp "$conf" "$tmp/saved"
touch "$tmp/fail"
if audio apply '{"alsa_input.cam":true}'; then exit 1; fi
cmp "$tmp/saved" "$conf"
audio apply '{"alsa_input.cam":true}' | jq -e '.devices[0].enabled and (.devices[1].enabled|not)'
audio apply '{"alsa_output.hdmi":true}' | jq -e '.changed'
echo '# custom' >>"$conf"
if audio apply '{"alsa_output.hdmi":false}'; then exit 1; fi
grep -Fxq '# custom' "$conf"
mv "$conf" "$tmp/custom"
cp -a ui "$tmp/"
cp tests/audio.qml "$tmp/ui/test.qml"
cat >"$tmp/ui/services/CoreLink.qml" <<'QML'
import QtQuick
import Quickshell
QtObject { readonly property string executable: Quickshell.env("HOME") + "/hoshira" }
QML
timeout 12 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q AUDIO_PAGE_PASS "$tmp/log"
if grep -Eq 'ERROR|WARN|TypeError|ReferenceError|Binding loop|Unable to assign' "$tmp/log"; then exit 1; fi
