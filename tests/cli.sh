#!/usr/bin/env bash
# No live desktop, network, privileges or system services. 'script' supplies a PTY.
set -euo pipefail
root=$(mktemp -d /tmp/hoshira-cli.XXXXXXXX)
cleanup(){
    if [[ -n ${pid:-} ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf -- "$root"
}
trap cleanup EXIT
export HOME=$root XDG_RUNTIME_DIR=$root XDG_CONFIG_HOME=$root/config XDG_CACHE_HOME=$root/cache
export XDG_STATE_HOME=$root/state XDG_DATA_HOME=$root/data
export DBUS_SESSION_BUS_ADDRESS=unix:path=$root/no-bus DBUS_SYSTEM_BUS_ADDRESS=unix:path=$root/no-bus
unset WAYLAND_DISPLAY DISPLAY NIRI_SOCKET
mkdir "$root/bin"
cp "${CARGO_TARGET_DIR:-target}/debug/hoshira" "$root/bin/hoshira"
export PATH=$root/bin:$PATH
cat >"$root/bin/busctl" <<'MOCK'
#!/bin/sh
case "$*" in
    "--user --timeout=1s --auto-start=no --json=short call org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.DBus.Introspectable Introspect")
        printf '{"type":"s","data":["<node><interface name=\\"org.freedesktop.portal.%s\\"></interface></node>"]}\n' "${PORTAL:-FileChooser}" ;;
    *"NameHasOwner s org.gnome.Mutter.ScreenCast") echo "b true" ;;
    *) echo "b false" ;;
esac
MOCK
printf '#!/bin/sh\necho "Quickshell: fixture"\necho "Qt: 6.12 (built against 6.12)"\n' >"$root/bin/quickshell"
printf '#!/bin/sh\necho "child stdout"\n' >"$root/bin/sudo"
chmod +x "$root"/bin/*
export CODEX_HOME="$root/codex"
mkdir "$CODEX_HOME"
cat >"$root/bin/codex" <<'MOCK'
#!/bin/sh
touch "$HOME/codex-called"
read -r init
echo '{"id":1,"result":{}}'
read -r ready
read -r method
echo '{"id":2,"result":{"rateLimits":{"primary":{"usedPercent":32,"windowDurationMins":300}}}}'
MOCK
cat >"$root/bin/secret-tool" <<'MOCK'
#!/bin/sh
touch "$HOME/wallet"
echo test-only
MOCK
cat >"$root/bin/nm-online" <<'MOCK'
#!/bin/sh
test "$*" = "-q -t 45" && test -f "$HOME/online"
MOCK
chmod +x "$root/bin/nm-online"
entry='{"network":true,"delay":0,"workspace":"","command":"touch \"$HOME/started\"","app_id":"","shell":true}'
if hoshira --json startup "$entry" >"$root/offline"; then exit 1; fi
jq -e '.error.code=="network"' "$root/offline" >/dev/null
test ! -e "$root/started"
touch "$root/online"
hoshira --json startup "$entry"
test -e "$root/started"
cat >"$root/bin/gtk-launch" <<'MOCK'
#!/bin/sh
test "$#" = 1 || exit 1
echo "launcher output"
printf '%s' "$1" >"$HOME/launched"
test "$1" != missing.desktop
MOCK
chmod +x "$root/bin/gtk-launch"
hoshira --json open-app org.telegram.desktop --focus | jq -e '.ok and .focused==false and .window==null' >/dev/null
test "$(cat "$root/launched")" = org.telegram.desktop.desktop
if hoshira --json open-app missing >"$root/launch-failure"; then exit 1; fi
jq -e '.error.code=="launch"' "$root/launch-failure" >/dev/null
for bad in '--help' '/tmp/bad' 'foo --workspace' 'foo --focus --focus' 'foo --workspace --focus'; do
    read -ra args <<<"$bad"
    if hoshira --json open-app "${args[@]}" >"$root/bad"; then exit 1; fi
    jq -e '.error.code=="usage"' "$root/bad" >/dev/null
done
test "$(cat "$root/launched")" = missing.desktop
cat >"$root/bin/curl" <<'MOCK'
#!/bin/sh
read -r header
test "$header" = "Authorization: Bearer test-only" || exit 1
case "$*" in
    */credits) echo '{"data":{"total_credits":20,"total_usage":4.5}}'; printf 200; exit 0;;
esac
echo '{"data":{"usage_daily":1.24,"usage_weekly":7.83,"usage_monthly":18.60,"limit":50,"limit_remaining":31.4}}'
printf 200
MOCK
chmod +x "$root/bin/"*
unset OPENROUTER_API_KEY
hoshira --json ai-usage --codex-only | jq -e '.codex.primary.remaining == 68 and (has("openrouter")|not)' >/dev/null
test ! -e "$HOME/wallet"
rm "$HOME/codex-called"
hoshira --json ai-usage --openrouter-only | jq -e '.openrouter.balance == 15.5 and .openrouter.limit == 50 and (has("codex")|not)' >/dev/null
test ! -e "$HOME/codex-called"
hoshira --human ai-usage | grep -F 'Осталось · $31.40' >/dev/null
test -e "$HOME/wallet"
tty_run() { script -qec "$*" /dev/null </dev/null >"$root/tty"; }
failure() { local code=0; "$@" >"$root/failure" || code=$?; test "$code" = 1; }
hoshira help | jq -e '.ok and (.commands | length > 40)' >/dev/null
hoshira --json help >"$root/global-help"
hoshira help --json >"$root/local-help"
python3 -c 'import pathlib,sys; sys.exit(pathlib.Path(sys.argv[1]).read_bytes()!=pathlib.Path(sys.argv[2]).read_bytes())' "$root/global-help" "$root/local-help"
hoshira --human help 2>"$root/stderr" | head -14 >/dev/null
test ! -s "$root/stderr"
tty_run hoshira help
grep -q -- '--human' "$root/tty"
tty_run hoshira help --json
jq -e '.ok' "$root/tty" >/dev/null
tty_run hoshira --json upgrade system "2>$root/child"
grep -q 'child stdout' "$root/child"
jq -e '.ok and .target=="system"' "$root/tty" >/dev/null
failure hoshira --human config set show_seconds bad-json
grep -q 'Ошибка \[invalid_json\]' "$root/failure"
failure hoshira config set show_seconds bad-json
jq -e '.error.code=="invalid_json"' "$root/failure" >/dev/null
failure hoshira --human doctor
grep -q 'hoshira status core' "$root/failure"
grep -q 'Quickshell.*fixture' "$root/failure"
grep -q 'ScreenCast.*xdg-desktop-portal-gnome' "$root/failure"
hoshira --human updates status | grep 'Система.*нет данных' >/dev/null
hoshira --human models list | grep 'Языковые модели' >/dev/null
hoshira models list | jq -e '.models|length > 0' >/dev/null
hoshira --human spectrum </dev/null >"$root/stream"
test ! -s "$root/stream"
hoshira --human capture record bad maybe >"$root/stream" && exit 1
jq -e '.ok==false' "$root/stream" >/dev/null
hoshira --human assistant-context "" --json | grep 'Контекст проекта' >/dev/null
hoshira core >"$root/core.log" 2>&1 </dev/null &
pid=$!
for _ in {1..100}; do [[ -S $root/hoshira.sock ]] && break; sleep .03; done
hoshira --json activity get | jq -e '.ok and .days==[]' >/dev/null
hoshira --human activity get | grep -q 'Пока нет данных'
hoshira --json activity clear | jq -e .ok >/dev/null
hoshira doctor | jq -e '.compatibility.matched and .core.ui_api >= 30 and
    .environment.services["org.gnome.Mutter.ScreenCast"] and .environment.screencast_portal == false' >/dev/null
PORTAL=ScreenCast hoshira doctor | jq -e '.environment.screencast_portal == true' >/dev/null
hoshira --human config set preferences '{"magnifier":{"zoom":300,"size":320,"shape":"square"}}' >"$root/lens"
grep -q 'Лупа' "$root/lens"
grep -q 'Увеличение .*300 %' "$root/lens"
grep -q 'Размер .*320 px' "$root/lens"
grep -q 'Форма .*квадрат' "$root/lens"
grep -q 'Чёткие пиксели' "$root/lens"
tty_run hoshira doctor
grep -q 'API ядра' "$root/tty"
tty_run hoshira config get
grep -q 'Секунды' "$root/tty"
grep -q 'Формат видео.*MKV' "$root/tty"
grep -q 'Частота кадров.*30 кадров/с' "$root/tty"
grep -q 'Масштаб Наоми.*100 %' "$root/tty"
grep -q 'Комплект Наоми.*Карго' "$root/tty"
grep -q 'Верх Наоми.*Топ' "$root/tty"
grep -q 'Наушники Наоми.*нет' "$root/tty"
! grep -Eq 'game_active|version =|revision' "$root/tty"
tty_run hoshira --json config get
jq -e '.ok and .config.version' "$root/tty" >/dev/null
hoshira --human config set preferences '{"naomi_outfit":"iris"}' | grep 'Комплект Наоми.*Ирис' >/dev/null
hoshira --human config set preferences '{"naomi_ears":false}' | grep 'Ушки Наоми.*нет' >/dev/null
hoshira --human config set preferences '{"naomi_ears":true}' | grep 'Ушки Наоми.*да' >/dev/null
hoshira --human config set preferences '{"naomi_headphones":true}' | grep 'Наушники Наоми.*да' >/dev/null
hoshira --human config set preferences '{"naomi_headphones":false}' | grep 'Наушники Наоми.*нет' >/dev/null
hoshira --human config set preferences '{"naomi_outfit":"cargo"}' | grep 'Комплект Наоми.*Карго' >/dev/null
hoshira --human config set preferences '{"naomi_3d":{"outfit":"auto","clips":true}}' >"$root/wardrobe"
grep -q 'Гардероб Наоми 3D' "$root/wardrobe"
grep -q 'Комплект.*По расписанию' "$root/wardrobe"
grep -q 'Заколки.*да' "$root/wardrobe"
hoshira --human config set preferences '{"game_mode":"on"}' >"$root/patch"
grep -q 'Игровой режим.*включён' "$root/patch"
test "$(wc -l <"$root/patch")" = 2
hoshira --human game | grep 'Активен.*да' >/dev/null
hoshira game | jq -e '.mode=="on" and .active' >/dev/null
hoshira config set show_seconds true | jq -e '.config.show_seconds==true' >/dev/null
hoshira --human config set show_seconds true | grep 'Без изменений' >/dev/null
echo CLI_PASS
