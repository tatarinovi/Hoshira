#!/usr/bin/env bash
# Optional HOSHIRA_LANGUAGE_FIXTURES is an offline archive directory.
set -euo pipefail
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export XDG_DATA_HOME="$temp/data" HOME="$temp"
mkdir -p "$temp/bin"
export PATH="$temp/bin:$PATH"
bin="${CARGO_TARGET_DIR:-target}/debug/hoshira"
cat >"$temp/bin/curl" <<'SH'
#!/usr/bin/env bash
set -eu
while [[ $1 != -o ]]; do shift; done
if [[ -z ${HOSHIRA_LANGUAGE_FIXTURES:-} ]]; then echo bad >"$2"; exit; fi
case "$3" in
    */translate-en_ru-*) file=en_ru.zip ;;
    */translate-ru_en-*) file=ru_en.zip ;;
    */ctranslate2-*) file=ctranslate2.whl ;;
    */sentencepiece-*) file=sentencepiece.whl ;;
    */rus.traineddata) file=rus.traineddata ;;
    *) exit 1 ;;
esac
cp --reflink=auto "$HOSHIRA_LANGUAGE_FIXTURES/$file" "$2"
SH
chmod +x "$temp/bin/curl"
reject(){
    if "$bin" "$@" </dev/null >"$temp/reply"; then exit 1; fi
    jq -e '.ok == false and (.error.message|length > 0)' "$temp/reply" >/dev/null
}
"$bin" models list | jq -e '.ok and (.models|length == 4)'
reject models remove eng
reject models install ../invalid
reject translate en_ru
HOSHIRA_LANGUAGE_FIXTURES="" reject models install rus
test ! -e "$XDG_DATA_HOME/hoshira/tessdata/rus.traineddata"
if [[ -n ${HOSHIRA_LANGUAGE_FIXTURES:-} ]]; then
    for lang in rus en_ru ru_en; do
        "$bin" models install "$lang" | jq -e --arg id "$lang" '.models[]|select(.id==$id)|.installed and .managed'
    done
    echo 'Hello world.' | "$bin" translate en_ru | jq -er .text | grep -i 'мир'
    echo 'Я люблю читать книги.' | "$bin" translate ru_en | jq -er .text | grep -i books
    for lang in en_ru ru_en rus; do "$bin" models remove "$lang" | jq -e '.ok'; done
    test ! -d "$XDG_DATA_HOME/hoshira/translation/ct2-4.9.5-cp314"
fi
echo LANGUAGE_CLI_PASS
