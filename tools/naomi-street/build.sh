#!/usr/bin/env bash
# Standalone development assets, outside the watched shell tree.
set -euo pipefail
cd "$(dirname "$0")/../.."
src=tools/naomi-street
out=${1:-target/naomi-street}
mkdir -p "$out"/{assets/naomi/street,services,layout,modules/naomi}
qt=${QT_TOOLS:-/usr/lib/qt6/bin}
compile() {
    g++ -std=c++20 -O2 -fPIC -Wall -Wextra "$src/$1.cpp" -o "$out/$2" $(pkg-config --cflags --libs Qt6Gui)
}
compile bake bake
compile lean lean-bake
compile headset headset-bake
"$out/bake" ui/assets/naomi/city/model.png "$out"
"$out/lean-bake" ui/assets/naomi/street/lean.png "$out/assets/naomi/street"
"$out/headset-bake" "$src/headset.png" "$out/assets/naomi/street"
compile hair/bake hair-bake
mkdir -p "$out/assets/naomi/street/hair"
"$out/hair-bake" "$out/assets/naomi/street/bob.png" "$out/assets/naomi/street/hair"
for pose in pose-a pose-b; do
    compile "$pose/bake" "$pose-bake"
    mkdir -p "$out/assets/naomi/street/$pose"
    "$out/$pose-bake" "$src/stances.png" "$out/assets/naomi/street/$pose"
done
compile walk walk-bake
"$out/walk-bake" "$out/assets/naomi/street" "$out/assets/naomi/street"
tools/build-motion "$out/motion"
"$qt/qsb" --qt6 -o "$out/atlas.frag.qsb" "$src/atlas.frag"
cp "$src"/*.qml ui/assets/fonts/Onest.ttf "$out/"
cp ui/services/Naomi{Perch,Pointer,MistSource}.qml "$out/services/"
cp ui/layout/NaomiOverlay.qml "$out/layout/"
cp ui/modules/naomi/{LeanFigure,MistFigure,Street*}.qml "$out/modules/naomi/"
"$qt/qmllint" -W 0 "$out/Comparison.qml" "$out/shell.qml" "$out/lean.qml" "$out/stances.qml" \
    "$out"/modules/naomi/*.qml "$out"/layout/Naomi*.qml "$out"/services/Naomi*.qml
