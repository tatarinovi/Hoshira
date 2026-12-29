#!/usr/bin/env bash
# Synthetic assistant only. No account, external server, project or live UI.
set -euo pipefail
tmp=$(mktemp -d /tmp/hoshira-assistant.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME=$tmp/config
export XDG_CACHE_HOME=$tmp/cache XDG_STATE_HOME=$tmp/state XDG_DATA_HOME=$tmp/data
mkdir -m700 "$XDG_RUNTIME_DIR"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET SESSION_MANAGER QT_QPA_PLATFORMTHEME KDE_FULL_SESSION DBUS_SESSION_BUS_ADDRESS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
cp -a ui "$tmp/"
cp tests/assistant-ui.qml "$tmp/ui/test.qml"
cat > "$tmp/backend" <<'PY'
#!/usr/bin/env python3
import sys, json
if sys.argv[1:] == ['assistant-context','--paste']:
    print(json.dumps(dict(ok=True,image=dict(kind='image',name='Снимок',data='test'))))
    sys.exit(0)
if sys.argv[1:3] == ['assistant-context','/tmp']:
    items = [dict(kind='file',name='src/assistant.rs',description='Rust')]
    print(json.dumps(dict(ok=True,results=[x for x in items if sys.argv[3] in x['name']])))
    sys.exit(0)
if sys.argv[1:] == ['assistant-shell']:
    assert json.loads(input()) == dict(directory='/tmp', command='pwd')
    print(json.dumps(dict(ok=True,text='/tmp')))
    sys.exit(0)
assert sys.argv[1:] in (['assistant'],['assistant','resume'])
def send(event, **fields):
    print(json.dumps(dict(event=event, **fields)),flush=True)
def ready(id, directory=''):
    send('ready',id=id, directory=directory, history=True, canDelete=True,
         models=[dict(id='x',name='Model A'),dict(id='y',name='Model B'),
                 dict(id='x',name='Duplicate A')]+[dict(id=['openai','opencode','openrouter'][i%3]+'/'+str(i),name=('OpenAI / ' if i%3==0 else '')+'Other '+str(i)) for i in range(20)],
         model='x',
         modes=[dict(id='plan',name='Plan'),dict(id='build',name='Build')],mode='plan')
    send('commands',commands=[dict(name='review',description='Проверить изменения',hint='Область')])
if len(sys.argv)==3:
    assert json.loads(input()) == dict(command='load',id='second',directory='/tmp')
    for i in range(160):
        send('user',text='Test '+str(i))
        send('text',text='**Reply**')
    send('text',text='\n```rust\n'+'// line\n'*200+'```')
    ready('second','/tmp')
else:
    ready('first')
for line in sys.stdin:
    data=json.loads(line)
    op=data['command']
    if op=='prompt' and data['text']=='disconnect':
        sys.exit(1)
    if op=='new':
        ready('second',data['directory'])
    elif op in ['model','mode']:
        send('config',**{op:data['id']})
    elif op=='prompt' and data['text'].startswith('/review'):
        assert data['text']=='/review @src/assistant.rs '
        assert [x['kind'] for x in data['attachments']]==['file','image']
        send('text',text='Проверено')
        send('done',reason='end_turn')
    elif op=='prompt' and data['text'].startswith('**Покажи'):
        send('text',text='**Пример** на Rust\n\n- Условие\n- Возврат значения\n\n```rust\n')
        send('text',text='if count < 10 { return count; }\n// ' + 'x'*110)
        send('text',text='\n```\n\n<b>HTML</b> и !![рисунок](file:///hoshira-no-image.png)')
        send('done',reason='end_turn')
    elif op=='prompt':
        send('text',text='Нашёл причину в привязке к выходу. ')
        send('text',text='Можно сохранить раскладку при отключении экрана.')
        send('action',id='read',title='WidgetWindow.qml',status='pending')
        send('action',id='outputs',title='Список экранов',status='in_progress')
        send('action',id='read',title='WidgetWindow.qml',status='completed',detail='Прочитано 42 строки')
        send('action',id='outputs',title='Список экранов',status='completed',detail='Найдено 2 экрана')
        send('permission',id='ask',title='Изменить файл WidgetWindow.qml?',options=[dict(id='no',name='Отклонить',kind='reject_once'),dict(id='yes',name='Разрешить один раз',kind='allow_once')])
    elif op=='permission':
        assert data['option']=='no'
        send('done',reason='end_turn')
    elif op=='cancel':
        send('done',reason='cancelled')
    elif op=='history':
        send('history',sessions=[dict(id='old',title='Архив',directory='/tmp',updatedAt='2026-01-01T10:00:00Z'),
            dict(id='saved',title='Рабочий стол',directory='/tmp',updatedAt='2026-05-01T10:00:00Z')])
    elif op=='delete':
        assert data['id']=='old'
        send('deleted',id='old',current=False)
    elif op=='load':
        send('user',text='Пример')
        send('text',text='Ответ')
        ready('saved',data['directory'])
    else:
        raise AssertionError(op)
PY
chmod +x "$tmp/backend"
timeout 60 quickshell -p "$tmp/ui/test.qml" 2>&1 | tee "$tmp/log"
grep -q ASSISTANT_UI_PASS "$tmp/log"
! grep -E 'ERROR|WARN scene|TypeError|Binding loop|ReferenceError|Unable to assign' "$tmp/log"
