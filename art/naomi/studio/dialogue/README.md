# Мимика Наоми в 3D-студии

[dialogue.js](dialogue.js) переводит текст в последовательность движений губ и рассчитывает веса по [драйверам лица RC5](../../master/face/naomi_face.py). Студия может проигрывать примеры автономно. Для связи с [существующим диалогом](../../../../docs/naomi-chat.md) предусмотрен отдельный [мост Qt 6](NaomiChatBridge.qml). В активную оболочку он не включён. Модуль не выполняет запросов, не читает настройки с диска и не запускает провайдеров.

## Просмотр

Загрузите `dialogue.js` обычным тегом `script` или через `require("./dialogue.js")` в Node.js. Создайте по экземпляру на представление. Время передавайте в миллисекундах по одним часам.

```js
const face = NaomiDialogue.create();
face.say("Привет, как дела?", performance.now());

const frame = face.update({state:"listening", gazeX:.2, gazeZ:.1}, performance.now());
function applyFace(mesh, weights) {
    mesh.extras.targetNames.forEach((name, i) => {
        const value = NaomiDialogue.weight(mesh.name, name, frame.controls);
        if (value !== null) weights[i] = value;
    });
}
```

В цикле отрисовки вычисляйте кадр один раз для всех сеток. Состояния `idle`, `curious`, `sleepy`, `listening`, `thinking`, `speaking`, `pleased` и `music` задают выражения. Взгляд задаётся в диапазоне −1…1 по осям X и Z рига. Пока есть реплика, `frame.state` равен `speaking`, а `frame.speaking` остаётся истинным и на коротких паузах. Одно лишь состояние `speaking` не создаёт текст. `say` заменяет очередь, `append(delta, nowMs)` продлевает её, `cancel()` очищает сразу.

В `controls` хранятся 25 именованных значений рига. Смешивайте их до вызова `weight`. Для другого экспортёра переведите имена сеток и ключей в имена RC5 перед вызовом. Нулевой вес сбрасывает канал, а `null` оставляет его внешнему контроллеру. У `Skin.CrownToFeet` форма `JawOpen` учитывает виземы, у губ одноимённая форма отвечает за ручное раскрытие. Дополнительно двигать вершины костями `Jaw`, `Eye.L`, `Eye.R` не нужно.

Виземы A/I/E/U/O/M/F приблизительно подобраны по русским и латинским буквам. Длительности зависят от группы звуков и знаков препинания. Звуковая дорожка не создаётся. За вызов обрабатываются первые 32 768 кодовых единиц UTF-16, в очереди не более 8192 движений и пауз. Избыток пропускается. Очередь хранит только ключи, коэффициенты и время.

## Связь с NaomiChat

В изолированном QML-представлении импортируйте каталог и передайте действующий объект `NaomiChat` в `NaomiChatBridge { id: bridge; chat: core.naomiChat }`. В цикле отрисовки получайте кадр через `bridge.update({state:"idle"})`. Мост слушает изменения `busy`, `tail` и `live`, прекращает движение при ошибке, очистке или запрете реакций. Закрытие окна само по себе не отменяет ответ. Мост не вмешивается в генерацию.

Для обработчика уже разобранных событий [naomi_chat.py](../../../../ui/services/naomi_chat.py) можно использовать JS напрямую. Не подключайте оба способа к одному экземпляру. Пример с тестовыми данными повторяет структуру полей службы.

```js
const chat = {masked:false, quickBlocked:false, canReact:true, reaction:"Thinking",
    persona:{enabled:true, reactions:true, integration:"system"}};
const row = {id:2, role:"assistant", status:"pending"};
face.receive({event:"started", message:row}, chat, 0);
chat.reaction = "Responding";
face.receive({event:"delta", text:"Привет"}, chat, 200);
const frame = face.update({chat}, 250);
face.receive({event:"finished", message:{...row, status:"ok", text:"Привет!"}}, chat, 300);
```

В реальном обработчике передавайте текущие поля службы при каждом событии и кадре. Для ответа требуется `started` с ролью `assistant`. В конце добавляется только недостающий хвост успешного ответа с тем же идентификатором. При `cancelled`, `error` или `cleared` очередь сбрасывается. Повторная попытка открывает новый ответ. Вопросы пользователя, страницы истории и черновики не воспроизводятся.

Маскирование, запрет быстрого диалога при демонстрации, недоступность персонажа и отключение реакций сбрасывают поток. Без подтверждённых `masked:false`, `quickBlocked:false`, `canReact:true` и включённой системной интеграции с реакциями обработка закрыта. Если кадр передан без объекта чата во время ответа, воспроизведение прекращается. В автономном режиме для немедленной остановки доступно `update({masked:true}, nowMs)`. После снятия маски для нового ответа нужен новый `started`.

## Офлайн-проверки

Из корня проекта выполните

```sh
dir=art/naomi/studio/dialogue
node "$dir/test.cjs"
home=$(mktemp -d)
HOME="$home" XDG_CACHE_HOME="$home" XDG_RUNTIME_DIR="$home" QT_QPA_PLATFORM=offscreen \
    timeout 5 qml6 -apptype core "$dir/test.qml"
/usr/lib/qt6/bin/qmllint "$dir/NaomiChatBridge.qml" "$dir/test.qml"
```

Если студийный GLB собран, выполните также `node "$dir/test.cjs" art/naomi/studio/output/Studio.glb`. Проверка сверяет 198 ключей мимики и число активных весов в пяти контрольных позах с [отчётом Blender](../../master/review/controls.json). Тест Qt 6 использует локальную модель сигналов и порядок присваиваний [NaomiChat.qml](../../../../ui/services/NaomiChat.qml).
