#!/usr/bin/env bash
# Standalone development assets, outside the watched shell tree.
set -euo pipefail
cd "$(dirname "$0")/../.."
src=tools/naomi-street
out=${1:-target/naomi-street}
mkdir -p "$out"
qt=${QT_TOOLS:-/usr/lib/qt6/bin}
g++ -std=c++20 -O2 -fPIC -Wall -Wextra "$src/bake.cpp" -o "$out/bake" $(pkg-config --cflags --libs Qt6Gui)
"$out/bake" ui/assets/naomi/city/model.png "$out"
"$qt/qsb" --qt6 -o "$out/atlas.frag.qsb" "$src/atlas.frag"
cp "$src"/*.qml ui/assets/fonts/Onest.ttf "$out/"
"$qt/qmllint" -W 0 "$out/Comparison.qml" "$out/shell.qml"
