#!/usr/bin/env bash
# No session sockets, display, compositor or notification server from the host.
set -euo pipefail
if [[ ${1:-} != --private ]]; then
    root=$(mktemp -d /tmp/hoshira-live.XXXXXXXX)
    trap 'rm -rf -- "$root"' EXIT
    mkdir -m700 "$root/run"
    env -i HOME="$root" XDG_RUNTIME_DIR="$root/run" XDG_CONFIG_HOME="$root/config" \
        XDG_DATA_HOME="$root/data" XDG_CACHE_HOME="$root/cache" XDG_STATE_HOME="$root/state" \
        PATH="$PATH" LANG=C.UTF-8 HOSHIRA_TEST_SHOTS="${HOSHIRA_TEST_SHOTS:-}" \
        QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-target}" \
        timeout 35 dbus-run-session -- bash "$0" --private
    exit
fi
[[ $HOME == /tmp/hoshira-live.* && $XDG_RUNTIME_DIR == "$HOME/run" ]]
export DBUS_SYSTEM_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS
bin=$CARGO_TARGET_DIR/debug/hoshira
"$bin" core >"$HOME/core.log" 2>&1 & pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" || true' EXIT
for _ in {1..100}; do
    [[ -S $XDG_RUNTIME_DIR/hoshira.sock ]] && break
    sleep .02
done
python3 - "$bin" <<'PY'
import json, os, socket, subprocess, sys

def cli(*args, ok=True):
    run = subprocess.run([sys.argv[1], '--json', 'progress', *args], capture_output=True)
    response = json.loads(run.stdout)
    assert response['ok'] == ok == (run.returncode == 0), response
    return response

def connect():
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(7)
    s.connect(os.environ['XDG_RUNTIME_DIR'] + '/hoshira.sock')
    return s.makefile('rwb')

def send(client, op, **fields):
    client.write(json.dumps(dict(v=1, op=op, **fields)).encode() + b'\n')
    client.flush()
    return json.loads(client.readline())

def event():
    msg = json.loads(watcher.readline())
    assert msg['event'] == 'progress' and set(msg) == {'v', 'ok', 'event', 'progress'}, msg
    return msg['progress']

other, watcher = connect(), connect()
assert 'progress' not in send(other, 'watch', desktop=True, notifications=True)
assert cli('set', 'demo.1', 'Экспорт', 'busy', 'Подготовка')['changed']
initial = send(watcher, 'watch', progress=True)
assert initial['event'] == 'snapshot'
assert initial['progress'] == [dict(id='demo.1', title='Экспорт', detail='Подготовка', percent=None)]
assert not cli('update', 'demo.1', 'busy')['changed']
assert cli('update', 'demo.1', '0')['changed']
assert event() == [dict(id='demo.1', title='Экспорт', detail='Подготовка', percent=0)]
cli('update', 'demo.1', '36', 'Рендер')
assert event() == cli('list')['progress']
assert '36%' in subprocess.check_output([sys.argv[1], '--human', 'progress', 'list'], text=True)
assert not send(other, 'get').get('event')  # No progress frames on the default watch.
for bad in [dict(id=''), dict(id='x' * 65), dict(id='a b'), dict(title=''), dict(title='  '),
            dict(title='я'*121), dict(detail='x'*241), dict(detail='\x1b[1m'),
            dict(title='abc\u202e'), dict(title='a\nb'), dict(percent=-1), dict(percent=101),
            dict(percent=0.5), dict(percent=True), dict(command='exit'), dict(actions=['open'])]:
    data = dict(id='demo.1', title='Тест')
    data.update(bad)
    assert not send(other, 'progress_set', **data)['ok'], bad
assert cli('list')['progress'][0]['percent'] == 36
assert cli('update', 'demo.1', '101', ok=False)['error']['code'] == 'invalid_value'
cli('finish', 'demo.1', 'Экспорт завершён')
assert event() == [dict(id='demo.1', title='Экспорт', detail='Экспорт завершён', percent=100)]
assert event() == []  # The core wakes itself after five seconds, without a new command.
assert cli('finish', 'demo.1', ok=False)['error']['code'] == 'not_found'
assert not cli('remove', 'demo.1')['changed']
assert 'progress' not in send(other, 'get')
assert 'progress' not in send(other, 'watch')
assert send(other, 'notifications')['notifications'] == []
print('PROGRESS_IPC_PASS')
PY
"$bin" progress set archive "Архив проекта" 64 "Сжатие файлов" >/dev/null
cp -a ui "$HOME/"
cp tests/live-activities.qml "$HOME/ui/test.qml"
timeout 18 quickshell -p "$HOME/ui/test.qml" 2>&1 | tee "$HOME/ui.log"
grep -q LIVE_ACTIVITIES_PASS "$HOME/ui.log"
if grep -E 'ERROR|WARN scene|TypeError|Binding loop|ReferenceError|Unable to assign' "$HOME/ui.log"; then exit 1; fi
