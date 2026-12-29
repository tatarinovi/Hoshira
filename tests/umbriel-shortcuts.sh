#!/usr/bin/env bash
set -euo pipefail
qs=${QUICKSHELL:-$HOME/.local/lib/hoshira/quickshell}
tmp=$(mktemp -d /tmp/hoshira-umbriel-shortcuts.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config XDG_CACHE_HOME=$tmp/cache
export XDG_DATA_HOME=$tmp/data XDG_DATA_DIRS=$tmp/data XDG_STATE_HOME=$tmp/state
export DBUS_SESSION_BUS_ADDRESS=unix:path=$tmp/none DBUS_SYSTEM_BUS_ADDRESS=unix:path=$tmp/none
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
unset DISPLAY WAYLAND_DISPLAY WAYLAND_SOCKET SESSION_MANAGER UMBRIEL_SOCKET NIRI_SOCKET QT_QPA_PLATFORMTHEME
mkdir -m700 "$tmp/run" "$tmp/data" "$tmp/data/applications"
printf '[Desktop Entry]\nType=Application\nName=Тестовая программа\nExec=/usr/bin/true\n' > "$tmp/data/applications/org.example.Test.desktop"
cp -r ui "$tmp/"
cp tests/umbriel-shortcuts.qml "$tmp/ui/test.qml"
cd "$tmp"
cp /usr/share/umbriel/config.toml base.toml
cat >> base.toml <<'TOML'

[global_shortcuts."org.example.App"]
"toggle.overlay" = "Mod+Ctrl+G"
TOML
cat > config.toml <<'TOML'
[include]
files = ["base.toml"]
[keybinds]
"Mod+B" = { action = "overview-open", release = "overview-close", repeat = false, cooldown_ms = 180 }
"submap[resize],Mod+Q" = { release = "submap reset", submap = "reset" }
TOML
umbriel config validate -c "$tmp/config.toml"
python3 - <<'PY'
import json, tomllib
with open('ui/Fixture.js', 'w') as js:
    for name, path in [('base','base.toml'), ('root','config.toml')]:
        with open(path, 'rb') as f:
            data = tomllib.load(f)
        print('var', name, '=', json.dumps({k:v for k, v in data.items() if k in ['global_shortcuts','keybinds']}), file=js)
PY
timeout 20 "$qs" -p "$tmp/ui/test.qml" >test.log 2>&1 || { cat test.log; exit 1; }
grep -vE 'SHORTCUT_(DRAFT|CATALOG)' test.log || true
grep -q SHORTCUT_PASS test.log
if grep -E 'ERROR|WARN scene|TypeError|Binding loop|Unable to assign|ReferenceError|SyntaxError|Cannot read' test.log; then exit 1; fi

# Проверяем все сформированные команды и черновики настоящим валидатором.
python3 - <<'PY'
import json, pathlib, subprocess
def toml(value):
    if isinstance(value, dict):
        return '{ ' + ', '.join(f'{k} = {toml(v)}' for k,v in value.items()) + ' }'
    return json.dumps(value, ensure_ascii=False)
def validate(lines):
    path = pathlib.Path('check.toml').resolve()
    path.write_text('\n'.join(lines)+'\n')
    subprocess.run(['umbriel','config','validate','-c',str(path)], stdout=subprocess.DEVNULL, check=True)
catalog = []
drafts = 0
for line in pathlib.Path('test.log').read_text().splitlines():
    if 'SHORTCUT_CATALOG ' in line:
        catalog += json.loads(line.split('SHORTCUT_CATALOG ',1)[1])
    if 'SHORTCUT_DRAFT ' in line:
        data = json.loads(line.split('SHORTCUT_DRAFT ',1)[1])
        lines = ['[include]', 'files = ["base.toml"]', '[keybinds]']
        lines.extend(f'{toml(k)} = {toml(v)}' for k,v in data['keybinds'].items())
        for app, shortcuts in data.get('global_shortcuts', {}).items():
            lines.append('[global_shortcuts.' + toml(app) + ']')
            lines.extend(f'{toml(k)} = {toml(v)}' for k,v in shortcuts.items())
        validate(lines)
        drafts += 1
assert drafts and catalog
validate(['[keybinds]'] + [f'"submap[test{i}],Mod+Q" = {toml(action)}' for i,action in enumerate(catalog)])
print(f'Проверено действий: {len(catalog)}, черновиков: {drafts}')
PY
