#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-diagnostics.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/diagnostics-page.qml "$tmp/ui/test.qml"
cat >"$tmp/hoshira" <<'SH'
#!/usr/bin/env bash
[[ $* == diagnostics ]] || exit 1
echo call >>"$HOME/calls"
case $(wc -l <"$HOME/calls") in
1) echo '{"ok":true,"available":true,"services":[{"unit":"hoshira-core.service","title":"Ядро","state":"active","enabled":"enabled"},{"unit":"hoshira-ui.service","title":"Интерфейс","state":"failed","result":"timeout"},{"unit":"yandex-music.service","title":"Музыка","state":"missing"}]}' ;;
2) echo '{"ok":true,"available":false,"services":[]}' ;;
*) echo "private"; exit 1 ;;
esac
SH
chmod +x "$tmp/hoshira"
timeout 10 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q DIAGNOSTICS_PAGE_PASS "$tmp/log"
[[ $(wc -l <"$HOME/calls") == 3 ]]
! grep -Eq 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign' "$tmp/log"
