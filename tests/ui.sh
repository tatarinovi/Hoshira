#!/usr/bin/env bash
# Run from the project root after cargo build. No access to the live display.
set -euo pipefail
if [[ ${1-} != --session ]]; then
    root=$(mktemp -d /tmp/hoshira-ui.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    export HOME=$root XDG_RUNTIME_DIR=$root/run XDG_CONFIG_HOME=$root/config
    export XDG_CACHE_HOME=$root/cache XDG_DATA_HOME=$root/data XDG_STATE_HOME=$root/state
    mkdir -m700 "$XDG_RUNTIME_DIR"
    unset DISPLAY WAYLAND_SOCKET WAYLAND_DISPLAY NIRI_SOCKET UMBRIEL_SOCKET XDG_SESSION_DESKTOP SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION CODEX_HOME OPENROUTER_API_KEY
    export XDG_CURRENT_DESKTOP=hoshira LIBGL_ALWAYS_SOFTWARE=1 QT_QUICK_BACKEND=software
    # The nested compositor needs an EGL-capable parent and frame callbacks.
    # Pin software GL for the virtual job, including runners without DRM nodes.
    export XDG_SESSION_TYPE=wayland KWIN_COMPOSE=O2 GALLIUM_DRIVER=llvmpipe LP_NUM_THREADS=2
    cat > "$root/dbus.conf" <<'BUS'
<busconfig>
  <type>session</type><listen>unix:tmpdir=/tmp</listen>
  <policy context="default"><allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/></policy>
</busconfig>
BUS
    timeout -k 5 195 dbus-run-session --config-file="$root/dbus.conf" -- bash "$0" --session
    exit
fi

[[ "$HOME" == /tmp/hoshira-ui.* && "$XDG_RUNTIME_DIR" == "$HOME/run" ]] || exit 2
export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS"
mkdir "$HOME/bin"
export PATH="$HOME/bin:$PATH"
for tool in loginctl systemctl ddcutil; do
    printf '#!/bin/sh\nexit 1\n' >"$HOME/bin/$tool"
done
printf '#!/bin/sh\necho "* balanced:"\necho "  power-saver:"\n' >"$HOME/bin/powerprofilesctl"
cat > "$HOME/bin/opencode" <<'STUB'
#!/usr/bin/env bash
[[ $1 == acp ]] || exit 1
read -r _ || exit 1
echo '{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":1,"agentCapabilities":{}}}'
read -r _ || exit 1
echo '{"jsonrpc":"2.0","id":2,"result":{"sessionId":"test"}}'
cat >/dev/null
STUB
chmod +x "$HOME/bin/"*
bin=${CARGO_TARGET_DIR:-target}/debug/hoshira
cleanup() {
    local status=$?
    if (( status )); then tail -n 20 "$HOME"/*.log; fi
    for pid in $(jobs -pr); do kill "$pid" 2>/dev/null || true; done
    wait || true
}
trap cleanup EXIT
until_ok() {
    local deadline=$((SECONDS+15))
    for ((i=0; i<100 && SECONDS<deadline; i++)); do
        if "$@"; then return; fi
        sleep .08
    done
    echo "Timeout: $*" >&2
    return 1
}
start_core() {
    "$bin" core >> "$HOME/core.log" 2>&1 & core=$!
    until_ok ready
}
ready() { "$bin" doctor >/dev/null; }
subscribed() { "$bin" doctor | jq -e '.core.watchers == 2' >/dev/null; }
stop() { kill "$1"; wait "$1" || true; }
# The only PipeWire device in the private runtime is a virtual sink.
if python3 -c 'import dbus, gi' 2>/dev/null; then
    python3 tests/status.py >"$HOME/status.log" 2>&1 & status_pid=$!
    until_ok grep -q ready "$HOME/status.log"
fi
unset PIPEWIRE_REMOTE PIPEWIRE_CORE PIPEWIRE_CONFIG_DIR PIPEWIRE_CONFIG_NAME
export PIPEWIRE_RUNTIME_DIR="$HOME/audio"
mkdir -m700 "$PIPEWIRE_RUNTIME_DIR"
mkdir -p "$XDG_CONFIG_HOME/pipewire/pipewire.conf.d"
cat > "$XDG_CONFIG_HOME/pipewire/pipewire.conf.d/hoshira-test.conf" <<'PW'
context.spa-libs = { audiotestsrc = audiotestsrc/libspa-audiotestsrc }
context.objects = [
    { factory = adapter args = {
        factory.name = support.null-audio-sink
        node.name = hoshira_test
        media.class = Audio/Sink
        audio.position = "FL,FR"
    } }
    { factory = adapter args = { factory.name = audiotestsrc node.name = hoshira_mic media.class = Audio/Source audio.position = "FL,FR" } }
]
PW
pipewire >"$HOME/audio.log" 2>&1 &
until_ok test -S "$PIPEWIRE_RUNTIME_DIR/pipewire-0"

wireplumber -p policy >"$HOME/policy.log" 2>&1 &
env -u PIPEWIRE_RUNTIME_DIR kwin_wayland --virtual --output-count 2 --socket virtual >"$HOME/kwin.log" 2>&1 &
until_ok test -S "$XDG_RUNTIME_DIR/virtual"
export WAYLAND_DISPLAY=virtual
# Inject a driver only into the temporary copy. Exercise the actual AbstractButton.
mkdir -p "$XDG_DATA_HOME/applications"
cat > "$XDG_DATA_HOME/applications/hoshira-test.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Hoshira Test
Keywords=изолированный;
Exec=/usr/bin/touch $HOME/launched
EOF
cat > "$XDG_DATA_HOME/applications/hoshira-probe.desktop.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=DoubleSuffixProbe
Exec=/usr/bin/false
EOF
cat > "$HOME/bin/gtk-launch" <<'MOCK'
#!/bin/sh
test "$#" -eq 1 && test -f "$XDG_DATA_HOME/applications/$1" && echo "$1" > "$HOME/gtk-entry"
MOCK
chmod +x "$HOME/bin/gtk-launch"
cp -r ui "$HOME/probe"
if [[ ${HOSHIRA_PANEL_BENCHMARK:-0} == 1 ]]; then
    source tests/panel-lifetime.inc
    exit
fi
if [[ ${HOSHIRA_BENCHMARK:-0} == 1 ]]; then
    source tests/performance.inc
    exit
fi
cp tests/hold.qml "$HOME/probe/hold.qml"
timeout 10 quickshell -p "$HOME/probe/hold.qml" >"$HOME/hold.log" 2>&1 || { cat "$HOME/hold.log"; exit 1; }
grep HOLD_PASS "$HOME/hold.log"
cp tests/sound-page.qml "$HOME/probe/"
# This component uses synthetic audio nodes. Give its animated ListView an
# independent frame clock so delegate creation never waits for KWin in CI.
env -u WAYLAND_DISPLAY QT_QPA_PLATFORM=offscreen timeout 10 quickshell -p "$HOME/probe/sound-page.qml" >"$HOME/sound-page.log" 2>&1 || { cat "$HOME/sound-page.log"; exit 1; }
grep SOUND_PAGE_PASS "$HOME/sound-page.log"
# Keep editor geometry and synthetic mouse positions independent of KWin decorations.
cp tests/widgets.qml "$HOME/probe/"
env -u WAYLAND_DISPLAY QT_QPA_PLATFORM=offscreen timeout 12 quickshell -p "$HOME/probe/widgets.qml" >"$HOME/widgets.log" 2>&1 || { cat "$HOME/widgets.log";exit 1; }
grep WIDGET_PASS "$HOME/widgets.log"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: root$/r tests/notice-strip.inc' "$HOME/probe/modules/NoticeStrip.qml"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: inbox$/a IpcHandler {target:"inboxTest";function quiet():void {quietButton.click()}}' "$HOME/probe/modules/NotificationCenter.qml"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: appearance$/r tests/appearance.inc' "$HOME/probe/modules/Appearance.qml"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: page$/a IpcHandler {target:"perfTest";function tab(n:int):void {selectors.itemAt(n).click()} function state():string{return page.metric + ":" + thermal.visible} function toggle():void { details.click() } function rows():int {return top.item?.sampler?.rows.length ?? 0}}' "$HOME/probe/modules/PerformancePage.qml"
sed -i '/id: button$/a function trigger():void { cell.click() }' "$HOME/probe/modules/StatusButton.qml"
sed -i '/id: control$/a function trigger():void {item.children[0].click()}' "$HOME/probe/layout/EdgePanel.qml"
sed -i '/id: center$/a function activateLoad():void{performanceButton.click()}\nfunction testOpenSettings(): void {settingsButton.click()}\nfunction testModeRow():bool {return nightTile.y===gameTile.y && Math.abs(nightTile.width-gameTile.width)<=1 && nightTile.x+nightTile.width<gameTile.x}\nfunction testNightLight(toggle:bool):void {(toggle ? nightTile.primary : nightTile.settings).click()}\nfunction testGameMode(toggle:bool):void {(toggle ? gameTile.primary : gameTile.settings).click()}\nfunction testHistory(): void {history.click()}\nfunction testFits():bool {return scroll.height >= scroll.contentHeight && !scroll.interactive && scroll.contentY === 0}' "$HOME/probe/modules/ControlCenter.qml"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: page$/a IpcHandler {target:"panelStyleTest";function solid():void {panelOptions.itemAt(1).click()}}
/model: \["capsules", "solid"\]/a id: panelOptions' "$HOME/probe/settings/Zones.qml"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: popup$/a IpcHandler {target:"menuTest";enabled:popup.opened;function select():void {stack.currentItem.itemAtIndex(0).click()} }' "$HOME/probe/modules/TrayMenu.qml"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: strip$/r tests/tray.inc' "$HOME/probe/modules/TrayStrip.qml"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: launcher$/r tests/launcher.inc' "$HOME/probe/modules/launcher/Launcher.qml"
sed -i '/id: island$/a property bool testHover: false
s/bool held: hover.hovered/bool held: testHover/' "$HOME/probe/modules/island/DynamicIsland.qml"
sed -i '/import QtQuick$/a import Quickshell.Io\nimport QtTest as Test' "$HOME/probe/layout/EdgePanel.qml"
sed -i '/id: panel$/r tests/panel.inc
/id: capsule$/r tests/probe.inc' "$HOME/probe/layout/EdgePanel.qml"
sed -i '/import QtQuick$/a import Quickshell.Io' "$HOME/probe/modules/DesktopStrip.qml"
sed -i '/Repeater {/a id: testEntries' "$HOME/probe/modules/DesktopStrip.qml"
sed -i '/id: strip/r tests/desktop.inc' "$HOME/probe/modules/DesktopStrip.qml"
sed -i '/id: root$/r tests/calendar.inc' "$HOME/probe/modules/island/CalendarPane.qml"
sed -i '/id: root$/r tests/privacy.inc' "$HOME/probe/services/CoreLink.qml"
quickshell -p "$HOME/probe" >"$HOME/a.log" 2>&1 & first=$!
until_ok grep -q "Configuration Loaded" "$HOME/a.log"
quickshell -p "$HOME/probe" >"$HOME/b.log" 2>&1 & second=$!
until_ok grep -q 'Configuration Loaded' "$HOME/b.log"
start_core
until_ok subscribed
check_views() {
    for file in a b; do
        for screen in Virtual-0 Virtual-1; do
            until_ok grep -Eq "VIEW $screen $1" "$HOME/$file.log"
        done
    done
}
check_views 'true false 5'
privacy_scope() { [[ $(quickshell ipc --pid "$first" call privacyTest scope "$1" "$2") == "$3" ]]; }
privacy_scope Virtual-0 1 xo
privacy_scope Virtual-1 1 ox
privacy_scope missing 1 xx
privacy_scope Virtual-0 2 xx
privacy_scope Virtual-0 1 xo
privacy_scope missing -1 xx
privacy_scope missing 0 oo
echo "Privacy: single output, retarget, unknown, multiple, reconnect and stop OK"
for level in 38 100 62; do
    "$bin" config set surface_opacity "$level" | jq -e .changed
    alpha_matches() { [[ $(quickshell ipc --pid "$1" call "$2-top_1" glassAlpha) == "$level" ]]; }
    for pid in "$first" "$second"; do for screen in Virtual-0 Virtual-1; do until_ok alpha_matches "$pid" "$screen"; done; done
done
material_matches() { [[ $(quickshell ipc --pid "$1" call "$2-top_1" glassMaterial) == "$3|$3|$3" ]]; }
for material in frost lens prism classic; do
    "$bin" config set preferences "{\"glass_material\":\"$material\"}" | jq -e .changed
    for pid in "$first" "$second"; do for screen in Virtual-0 Virtual-1; do until_ok material_matches "$pid" "$screen" "$material"; done; done
done
echo "Glass: opacity and material on two outputs and clients OK"
source tests/palette.inc
font_matches() { [[ $(quickshell ipc --pid "$1" call "$2-top_1" typefaces) == "$3" ]]; }
for family in Inter Onest; do
    "$bin" config set fonts "{\"ui\":\"$family\",\"numbers\":\"Inter\"}" | jq -e .changed
    for pid in "$first" "$second"; do for screen in Virtual-0 Virtual-1; do until_ok font_matches "$pid" "$screen" "$family|$family|Inter"; done; done
done
quickshell ipc --pid "$first" call Virtual-0-top_1 expand
until_ok grep -q "ISLAND Virtual-0 1" "$HOME/a.log"
until_ok grep -q CALENDAR_OK "$HOME/a.log"
quickshell ipc --pid "$first" call Virtual-0-top_1 collapse
until_ok grep -q "ISLAND Virtual-0 0" "$HOME/a.log"
"$bin" config set show_seconds true
until_ok grep -q '"show_seconds": true' "$XDG_CONFIG_HOME/hoshira/config.json"
check_views 'true true 8'
stop "$core"
check_views 'false true 8'
start_core
until_ok subscribed
"$bin" config get | jq -e '.config.show_seconds == true'
"$bin" config set show_seconds false
after_restart() { [[ $(grep -c "VIEW $2 true false 5" "$1") -ge 2 ]]; }
for f in a b; do for s in Virtual-0 Virtual-1; do until_ok after_restart "$HOME/$f.log" "$s"; done; done
defaults=$("$bin" config get | jq -c '.config.layouts')
layout=$(jq -c '.["Virtual-1"] = (.["*"] | del(.top_center) | .bottom_right = ["island"])' <<< "$defaults")
"$bin" config set layouts "$layout" | jq -e .changed
for f in a b; do
    until_ok grep -q 'CLOCK Virtual-1 bottom_2' "$HOME/$f.log"
    grep -q 'CLOCK Virtual-0 top_1' "$HOME/$f.log"
    ! grep -q 'CLOCK Virtual-0 bottom_2' "$HOME/$f.log" || exit 1
done
quickshell ipc --pid "$first" call Virtual-1-bottom_2 expand
until_ok grep -q "ISLAND Virtual-1 1" "$HOME/a.log"
quickshell ipc --pid "$first" call Virtual-1-bottom_2 collapse
until_ok grep -q "ISLAND Virtual-1 0" "$HOME/a.log"
probe_monitor() { quickshell ipc --pid "$first" call Virtual-0-top_1 "$@"; }
launcher_on() { [[ $(probe_monitor launcherOutput) == "$1" ]]; }
toggle_launcher() { quickshell ipc --pid "$first" call launcher toggle; }
for output in Virtual-0 Virtual-1; do
    probe_monitor focusOutput "$output"
    quickshell ipc --pid "$first" call assistant toggle
    assistant_on() { [[ $(quickshell ipc --pid "$first" call assistant current) == "$1" ]]; }
    until_ok assistant_on "$output"
    sleep .35
    quickshell ipc --pid "$first" call assistant toggle
    until_ok assistant_on ""
    toggle_launcher
    until_ok launcher_on "$output"
    toggle_launcher
    until_ok launcher_on closed
done
# A preferred output must not steal the launcher from keyboard focus.
"$bin" config set preferences '{"primary_output":"Virtual-0"}' | jq -e .changed
test_primary() { [[ $(probe_monitor preferredOutput) == Virtual-0 ]]; }
until_ok test_primary
probe_monitor focusOutput Virtual-1
toggle_launcher
until_ok launcher_on Virtual-1
hidden=$(jq -c 'del(.["Virtual-1"].bottom_right)' <<< "$layout")
"$bin" config set layouts "$hidden" | jq -e .changed
until_ok launcher_on closed
toggle_launcher
until_ok launcher_on Virtual-0
toggle_launcher
until_ok launcher_on closed
"$bin" config set preferences '{"primary_output":""}' | jq -e .changed
probe_monitor focusOutput Virtual-1
echo 'Launcher: focused output overrides primary, hidden island fallback OK'
"$bin" config set layouts "$defaults" | jq -e .changed
# The same output must retain its launcher and unload each popup in Line.
line_panel() { quickshell ipc --pid "$first" call panel-Virtual-0-top "$@"; }
line_is() { [[ $(line_panel lineState) == "$1" ]]; }
"$bin" config set panel_mode '"line"' | jq -e .changed
until_ok line_is ready
for module in start clock weather player; do
    line_panel lineOpen "$module"
    until_ok line_is "$module"
    line_panel lineOpen close
    until_ok line_is ready
done
line_busy() { [[ $(line_panel lineBusy) == "$1" ]]; }
until_ok line_busy false
"$bin" progress set line-test "Экспорт" 65 >/dev/null
until_ok line_busy true
line_panel lineOpen activities
until_ok line_is activities
"$bin" progress finish line-test >/dev/null
until_ok line_busy false
until_ok line_is ready
# In Line the island handler exists only when a hotkey overlay is open.
line_launcher() { [[ $(quickshell ipc --pid "$first" call panel-Virtual-1-top lineLauncher) == "$1" ]]; }
quickshell ipc --pid "$first" call launcher screen Virtual-1
until_ok line_launcher true
toggle_launcher
until_ok line_launcher false
"$bin" config set panel_mode '"dynamic"' | jq -e .changed
until_ok line_is dynamic
if command -v kscreen-doctor >/dev/null; then
    [[ $WAYLAND_DISPLAY == virtual && -S $HOME/run/virtual && $XDG_RUNTIME_DIR == "$HOME/run" ]]
    kscreen-doctor -j | jq -e '.outputs | map(.name) | sort == ["Virtual-0","Virtual-1"]'
    size_is() { [[ $(quickshell ipc --pid "$1" call Virtual-1-top_1 logicalSize) == "$2" ]]; }
    output_gone() {
        local handlers
        handlers=$(quickshell ipc --pid "$1" show) || return 1
        [[ $handlers != *Virtual-1-top_1* ]]
    }
    for pid in "$first" "$second"; do until_ok size_is "$pid" 1024x768; done
    toggle_launcher
    until_ok launcher_on Virtual-1
    kscreen-doctor output.Virtual-1.scale.1.25
    for pid in "$first" "$second"; do until_ok size_is "$pid" 819x614; done
    until_ok launcher_on Virtual-1
    kscreen-doctor output.Virtual-1.disable
    for pid in "$first" "$second"; do until_ok output_gone "$pid"; done
    until_ok launcher_on closed
    toggle_launcher
    until_ok launcher_on Virtual-0
    toggle_launcher
    kscreen-doctor output.Virtual-1.enable output.Virtual-1.scale.1.25
    for pid in "$first" "$second"; do until_ok size_is "$pid" 819x614; done
    toggle_launcher
    until_ok launcher_on Virtual-1
    toggle_launcher
    kscreen-doctor output.Virtual-1.scale.1
    for pid in "$first" "$second"; do until_ok size_is "$pid" 1024x768; done
    echo 'KWin: fractional scaling, output removal and return OK'
fi
stop "$first"
stop "$second"
echo 'KWin: two outputs, two clients, island hover, restart, CLI OK'

# Force the VirtioFS path on a local copy. Verify repeated reloads in one UI.
cp -r ui dev "$HOME/"
HOSHIRA_POLL_QML=1 "$HOME/dev" ui >"$HOME/dev.log" 2>&1 & runner=$!
loaded() { [[ $(grep -c 'Configuration Loaded' "$HOME/dev.log") -ge $1 ]]; }
until_ok loaded 1
for count in 2 3; do
    touch "$HOME/ui/design/Tokens.qml"
    until_ok loaded "$count"
done
grep -q 'QML изменён' "$HOME/dev.log"
stop "$runner"
echo 'dev: two QML reloads OK'

printf 'include "%s/integrations/niri/hoshira.kdl"\nhotkey-overlay { skip-at-startup; }\ninput { keyboard { xkb { layout "us,ru"; }; }; }\n' "$PWD" > "$HOME/config.kdl"
niri validate -c "$HOME/config.kdl"
# In the container, give nested Niri its own presenting output. KWin's
# virtual outputs can stop sending frames after the preceding hotplug test.
if [[ ${HOSHIRA_UI_SWAY_PARENT:-0} == 1 ]]; then
    printf 'swaybg_command -\nxwayland disable\noutput * mode 1600x1000\n' >"$HOME/sway.conf"
    WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman \
        sway -c "$HOME/sway.conf" >"$HOME/sway.log" 2>&1 &
    sway_ready() {
        local sockets=("$XDG_RUNTIME_DIR"/wayland-*)
        [[ -S ${sockets[0]} ]] || return 1
        export WAYLAND_DISPLAY=${sockets[0]##*/}
    }
    until_ok sway_ready
fi
env -u PIPEWIRE_RUNTIME_DIR niri -c "$HOME/config.kdl" > "$HOME/niri.log" 2>&1 & compositor=$!
find_socket() {
    local sockets=("$XDG_RUNTIME_DIR"/niri.wayland-*."$compositor".sock)
    [[ -S ${sockets[0]} ]] || return 1
    export NIRI_SOCKET="${sockets[0]}"
    local name=${NIRI_SOCKET##*/niri.}
    export WAYLAND_DISPLAY=${name%.*.sock}
    [[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]]
}
until_ok find_socket
stop "$core"
start_core
connected() { "$bin" desktop get | jq -e '.desktop.workspaces | length > 0' >/dev/null; }
until_ok connected
"$bin" desktop get
cp -r ui "$HOME/desktop-test"
# Inject only the cast metadata in this private shell. No capture is started.
sed -i '/id: root$/a IpcHandler { target: "castTest"; function count(n:int): void { root.desktop = Object.assign({}, root.desktop, {active_casts:n, casts_ready:true}) } }' "$HOME/desktop-test/services/CoreLink.qml"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: page$/a IpcHandler {target:"indicatorTest";function move(key:string,zone:string,index:int):void {page.move(key,zone,index)}}' "$HOME/desktop-test/settings/Zones.qml"
sed -i '/id: strip$/a function canChoose(){return !!list.itemAtIndex(0)?.enabled;} function pick(){list.itemAtIndex(0).click();}' "$HOME/desktop-test/modules/desktop/WallpaperStrip.qml"
sed -i '/active: tools.page === "wallpapers"/a id:stripProbe
/target:"desktop"$/r tests/tools-probe.inc' "$HOME/desktop-test/layout/DesktopTools.qml"
sed -i '/import QtQuick$/a import QtTest\nimport Quickshell.Io
/id: desktop$/r tests/context.inc' "$HOME/desktop-test/layout/WidgetWindow.qml"
env -u QT_QUICK_BACKEND quickshell -p "$HOME/desktop-test" >"$HOME/shell.log" 2>&1 & shell_pid=$!
layer() { timeout 2 niri msg layers | grep -q 'Namespace: "quickshell"' >/dev/null; }
until_ok layer
niri msg layers
grep 'Configuration Loaded' "$HOME/shell.log"
wallpaper_layer() { timeout 2 niri msg layers | grep -q 'Namespace: "hoshira-wallpaper"'; }
until_ok wallpaper_layer
overview() { "$bin" desktop get | jq -e ".desktop.overview == $1" >/dev/null; }
capture() {
    sleep .75
    local file="$HOME/$1.png"
    niri msg action screenshot-screen --show-pointer false --path "$file"
    until_ok test -s "$file"
    if [[ -n ${HOSHIRA_TEST_SHOTS:-} ]]; then cp "$file" "$HOSHIRA_TEST_SHOTS/"; fi
}
until_ok overview false
capture desktop
niri msg action open-overview
until_ok overview true
capture overview
"$bin" config set overview_blur 0 | jq -e '.ok'
capture sharp
"$bin" config set overview_blur 40 | jq -e '.ok'
niri msg action close-overview
until_ok overview false
capture restored
# Compare the left margin outside workspace thumbnails. This measures the backdrop itself.
if command -v ffmpeg >/dev/null; then
    edges() {
        ffmpeg -v error -i "$HOME/$1.png" -vf 'crop=iw*0.22:ih*0.8:0:ih*0.12,sobel,signalstats,metadata=print:file=-' \
            -frames:v 1 -f null - | awk -F= '/YAVG=/ {print $2}'
    }
    sharp=$(edges sharp)
    blurred=$(edges overview)
    restored=$(edges restored)
    awk -v a="$sharp" -v b="$blurred" -v c="$restored" 'BEGIN {exit !(a>0 && b>0 && b<a*0.75 && c>a*0.95)}'
    echo "Niri: backdrop edge intensity sharp=$sharp blurred=$blurred restored=$restored"
    file="$HOME/обои #1.png"
    cp "$HOME/overview.png" "$file"
    "$bin" config set wallpapers "$(jq -cn --arg path "$file" '{winit:$path}')" | jq -e .changed
    capture custom
    awk -v a="$sharp" -v b="$(edges custom)" 'BEGIN {exit !(b>0 && b<a*0.75)}'
    "$bin" config set wallpapers '{}' | jq -e .changed
else
    echo "Skipped pixel comparison (ffmpeg unavailable)"
fi
echo "Niri: wallpaper and overview OK"
source tests/settings.inc
source tests/tools.inc
if grep -E "TypeError|ReferenceError|Unable to assign|Binding loop|ERROR|recursive rearrange" "$HOME/shell.log"; then exit 1; fi

cat > "$HOME/client.qml" <<'QML'
import QtQuick
Window { visible: true; width: 320; height: 200; title: "Hoshira client" }
QML
qmlbin=/usr/lib/qt6/bin/qml
[[ -x $qmlbin ]] || qmlbin=$(command -v qml6 || command -v qml)
"$qmlbin" "$HOME/client.qml" > "$HOME/client.log" 2>&1 & client=$!
has_window() { "$bin" desktop get | jq -e '.desktop.windows | length == 1' >/dev/null; }
until_ok has_window
two_panels() { [[ $(niri msg layers | grep -c 'Namespace: "quickshell"') -eq 2 ]]; }
until_ok two_panels
naomi_visible() {
    niri msg -j layers | jq -e --argjson count "$1" \
        '[.[] | select(.namespace == "hoshira-naomi")] | length == $count' >/dev/null
}
until_ok naomi_visible 0
"$bin" config set preferences '{"naomi_enabled":true,"naomi_upper":"tank"}' | jq -e '.ok and .config.preferences.naomi_outfit == "cargo"'
until_ok naomi_visible 1
"$bin" config set preferences '{"naomi_outfit":"iris"}' | jq -e '.ok and .config.preferences.naomi_upper == "tank"'
until_ok naomi_visible 1
"$bin" config set preferences '{"naomi_base":true}' | jq -e '.ok and .config.preferences.naomi_base and .config.preferences.naomi_outfit == "iris"'
until_ok naomi_visible 1
"$bin" config set preferences '{"naomi_base":false}' | jq -e '.ok and .config.preferences.naomi_outfit == "iris"'
until_ok naomi_visible 1
"$bin" config set preferences '{"naomi_outfit":"cargo"}' | jq -e '.ok and .config.preferences.naomi_upper == "tank"'
until_ok naomi_visible 1
cast_count() { quickshell ipc --pid "$shell_pid" call castTest count "$1"; }
cast_count 2
until_ok naomi_visible 0
"$bin" config set preferences '{"privacy":{"naomi":false}}' | jq -e .ok
until_ok naomi_visible 1
"$bin" config set preferences '{"privacy":{"naomi":true}}' | jq -e .ok
until_ok naomi_visible 0
cast_count 1
until_ok naomi_visible 0
cast_count 0
until_ok naomi_visible 1
echo 'Niri: Naomi layer follows sharing, opt-out and last stream stop OK'
"$bin" config set preferences '{"naomi_output":"unplugged"}' | jq -e .ok
until_ok naomi_visible 0
"$bin" config set preferences '{"naomi_output":"","naomi_scale":85}' | jq -e .ok
until_ok naomi_visible 1
niri msg action fullscreen-window
if ! until_ok naomi_visible 0; then
    niri msg -j windows | jq 'map({id,workspace_id,is_focused,layout})'
    niri msg -j workspaces | jq 'map({id,output,is_active,is_focused})'
    niri msg -j outputs | jq 'map_values(.logical)'
    niri msg -j layers | jq 'map(select(.namespace == "hoshira-naomi"))'
    exit 1
fi
capture fullscreen
if command -v ffmpeg >/dev/null; then
    # The white client must cover both panels, including the island.
    ffmpeg -v error -i "$HOME/fullscreen.png" -vf 'crop=iw-32:ih-12:16:6,signalstats,metadata=print:file=-' \
        -frames:v 1 -f null - | awk -F= '/YAVG=/ {ok=$2>233} END {exit !ok}'
fi
"$bin" config set preferences '{"naomi_hide_fullscreen":false}' | jq -e .ok
until_ok naomi_visible 1
"$bin" config set preferences '{"naomi_hide_fullscreen":true}' | jq -e .ok
until_ok naomi_visible 0
niri msg action fullscreen-window
until_ok naomi_visible 1
"$bin" config set preferences '{"naomi_enabled":false,"naomi_upper":"top","naomi_base":false,"naomi_scale":100,"naomi_hide_fullscreen":true}' | jq -e .ok
until_ok naomi_visible 0
echo 'Niri: Naomi enable, missing display, fullscreen and disable OK'
until_ok two_panels
echo 'Niri: fullscreen and panel return OK'
"$bin" desktop get
niri msg layers
workspace=$("$bin" desktop get | jq -r '.desktop.workspaces[] | select(.active == false) | .id' | head -1)
window=$("$bin" desktop get | jq -r '.desktop.windows[0].id')
"$bin" focus workspace "$workspace"
focused_space() { "$bin" desktop get | jq -e --arg id "$workspace" '.desktop.workspaces[] | select(.id == $id and .focused)' >/dev/null; }
until_ok focused_space
"$bin" focus window "$window"
focused_window() { "$bin" desktop get | jq -e '.desktop.windows[0].focused' >/dev/null; }
until_ok focused_window
stop "$shell_pid"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: overlay$/a IpcHandler {target:"osdTest"; function size():string {return overlay.width+"x"+overlay.height} function sound():void {overlay.present("sound", 64, false, "", true)}}' "$HOME/probe/layout/KeyboardOverlay.qml"
sed -i '/import QtQuick$/a import Quickshell.Io
/id: surface$/a IpcHandler {target:"naomiMusic"; function state(): string {return [surface.actor?.headphones, surface.actor?.listening, surface.musicPlaying].join(":")} function ears(): string {return String(surface.actor?.ears)}}' "$HOME/probe/layout/NaomiOverlay.qml"
quickshell -p "$HOME/probe" >"$HOME/buttons.log" 2>&1 & buttons=$!
until_ok grep -q "Configuration Loaded" "$HOME/buttons.log"
until_ok two_panels
panel_style() { "$bin" config get | jq -e --arg style "$1" '.config.panel_style==$style' >/dev/null; }
panel_style capsules
capture capsules
quickshell ipc --pid "$buttons" call panel-winit-top details
quickshell ipc --pid "$buttons" call panel-winit-top openSettings
settings_ready() { [[ $(quickshell ipc --pid "$buttons" call settings current) == "$1" ]]; }
until_ok settings_ready Home
settings_title() { niri msg -j windows | jq -e 'any(.[]; .title == "Настройки Hoshira")' >/dev/null; }
until_ok settings_title
quickshell ipc --pid "$buttons" call settings page 1
until_ok settings_ready Zones
quickshell ipc --pid "$buttons" call panelStyleTest solid
until_ok panel_style solid
quickshell ipc --pid "$buttons" call settings close
capture solid
"$bin" config set panel_style '"capsules"' | jq -e .changed
until_ok panel_style capsules
echo 'Panels: capsules to solid via UI and back via CLI OK'
click_entry() { quickshell ipc --pid "$buttons" call "$1" click "$2"; }
click_entry workspace "$workspace"
until_ok focused_space
click_entry window "$window"
until_ok focused_window
echo 'Niri: workspace and task buttons OK'
stop "$client"
no_windows() { "$bin" desktop get | jq -e '.desktop.windows | length == 0' >/dev/null; }
until_ok no_windows
one_panel() { [[ $(niri msg layers | grep -c 'Namespace: "quickshell"') -eq 1 ]]; }
until_ok one_panel
island_call() { quickshell ipc --pid "$buttons" call winit-top_1 "$@"; }
island_state() { island_call "$1" | grep -q "$2"; }
launcher_call() { quickshell ipc --pid "$buttons" call "$@"; }
# Simulate the installer moving the UI from the previous checkout.
lib=$HOME/.local/lib/hoshira
mkdir -p "$lib" "$HOME/.local/bin"
ln -s "$(command -v quickshell)" "$lib/quickshell"
ln -s "$HOME/desktop-test" "$lib/ui"
ln -sfnT "$HOME/probe" "$lib/ui"
cp "$bin" "$HOME/.local/bin/hoshira"
"$HOME/.local/bin/hoshira" --json settings | jq -e .ok
until_ok settings_ready Home
until_ok settings_title
launcher_call settings close
until_ok settings_ready ""
# Niri's -p argument must match the path of the active Quickshell instance.
binding_call() { "$lib/quickshell" ipc -p "$(readlink -f "$lib/ui")" call "$@"; }
binding_call launcher toggle
capture applications
empty_search() { launcher_call searchTest search "hoshira-absent-329519" | grep -q true:0; }
until_ok empty_search
fuzzy_search() { launcher_call searchTest search "hsra изолированный" | grep -q true:1; }
until_ok fuzzy_search
search_ready() { launcher_call searchTest search "изолированный hos" | grep -q true:1; }
until_ok search_ready
capture launcher
launcher_call searchTest submit
until_ok test -f "$HOME/launched"
recorded() { "$bin" launcher history | jq -e '.history.counts["hoshira-test"] == 1' >/dev/null; }
until_ok recorded
until_ok grep -q "ISLAND winit 0" "$HOME/buttons.log"

launcher_call launcher toggle
first_result() { launcher_call searchTest first | grep -q "^$1$"; }
until_ok first_result hoshira-test
launcher_call searchTest recent
until_ok first_result hoshira-test
capture recent
"$bin" launcher clear
until_ok first_result empty
launcher_call launcher toggle
launcher_closed() { [[ $(grep -c "ISLAND winit 0" "$HOME/buttons.log") -ge 2 ]]; }
until_ok launcher_closed
before_suffix=$(grep -c "ISLAND winit 0" "$HOME/buttons.log")
launcher_call launcher toggle
double_suffix() { launcher_call searchTest search "DoubleSuffixProbe" | grep -q true:1; }
until_ok double_suffix
until_ok first_result hoshira-probe.desktop
launcher_call searchTest submitGtk
until_ok test -f "$HOME/gtk-entry"
grep -Fxq hoshira-probe.desktop.desktop "$HOME/gtk-entry"
suffix_closed() { [[ $(grep -c "ISLAND winit 0" "$HOME/buttons.log") -gt $before_suffix ]]; }
until_ok suffix_closed
"$bin" launcher clear >/dev/null
echo 'Launcher: focus, keyword search, desktop entry execution and double suffix OK'
until_ok island_state audio 'true:false:'
island_call volume
until_ok island_state audio 'true:false:42'
island_call scrollSpeaker 120
until_ok island_state audio 'true:false:47'
island_call scrollSpeaker -120
until_ok island_state audio 'true:false:42'
island_call mute
until_ok island_state audio 'true:true:42'
island_call mute
until_ok island_state audio 'true:false:42'
echo 'Audio service: private PipeWire volume and mute OK'
if python3 -c 'import dbus, gi' 2>/dev/null; then
    python3 tests/tray.py >"$HOME/tray.log" 2>&1 & notifier=$!
    tray_state() { launcher_call trayTest state 2>/dev/null | grep -q "$1"; }
    until_ok tray_state 1/2
    indicator() { launcher_call panel-winit-top summary | grep -qF "$1"; }
    until_ok indicator "Раскладка=English (US)"
    launcher_call panel-winit-top keyboardMenu
    capture languages
    launcher_call panel-winit-top keyboardChoose 1
    until_ok indicator "Раскладка=Russian"
    source tests/keyboard.inc
    launcher_call panel-winit-top keyboardMenu
    sleep .35
    launcher_call panel-winit-top keyboardSettings
    until_ok settings_ready InputDevices
    launcher_call settings close
    sleep .35
    until_ok indicator "Ethernet=eth0"
    until_ok indicator "Bluetooth=Включён"
    until_ok indicator "Батарея=73 % · зарядка"
    until_ok indicator "Микрофон=Включён"
    until_ok indicator "Звук=42 %"
    if [[ -f /usr/lib/qt6/qml/org/kde/plasma/workspace/dbus/qmldir ]]; then
        until_ok indicator "Не беспокоить=Включён"
    fi
    launcher_call panel-winit-top summary
    "$bin" config set preferences '{"hidden_indicators":["keyboard","mic","battery","bluetooth"]}' >/dev/null
    filtered_icons(){ [[ $(launcher_call panel-winit-top visibleIcons) == "wired,sound@32" ]]; }
    until_ok filtered_icons
    "$bin" config set preferences '{"hidden_indicators":["network","mic","battery","bluetooth","sound","monitor"]}' >/dev/null
    only_overview(){ [[ $(launcher_call panel-winit-top visibleIcons) == "@32" ]]; }
    until_ok only_overview
    "$bin" config set preferences '{"hidden_indicators":["keyboard","mic","battery","bluetooth"]}' >/dev/null
    until_ok filtered_icons
    [[ $(launcher_call panel-winit-top keyboardVisible) == false ]]
    until_ok indicator "Микрофон=Включён"
    "$bin" config set preferences '{"hidden_indicators":[]}' >/dev/null
    echo 'Indicators: keyboard switch, network, Bluetooth, audio and battery OK'
    check_page(){ [[ $(launcher_call panel-winit-top currentPage) == "$1" ]]; }
    launcher_call panel-winit-top shortcut wired
    until_ok check_page 1
    launcher_call panel-winit-top openSettings
    until_ok settings_ready NetworkPage
    launcher_call settings close
    sleep .35
    launcher_call panel-winit-top shortcut bluetooth
    until_ok check_page 3
    launcher_call panel-winit-top shortcut sound
    until_ok check_page 4
    if command -v pw-play >/dev/null && command -v pw-record >/dev/null; then
        mic_visible(){ launcher_call panel-winit-top visibleIcons | grep -qw mic; }
        mic_idle(){ ! mic_visible; }
        until_ok mic_idle
        pw-record --raw --target hoshira_mic --format s16 - >/dev/null & recording=$!
        until_ok mic_visible
        launcher_call panel-winit-top shortcut mic
        until_ok check_page 4
        for i in 1 2; do
            pw-play --raw --target hoshira_test --format s16 -P '{ application.name = "Demo" }' - </dev/zero & players[$i]=$!
        done
        streams_match(){ launcher_call panel-winit-top audioStreams | jq -e "$1" >/dev/null; }
        until_ok streams_match '.users == ["pw-record"] and .groups[0][0:2] == ["Demo",2]'
        launcher_call panel-winit-top adjustGroup
        until_ok streams_match '.groups[0][2] == 35'
        capture mixer
        stop "$recording"
        stop "${players[1]}"
        stop "${players[2]}"
        until_ok mic_idle
        until_ok streams_match '.groups == []'
        pw-record --raw --target hoshira_mic --format s16 -P '{ application.id = "anomaly.hex" }' - >/dev/null & recording=$!
        until_ok mic_visible
        if launcher_call panel-winit-top visibleIcons | grep -qw hex; then exit 1; fi
        "$bin" config set preferences '{"hidden_indicators":["mic"]}' >/dev/null
        until_ok mic_idle
        stop "$recording"
        until_ok mic_idle
        "$bin" config set preferences '{"hidden_indicators":[]}' >/dev/null
        echo 'Audio streams: mixer and shared microphone indicator OK'
    fi
    launcher_call panel-winit-top details
    until_ok check_page 0
    panel_fits(){ [[ $(launcher_call panel-winit-top fitsPage) == true ]]; }
    until_ok panel_fits
    [[ $(launcher_call panel-winit-top modeRow) == true ]]
    capture indicators
    launcher_call panel-winit-top loadPage
    samples_ready(){ [[ $(launcher_call panel-winit-top loadReady) == true ]]; }
    until_ok samples_ready
    perf_state(){ [[ $(launcher_call perfTest state) == "$1" ]]; }
    until_ok perf_state cpu:true
    until_ok panel_fits
    capture performance
    launcher_call perfTest toggle
    process_rows(){ [[ $(launcher_call perfTest rows) -gt 0 ]]; }
    until_ok process_rows
    until_ok panel_fits
    launcher_call perfTest toggle
    until_ok panel_fits
    echo 'Control center: no scrolling on overview or expanded process list'
    launcher_call perfTest tab 1
    until_ok perf_state ram:false
    capture performance-ram
    launcher_call perfTest tab 2
    until_ok perf_state gpu:true
    capture performance-gpu
    launcher_call panel-winit-top page 0
    aligned_mask() { [[ $(launcher_call "panel-winit-${1:-top}" maskAligned) == true ]]; }
    until_ok aligned_mask
    launcher_call panel-winit-top mic
    until_ok indicator "Микрофон=Выключен"
    launcher_call panel-winit-top mic
    until_ok indicator "Микрофон=Включён"
    launcher_call panel-winit-top page 1
    capture network
    launcher_call panel-winit-top page 2
    capture power
    launcher_call panel-winit-top page 3
    capture bluetooth
    launcher_call panel-winit-top page 4
    capture devices
    launcher_call panel-winit-top page 5
    until_ok panel_fits
    capture session
    launcher_call panel-winit-top page 0
    game_mode() { "$bin" config get | jq -e --arg mode "$1" '.config.preferences.game_mode == $mode' >/dev/null; }
    until_ok game_mode off
    for mode in auto on off; do
        launcher_call panel-winit-top gameMode true
        until_ok game_mode "$mode"
        until_ok check_page 0
    done
    launcher_call panel-winit-top gameMode false
    until_ok settings_ready GameSettings
    game_mode off
    launcher_call settings close
    launcher_call panel-winit-top details
    until_ok check_page 0
    night_mode() { "$bin" config get | jq -e --arg mode "$1" '.config.preferences.night_mode == $mode' >/dev/null; }
    launcher_call panel-winit-top nightLight true
    until_ok night_mode on
    launcher_call panel-winit-top nightLight true
    until_ok night_mode off
    launcher_call panel-winit-top nightLight false
    until_ok settings_ready NightLight
    capture night-light
    launcher_call settings page 0
    until_ok settings_ready StylePage
    capture appearance
    launcher_call settings find Моноширинный
    appearance_visible() { [[ $(launcher_call settings field) == "Моноширинный" ]]; }
    until_ok appearance_visible
    launcher_call appearanceTest filter
    choose_heading() { [[ $(launcher_call appearanceTest choose) == true ]]; }
    until_ok choose_heading
    heading_saved() { "$bin" config get | jq -e '.config.fonts.heading=="Inter"' >/dev/null; }
    until_ok heading_saved
    "$bin" config set fonts '{"ui":"Onest","numbers":"Inter"}' | jq -e .changed
    launcher_call settings close
    niri msg action switch-layout next
    until_ok indicator "Раскладка=English (US)"
    modules_on() { [[ $(launcher_call "panel-winit-$1" modules) == "$2" ]]; }
    grouped=$(jq -c '.["*"] = {top_center:["indicators","island","tray","workspaces"]}' <<< "$defaults")
    "$bin" config set layouts "$grouped" | jq -e .changed
    until_ok modules_on top "control,island,tray,workspaces"
    launcher_call panel-winit-top details
    until_ok launcher_call panel-winit-top currentPage | grep -q '^0$'
    launcher_call panel-winit-top history
    inbox_open() { [[ $(launcher_call panel-winit-top inboxOpen) == true ]]; }
    until_ok inbox_open
    until_ok aligned_mask
    launcher_call panel-winit-top dismiss
    "$bin" config set layouts "$defaults" | jq -e .changed
    until_ok modules_on top "workspaces,island,tray,control"
    echo 'Zones: ordering around island, independent control center OK'
    source tests/island-placement.inc
    launcher_call trayTest interact
    until_ok grep -q activated "$HOME/tray.log"
    until_ok grep -q secondary "$HOME/tray.log"
    until_ok grep -q "scroll 120 vertical" "$HOME/tray.log"
    launcher_call trayTest expand
    until_ok tray_state 2/2
    capture tray
    launcher_call trayTest menu
    until_ok grep -q "menu requested" "$HOME/tray.log"
    capture tray-menu
    until_ok aligned_mask
    launcher_call menuTest select
    until_ok grep -q "event clicked" "$HOME/tray.log"
    move_tray() {
        "$bin" config set layouts "$(jq -c --arg zone "$1" '.["*"] |= ( .top_right = ["indicators"] | if $zone == "hidden" then . else .[$zone] = ["tray"] end )' <<< "$defaults")" | jq -e .changed
    }
    move_tray bottom_left
    until_ok two_panels
    until_ok tray_state 1/2
    launcher_call trayTest menu
    capture tray-bottom
    until_ok aligned_mask bottom
    launcher_call menuTest select
    second_click() { [[ $(grep -c 'event clicked' "$HOME/tray.log") -eq 2 ]]; }
    until_ok second_click
    move_tray hidden
    until_ok one_panel
    "$bin" config set layouts "$defaults" | jq -e .changed
    until_ok tray_state 1/2
    stop "$notifier"
    tray_removed() { island_state trayCount "^0$"; }
    until_ok tray_removed
    echo "Tray: status, activation, scroll, menu, placement and removal OK"
    naomi_music() { [[ $(launcher_call naomiMusic state) == "$1" ]]; }
    naomi_ears() { [[ $(launcher_call naomiMusic ears) == "$1" ]]; }
    "$bin" config set preferences '{"naomi_enabled":true,"naomi_headphones":true}' | jq -e .ok
    until_ok naomi_music true:false:false
    until_ok naomi_ears true
    python3 tests/mpris.py >"$HOME/mpris.log" 2>&1 & player=$!
    until_ok island_state mediaState 'Трек 1:true'
    until_ok naomi_music true:true:true
    "$bin" config set preferences '{"naomi_ears":false}' | jq -e .changed
    until_ok naomi_ears false
    until_ok naomi_music true:true:true
    sleep 1.9
    capture music
    binding_call media next
    until_ok island_state mediaState "Трек 2:true"
    until_ok island_state lyricState "^true:Строка 2:"
    capture music-lyrics
    before=$(island_call lyricLayout)
    island_call control toggle
    until_ok island_state mediaState '^:true'
    until_ok naomi_music true:true:false
    sleep .35
    until_ok island_state lyricState "^false:Строка 2:false"
    until_ok island_state pausedTitle "^Трек 2:0:true"
    capture music-paused
    frozen_progress=$(island_call highlight)
    sleep .35
    [[ $(island_call highlight) == "$frozen_progress" ]]
    island_call control toggle
    until_ok island_state mediaState "Трек 2:true"
    until_ok naomi_music true:true:true
    sleep .35
    [[ $(island_call lyricLayout) == "$before" ]]
    [[ $(island_call highlight) != "$frozen_progress" ]]
    echo "Island: stable lyric layout and pause/resume OK"
    binding_call media previous
    until_ok island_state mediaState "Трек 1:true"
    until_ok island_state lyricState "^false::false"
    island_call control next
    until_ok island_state mediaState "Трек 2:true"
    island_call control prev
    until_ok island_state mediaState "Трек 1:true"
    binding_call media toggle
    until_ok grep -q 'Paused 1' "$HOME/mpris.log"
    until_ok island_state mediaState '^:true'
    island_call control toggle
    until_ok grep -q 'Playing 1' "$HOME/mpris.log"
    island_call expand
    expanded_again() { [[ $(grep -c "ISLAND winit 1" "$HOME/buttons.log") -ge 3 ]]; }
    until_ok expanded_again
    capture island
    island_call collapse
    collapsed_again() { [[ $(grep -c "ISLAND winit 0" "$HOME/buttons.log") -ge 3 ]]; }
    until_ok collapsed_again
    stop "$player"
    until_ok island_state mediaState '^:false'
    until_ok naomi_music true:false:false
    until_ok naomi_ears false
    "$bin" config set preferences '{"naomi_ears":true}' | jq -e .changed
    until_ok naomi_ears true
    "$bin" config set preferences '{"naomi_enabled":false,"naomi_headphones":false}' | jq -e .ok
    echo 'Naomi: MPRIS playback, pause hold and disconnect OK'
    echo 'Island: MPRIS playback, pause hold and disconnect OK'
else
    echo "Пропущены трей и MPRIS (нет Python с dbus и gi)"
fi
niri msg action open-overview
until_ok overview true
capture software
if command -v ffmpeg >/dev/null; then
    awk -v a="$sharp" -v b="$(edges software)" 'BEGIN {exit !(b>0 && b<a*0.75)}'
fi
niri msg action close-overview
until_ok overview false
if grep -E 'ReferenceError|TypeError|Binding loop|Unable to assign|ERROR|is not defined|Quickshell was built against Qt|Failed to create DBusObjectManagerInterface for "org.bluez"' "$HOME"/*.log; then exit 1; fi
echo 'Niri: last window closed, empty panel removed'
stop "$buttons"
if [[ -n ${status_pid:-} ]] && command -v notify-send >/dev/null; then
    stop "$status_pid"
    HOSHIRA_TEST_INBOX=1 python3 tests/status.py >"$HOME/inbox-services.log" 2>&1 &
    until_ok grep -q ready "$HOME/inbox-services.log"
    HOSHIRA_DEV_RELOAD=1 quickshell -p "$HOME/probe" >"$HOME/inbox.log" 2>&1 & buttons=$!
    until_ok grep -q "Configuration Loaded" "$HOME/inbox.log"
    "$bin" config set layouts '{"*":{"top_center":["island"],"bottom_left":["notifications"]}}' | jq -e .changed
    source tests/notifications.inc
    if launcher_call panel-winit-top summary | grep -q "Bluetooth="; then exit 1; fi
    stop "$buttons"
    if grep -E 'ReferenceError|TypeError|Binding loop|Unable to assign|ERROR|is not defined|Quickshell was built against Qt|Failed to create DBusObjectManagerInterface for "org.bluez"' "$HOME/inbox.log"; then exit 1; fi
fi
stop "$compositor"
offline() { "$bin" desktop get | jq -e '.desktop == null' >/dev/null; }
until_ok offline
"$bin" doctor | jq -e '.core.niri == false'
echo 'Niri: disconnect cleared state, core still running'
