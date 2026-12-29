#!/usr/bin/env bash
# Reproduce the Stage 09.5 compatibility gap without running an external shell.
set -euo pipefail
cd "$(dirname "$0")/.."
src=$(realpath -- "${1:?Укажите каталог исходников qs-rs}")
root=$PWD
target=$(realpath -m "${CARGO_TARGET_DIR:-target}")
[[ -f "$src/crates/quickshell-services-pipewire/build.rs" ]]
tmp=$(mktemp -d /tmp/hoshira-qs-rs.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export LC_ALL=C.UTF-8 HOME=$tmp XDG_CACHE_HOME=$tmp/cache XDG_RUNTIME_DIR=$tmp/run
export XDG_DATA_HOME=$tmp/data XDG_STATE_HOME=$tmp/state XDG_CONFIG_HOME=$tmp/config
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET DBUS_SESSION_BUS_ADDRESS DBUS_SYSTEM_BUS_ADDRESS
unset QML_IMPORT_PATH QML2_IMPORT_PATH HOSHIRA_TEST_SHOTS SESSION_MANAGER
mkdir -m700 "$tmp"/{run,cache,imports}

# A matching URI alone says nothing about the types or their behaviour.
find ui -name '*.qml' -exec awk '$1=="import" && $2~/^Quickshell(\.|$)/ {print $2}' {} + |
    sort -u >"$tmp/required"
sed -n 's/.*QmlModule::new("\([^"]*\)").*/\1/p' "$src"/crates/quickshell*/build.rs |
    sort -u >"$tmp/modules"
comm -23 "$tmp/required" "$tmp/modules" >"$tmp/missing"
if [[ -s "$tmp/missing" ]]; then
    cat "$tmp/missing" >&2
    exit 1
fi
echo "QML imports: $(wc -l <"$tmp/required")"
if grep -rFw 'PwNodePeakMonitor' "$src/crates"; then
    echo 'Упоминание PwNodePeakMonitor найдено. Проверьте регистрацию типа заново.' >&2
    exit 1
else
    [[ $? == 1 ]]
fi

# Use installed Qt metadata as a control. Hide exactly one QML export.
qml=$(qmake6 -query QT_INSTALL_QML)
lint=${QMLLINT:-/usr/lib/qt6/bin/qmllint}
for path in "$qml"/*; do
    if [[ $path != */Quickshell ]]; then ln -s "$path" "$tmp/imports/"; fi
done
cp -rL "$qml/Quickshell" "$tmp/imports/"
cp -r ui "$tmp/"
cd "$tmp"
media=ui/services/island/IslandMedia.qml
check() {
    "$lint" --bare -W 0 -I "$tmp/imports" -i ui/design/qmldir -i ui/services/audio/qmldir "$media"
}
check
sed -i 's@Quickshell.Services.Pipewire/PwNodePeakMonitor @Quickshell.Services.Pipewire/RemovedPeakMonitor @' \
    imports/Quickshell/Services/Pipewire/*.qmltypes
if check >without-peak.log 2>&1; then
    echo 'Отсутствие экспорта больше не воспроизводится' >&2
    exit 1
fi
grep -F 'PwNodePeakMonitor was not found' without-peak.log

# A static experiment on the copied file only. Reuse an already active FFT.
sed -i -e '/^import "\.\."$/a import "../audio"' \
    -e '/readonly property bool monitoring:/s/$/ \&\& AudioHistory.available/' \
    -e 's/Math.min(1, Math.sqrt(Math.max(0, meter.peak)))/AudioHistory.energy/' \
    -e '/^    PwNodePeakMonitor {$/,/^    }$/d' "$media"
check
echo QS_RS_STATIC_GAP_REPRODUCED

if [[ ${2:-} == --audio ]]; then
    # Verify the alternative signal on stock Quickshell with a private PipeWire server.
    # The fixture uses a synthetic audio source, so there is no MPRIS player.
    export CARGO_TARGET_DIR=$target
    mkdir tests
    cp "$root"/tests/{visualizer.sh,visualizer.qml,desktop-save.qml,widgets.qml} tests/
    sed -i 's/clock: ({date:new Date()})/clock: ({date:new Date(),showSeconds:false})/' tests/desktop-save.qml
    sed -i '/readonly property bool playing:/c\    readonly property bool playing: true' "$media"
    sed -i '/^import "services\/audio"/a import "services/island"
            /^ShellRoot {/a\    IslandMedia { id: media; active: true }
            s/const signal = spectrum.length/const signal = media.monitoring \&\& media.energy > 0 \&\& spectrum.length/' tests/visualizer.qml
    grep -q 'media.energy > 0' tests/visualizer.qml
    bash tests/visualizer.sh
fi
