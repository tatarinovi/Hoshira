#!/usr/bin/env bash
# Local process fixtures only. Neither the real terminal nor any package manager is started.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-updates.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR" "$tmp/bin"
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software PATH="$tmp/bin:$PATH"
cp -a ui "$tmp/"
cp tests/updates-page.qml "$tmp/ui/test.qml"
cat >"$tmp/backend" <<'PY'
#!/usr/bin/env python3
import sys,json,os,time
if sys.argv[1]=='integrations': print('{"ok":true}'); sys.exit()
assert sys.argv[1]=='updates'
with open(os.environ['HOME']+'/calls','a') as f: print(*sys.argv[1:],file=f)
def source(items):
    return dict(state='available',items=items,stale=sys.argv[2]=='status',checked_at=int(time.time()), attempted_at=int(time.time()))
shell=source([])
shell.update(current='123456789',latest='987654321')
pacman=source([dict(name=name,current=old,latest=new) for name,old,new in [('linux-cachyos','6.18.1','6.18.2'),('mesa','25.3.1','25.3.2'),('kitty','0.44.0','0.44.1')]]+[dict(name='local-'+str(i),current='1',latest='2') for i in range(9)])
aur=source([dict(name='aur-package-'+str(i),current='1',latest='2') for i in range(4)])
if sys.argv[2]=='due': pacman.update(state='error',error={'message':'Ошибка сети'})
changed = ['pacman'] if sys.argv[2]=='due' else ['hoshira','pacman'] if not os.path.exists(os.environ['HOME']+'/sent') else []
if sys.argv[2]=='check': open(os.environ['HOME']+'/sent','w').close()
print(json.dumps(dict(ok=True,new_updates=changed,sources=dict(hoshira=shell,pacman=pacman,aur=aur))))
PY
cat >"$tmp/bin/notify-send" <<'SH'
#!/bin/sh
echo "$*" >> "$HOME/notices"
SH
chmod +x "$tmp/bin/notify-send"
cat >"$tmp/bin/systemd-run" <<'SH'
#!/bin/sh
set -eu
case "$*" in
    "--user --wait --pipe --quiet --collect --unit=hoshira-upgrade --expand-environment=no -- $HOME/backend upgrade system --gui") target=system ;;
    "--user --wait --pipe --quiet --collect --unit=hoshira-upgrade --expand-environment=no -- $HOME/backend upgrade hoshira --gui") target=hoshira ;;
    "--user --wait --pipe --quiet --collect --unit=hoshira-upgrade --expand-environment=no -- $HOME/backend upgrade all --gui --allow-aur-builds") target=all ;;
    *) exit 3 ;;
esac
echo "installer $target" >>"$HOME/calls"
if [ "$target" = system ]; then
    echo '{"event":"progress","phase":"auth"}' >&2
    sleep 0.35
    echo '{"event":"progress","phase":"sync"}' >&2
    echo '{"event":"progress","phase":"download","current":2,"total":8,"package":"linux-cachyos"}' >&2
    echo 'systemd diagnostic' >&2
    echo '{"event":"progress","phase":"not-a-phase"}' >&2
    sleep 0.65
    echo '{"event":"progress","phase":"download","percent":81}' >&2
    sleep 0.35
    echo '{"event":"progress","phase":"install","current":2,"total":1}' >&2
    sleep 0.35
    echo '{"event":"progress","phase":"hooks"}' >&2
elif [ "$target" = all ]; then
    echo '{"event":"progress","phase":"build","package":"aur-package-1"}' >&2
    sleep 0.35
fi
echo '{"ok":true}'
SH
chmod +x "$tmp/backend" "$tmp/bin/systemd-run"
timeout 14 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q UPDATES_PAGE_PASS "$tmp/log"
[[ $(cat "$tmp/notices") == "-a Hoshira -i system-software-update Доступны обновления Hoshira   /   Arch Linux · 12" ]]
# Arch's minimal CI image has Python for the fake backend but no diffutils.
python3 -c '
import difflib, pathlib, sys
expected = sys.stdin.readlines()
actual = pathlib.Path(sys.argv[1]).read_text().splitlines(True)
sys.stderr.writelines(difflib.unified_diff(expected, actual))
sys.exit(expected != actual)
' "$tmp/calls" <<'CALLS'
updates status 0
updates check
installer hoshira
updates check
installer system
updates check
updates check all
installer all
updates check all
updates due 6 all
CALLS
! grep -Eq 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign|WARN scene' "$tmp/log"
