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
count=$(wc -l <"$HOME/calls")
case $count in
1) echo '{"ok":true,"available":true,"services":[{"unit":"hoshira-core.service","title":"Ядро","state":"active","enabled":"enabled"},{"unit":"hoshira-ui.service","title":"Интерфейс","state":"failed","result":"timeout"},{"unit":"yandex-music.service","title":"Музыка","state":"missing"}]}' ;;
2) echo '{"ok":true,"available":false,"services":[]}' ;;
3) echo "private"; exit 1 ;;
*) cat <<JSON
{"ok":true,"available":true,"services":[
{"unit":"hoshira-ui.service","title":"UI","state":"active","scope":"user","category":"shell","cpu_percent":$count,"memory_bytes":10485760},
{"unit":"hoshira-motion","title":"Motion","state":"inactive","scope":"process","category":"modules"},
{"unit":"hoshira-connect.service","title":"Hoshira Connect","state":"active","scope":"user","category":"modules","restartable":true},
{"unit":"rawline.service","title":"Rawline","state":"active","scope":"user","category":"external","restartable":true},
{"unit":"yandex-music.service","title":"Music","state":"failed","scope":"user","category":"external","restartable":true}]}
JSON
;;
esac
SH
cat >"$tmp/systemctl" <<'SH'
#!/usr/bin/env bash
echo "$*" >>"$HOME/actions"
[[ "$*" == "--user try-restart hoshira-connect.service" ]]
SH
export PATH="$tmp:$PATH"
chmod +x "$tmp/hoshira" "$tmp/systemctl"
timeout 20 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q DIAGNOSTICS_PAGE_PASS "$tmp/log"
[[ $(wc -l <"$HOME/calls") == 6 ]]
diff -u - "$HOME/actions" <<'EXPECTED'
--user try-restart hoshira-connect.service
--user restart yandex-music.service
EXPECTED
! grep -Eq 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign' "$tmp/log"
