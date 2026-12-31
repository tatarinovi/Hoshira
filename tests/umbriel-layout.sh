#!/usr/bin/env bash
# Проверка редактора с копией примера Umbriel и подменным источником данных.
set -euo pipefail
qs=${QUICKSHELL:-$HOME/.local/lib/hoshira/quickshell}
[[ -x $qs ]] || qs=quickshell
tmp=$(mktemp -d /tmp/hoshira-umbriel-layout-test.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION
unset UMBRIEL_SOCKET NIRI_SOCKET XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
mkdir -m700 "$tmp/run" "$tmp/settings" "$tmp/assets"
cp -r ui/design ui/i18n "$tmp/"
cp -r ui/assets/fonts "$tmp/assets/"
cp ui/settings/{PageText,SettingsGroup,ResetButton,UmbrielGeometry}.qml "$tmp/settings/"
cp tests/umbriel-layout.qml "$tmp/test.qml"
cp /usr/share/umbriel/config.toml "$tmp/base.toml"
umbriel config validate -c "$tmp/base.toml"
umbriel config schema --json > "$tmp/schema.json"
cd "$tmp"
python3 - <<'PY'
import json, tomllib
from pathlib import Path

schema = json.loads(Path("schema.json").read_text())
print("Umbriel", schema["version"])
fields = {o["path"]: o for o in schema["options"] if o["type"] != "table"
          and o["path"].startswith(("appearance.", "layout.")) and not o["path"].startswith("appearance.blur.")}
base = tomllib.loads(Path("base.toml").read_text())
included = {}
for path in fields:
    value = base
    for part in path.split("."):
        value = value.get(part, {})
    if value != {}:
        included[path] = value
Path("Fixture.js").write_text("var schema = " + json.dumps(fields) + ";\nvar included = " + json.dumps(included))
PY

timeout 15 "$qs" -p "$tmp/test.qml" 2>&1 | tee test.log
grep -q UMBRIEL_LAYOUT_PASS test.log
if grep -E 'ERROR|TypeError|ReferenceError|Binding loop|Unable to assign|WARN scene|recursive rearrange' test.log; then exit 1; fi
python3 - <<'PY'
import json
from pathlib import Path

line = next(line for line in Path("test.log").read_text().splitlines() if "UMBRIEL_LAYOUT_PASS " in line)
draft = json.loads(line.split("UMBRIEL_LAYOUT_PASS ", 1)[1])
with Path("config.toml").open("w") as out:
    print('include.files = ["base.toml"]', file=out)
    for key, value in draft.items():
        print(key, "=", json.dumps(value, ensure_ascii=False), file=out)
PY
umbriel config validate -c "$tmp/config.toml"
