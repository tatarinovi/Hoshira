#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
out=$(mktemp -d "${TMPDIR:-/tmp}/hoshira-pages.XXXXXXXX")
mkdir "$out/assets"
cp site/public/{index.html,style.css,site.js,fox.svg} "$out/"
cp ui/assets/fonts/{Onest.ttf,Onest-OFL.txt} ui/assets/dusk.png docs/images/desktop.png "$out/assets/"
printf '%s\n' "$out"
