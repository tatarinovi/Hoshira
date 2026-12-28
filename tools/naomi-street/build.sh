#!/usr/bin/env bash
# Standalone development assets, outside the watched shell tree.
set -euo pipefail
cd "$(dirname "$0")/../.."
src=tools/naomi-street
out=${1:-target/naomi-street}
mkdir -p "$out/lean"
qt=${QT_TOOLS:-/usr/lib/qt6/bin}
compile() {
    g++ -std=c++20 -O2 -fPIC -Wall -Wextra "$src/$1.cpp" -o "$out/$2" $(pkg-config --cflags --libs Qt6Gui)
}
compile bake bake
compile lean lean-bake
"$out/bake" ui/assets/naomi/city/model.png "$out"
"$out/lean-bake" "$src/lean.png" "$out/lean"
"$qt/qsb" --qt6 -o "$out/atlas.frag.qsb" "$src/atlas.frag"
cp "$src"/*.qml ui/services/NaomiPerch.qml ui/assets/fonts/Onest.ttf "$out/"
"$qt/qmllint" -W 0 "$out/Comparison.qml" "$out/shell.qml" "$out/LeanFigure.qml" "$out/lean.qml"
