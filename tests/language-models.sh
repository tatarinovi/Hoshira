#!/usr/bin/env bash
# Only the temporary backend can be invoked. No real language packages.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-languages.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/language-models.qml "$tmp/ui/test.qml"
cat >"$tmp/backend" <<'PY'
#!/usr/bin/env python3
import json,sys,time
from pathlib import Path
base=Path.home()
with (base/'calls').open('a') as calls: print(*sys.argv[1:],file=calls)
cmd=sys.argv[1:]
installed=base/'model'
runtime=base/'engine'
failed=base/'failed'
if cmd==['models','install','en_ru']:
    time.sleep(.15)
    installed.touch()
    runtime.touch()
elif cmd==['models','remove','en_ru']:
    installed.unlink()
elif cmd==['models','install','ru_en']:
    failed.touch()
    print(json.dumps({'ok':False,'error':{'message':'Модель недоступна'}}))
    sys.exit(1)
elif cmd!=['models','list']: sys.exit(2)
rows=[dict(id=code,title=code,kind='translation' if '_' in code else 'ocr',bytes=4194304,installed=code in ['rus','eng'] or (code=='en_ru' and installed.exists()),managed=code=='rus' or (code=='en_ru' and installed.exists())) for code in ['rus','eng','en_ru','ru_en']]
print(json.dumps(dict(ok=True,models=rows,runtime_bytes=0 if runtime.exists() else 1048576,runtime_error='Нужен движок' if failed.exists() else '')))
PY
chmod +x "$tmp/backend"
timeout 12 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q MODELS_PAGE_PASS "$tmp/log"
diff -u - "$tmp/calls" <<'CALLS'
models list
models install en_ru
models list
models remove en_ru
models install ru_en
models list
CALLS
! grep -Eq 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign' "$tmp/log"
