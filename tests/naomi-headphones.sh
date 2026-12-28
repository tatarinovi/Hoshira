#!/usr/bin/env bash
# Offscreen Qt does not contact the user's compositor or listen to real players.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d /tmp/sorae-headphones.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
qt=${QT_TOOLS:-/usr/lib/qt6/bin}
export HOME=$tmp XDG_RUNTIME_DIR=$tmp XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_SCALE_FACTOR=1
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY NIRI_SOCKET SESSION_MANAGER
mkdir -p "$tmp/modules/naomi" "$tmp/assets/naomi"
cp -r ui/assets/naomi/street "$tmp/assets/naomi/"
cp ui/modules/naomi/LeanFigure.qml "$tmp/modules/naomi/"
for file in ui/modules/naomi/Street*.qml; do
    if [[ -f $file ]]; then cp "$file" "$tmp/modules/naomi/"; fi
done
cd "$tmp"
cat > test.qml <<'QML'
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import "modules/naomi"

Window {
    id: win
    width: 360; height: 784
    visible: true

    LeanFigure {
        id: actor
        anchors.fill: parent
        direction: Qt.point(-.9, -.5)
        phase: 0
    }
    // Start from stillness. Reverse once halfway through the lift, then
    // run the full gesture and compare identical poses in both directions.
    Timer {
        id: clock
        interval: 24
        repeat: true
        running: true
        property int step: 0
        property real last: 0
        function take(name: string, playing: bool): void {
            stop();
            actor.grabToImage(image => {
                if (!image.saveToFile(name + ".png")) Qt.exit(1);
                ++step;
                actor.musicPlaying = playing;
                start();
            });
        }
        onTriggered: {
            const t = actor.headphonesProgress;
            if (!isFinite(t) || t < 0 || t > 1 || Math.abs(t - last) > .38) {
                console.error("Discontinuous headphones motion", last, t);
                Qt.exit(1);
                return;
            }
            last = t;
            if (step === 0 && actor.ready && t === 0) take("before", true);
            else if (step === 1 && t >= .48) take("lift", false);
            else if (step === 2 && t === 0) take("reversed", true);
            else if (step === 3 && t === 1) take("listening", false);
            else if (step === 4 && t === 0) take("after", false);
            else if (step === 5) Qt.quit();
        }
    }
}
QML
"$qt/qmllint" -W 0 test.qml modules/naomi/LeanFigure.qml
timeout 15 "$qt/qml" test.qml
cmp before.png reversed.png
cmp before.png after.png
part() { ffmpeg -v error -i "$1.png" -vf "crop=$2" -f md5 -; }
# Fixed body and face. The headband, earcups and arms move independently.
for frame in lift listening; do
    [[ $(part "$frame" 360:390:0:394) == "$(part before 360:390:0:394)" ]]
    [[ $(part "$frame" 58:25:249:90) == "$(part before 58:25:249:90)" ]]
done
[[ $(part lift 172:90:169:220) != "$(part before 172:90:169:220)" ]]
[[ $(part listening 172:90:169:220) == "$(part before 172:90:169:220)" ]]
for crop in 64:16:240:10 27:25:212:96 27:25:316:91 66:40:244:138; do
    [[ $(part listening "$crop") != "$(part before "$crop")" ]]
done
# At rest, the far ear is behind the face. Its edge may be visible, but it
# must cover substantially less of the portrait than the near shell does.
changed_area() {
    ffmpeg -v error -i before.png -i listening.png -filter_complex \
        "[0:v][1:v]blend=all_mode=difference,crop=38:36:$1:90,format=gray" \
        -f rawvideo - | od -An -v -tu1 | awk '{
            for(i=1;i<=NF;i++) if($i>16) count++
        } END {print count+0}'
}
far=$(changed_area 210)
near=$(changed_area 305)
(( far > 0 && 2 * far < near ))
echo STREET_HEADPHONES_PASS
