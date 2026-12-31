#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
out=$(mktemp -d "${TMPDIR:-/tmp}/hoshira-pages.XXXXXXXX")
mkdir "$out/assets"
cp site/public/{style.css,site.js,naomi.js,fox.svg} "$out/"
cp site/public/nova/{idle,react,walk}.webp "$out/assets/"
cp ui/assets/fonts/{Onest.ttf,Onest-OFL.txt} ui/assets/{dusk.png,music/wave.webp,weather/{dawn,night}.webp} \
   docs/images/desktop.png ui/modules/island/FoxSprite.js LICENSES/Nayori-GPL-3.0.txt "$out/assets/"
cp LICENSES/Nayori-NOTICE "$out/assets/Nayori-NOTICE.txt"

# Общее содержимое и разные первые экраны. Все страницы лежат на одном уровне.
variants=(dusk workshop naomi)
filter=''
if [[ ${1:-} == --dusk ]]; then
    variants=(dusk)
    filter='/<details class="views">/,/<\/details>/d'
fi
for variant in "${variants[@]}"; do
    page=$variant
    if [[ $variant == dusk ]]; then page=index; fi
    sed -e "$filter" -e "s/@variant@/$variant/g" -e "/<!-- hero -->/r site/public/$variant.html" \
        -e '/<!-- hero -->/d' site/public/index.html > "$out/$page.html"
done
printf '%s\n' "$out"
