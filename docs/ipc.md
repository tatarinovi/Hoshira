# IPC v1 и CLI

Список локальных и серверных команд доступен без работающего ядра через `sorae help`, `-h` или `--help`. Флаг `--json` после help возвращает массив commands с полями group, usage и description. Команда [rebuild](session.md#пересборка-ядра) выполняется локально, недоступна через IPC и при успехе возвращает pid и binary.

Транспорт — потоковый Unix-сокет `$XDG_RUNTIME_DIR/sorae.sock` с правами 0600. Доверенная граница — пользовательская сессия. Любой процесс с доступом к сокету может изменять настройки.

Один JSON-объект UTF-8 на строку, разделитель LF, до 65536 байт для запроса и до 8 МиБ при чтении ответа CLI, включая LF. Нельзя полагаться на границы системных вызовов. У каждого запроса есть `v` и `op`. Дополнительные поля запрещены. Клиенту следует отправлять по одной команде до получения ответа. Идентификаторов запросов нет.

| CLI | Запрос |
|---|---|
| `sorae doctor` | `{"v":1,"op":"doctor"}` |
| [`sorae performance`](performance.md) | `{"v":1,"op":"performance"}` |
| `sorae config get` | `{"v":1,"op":"get"}` |
| `sorae config set show_seconds true` | `{"v":1,"op":"set","key":"show_seconds","value":true}` |
| `sorae desktop get` | `{"v":1,"op":"desktop"}` |
| `sorae focus workspace 2` | `{"v":1,"op":"focus","kind":"workspace","id":"2"}` |
| `sorae focus window 42` | `{"v":1,"op":"focus","kind":"window","id":"42"}` |
| Подписка UI | `{"v":1,"op":"watch","desktop":true}` |
| Подписка только на настройки | `{"v":1,"op":"watch"}` |

`sorae core` запускает сервер в текущем процессе. Остальные команды пишут один объект в stdout, завершаются с кодом 0 при успехе и 1 при ошибке. Последний аргумент `set` — JSON. Строка `"true"` не проходит проверку boolean.

## Рабочий стол

`desktop get` возвращает `desktop` и `config`. При `watch` с флагом `desktop:true` поле `desktop` входит в начальный снимок. Каждое последующее событие `desktop` заменяет его целиком. Значение null означает отсутствие данных, в том числе при разрыве связи. Поле `desktop.keyboard` содержит полное название текущей раскладки Niri или null, если она неизвестна. Обычный watch не получает заголовков окон.

```json
{"v":1,"ok":true,"event":"desktop","desktop":{"active_casts":0,"keyboard":"English (US)","keyboard_layouts":["English (US)","Russian"],"keyboard_index":0,"overview":false,"workspaces":[{"id":"2","index":1,"name":null,"output":"DP-1","active":true,"focused":true}],"windows":[{"id":"42","workspace":"2","title":"Editor","app_id":"editor","focused":true}]}}
```

Поле `active_casts` содержит число активных потоков захвата экрана или окна по событиям Niri. Приостановленные потоки не учитываются. Поле `keyboard_layouts` содержит список раскладок, а `keyboard_index` — активный индекс с нуля. Команда `{"v":1,"op":"switch_layout","index":1}` выбирает вторую раскладку. Клиент ждёт подтверждения от Niri в событии desktop.

Поле `desktop.overview` отражает состояние обзора Niri. Обновляется по событию открытия или закрытия. ID передаются десятичными строками для точности u64 в JavaScript. У окна workspace, title и app_id могут быть null, у пространства name и output могут быть null. Успешный ответ focus содержит v и ok. Подтверждение фокуса берите из состояния рабочего стола. Событие может прийти до ответа.

## Настройки фона

`set` для `wallpapers` принимает объект из необязательного ключа `*` и максимум 16 имён выходов со значениями в виде абсолютных путей к локальным файлам. Пустой объект возвращает встроенный фон. `overview_blur` принимает целое число 0–64. Код ошибки проверки — `invalid_value`. События настроек не содержат данных окон.

## Подписка и изменение

После `watch` приходит снимок. Регистрация и запись снимка сериализованы с изменениями. При последующем `set` со значением true на том же соединении последовательность выглядит так

```jsonl
{"v":1,"ok":true,"event":"snapshot","ui_api":8,"config":{"version":12,"preferences":{"auto_width":false,"integrations":{"system":false,"frame":false,"kitty":false,"fastfetch":false,"starship":false,"btop":false,"fish":false,"bat":false,"zed":false,"strata":false,"cursor":"","cursor_size":0,"icons":"","logo":"sorae","opacity":90},"calendar":null,"clipboard_history":false,"lyrics_lrclib":false,"gallery_folder":"","theme":"dark","pinned_models":[],"pinned_sessions":[],"recent_models":[],"weather_city":"","widgets":{},"primary_output":"","cursor_motion_blur":true,"clock_12h":false,"date_format":"short","current_workspace_only":false,"record_launches":true,"hidden_tray":[],"hidden_indicators":[],"indicator_order":[],"notice_rules":{},"notice_sound":false,"retention_minutes":0,"quiet_schedule":false,"quiet_start":1320,"quiet_end":480,"auto_accent":false,"auto_tint":false,"accent":"#a8e6d2","tint":"#242d3b","text_size":14,"radius":12,"spacing":8,"motion":100,"hover_ms":400,"fox_tracking":true,"recent_first":false,"tray_all":false,"task_width":174,"banner_seconds":5,"rotation_folder":"","rotation_minutes":0},"fonts":{"ui":"Onest","heading":null,"numbers":"Inter","mono":null},"surface_opacity":62,"panel_style":"capsules","do_not_disturb":false,"wallpapers":{},"overview_blur":40,"layouts":{"*":{"top_left":["workspaces"],"top_center":["island"],"top_right":["tray","indicators"],"bottom_center":["tasks"],"bottom_right":["notifications"]}},"show_seconds":false}}
{"v":1,"ok":true,"event":"changed","config":{"version":12,"preferences":{"auto_width":false,"integrations":{"system":false,"frame":false,"kitty":false,"fastfetch":false,"starship":false,"btop":false,"fish":false,"bat":false,"zed":false,"strata":false,"cursor":"","cursor_size":0,"icons":"","logo":"sorae","opacity":90},"calendar":null,"clipboard_history":false,"lyrics_lrclib":false,"gallery_folder":"","theme":"dark","pinned_models":[],"pinned_sessions":[],"recent_models":[],"weather_city":"","widgets":{},"primary_output":"","cursor_motion_blur":true,"clock_12h":false,"date_format":"short","current_workspace_only":false,"record_launches":true,"hidden_tray":[],"hidden_indicators":[],"indicator_order":[],"notice_rules":{},"notice_sound":false,"retention_minutes":0,"quiet_schedule":false,"quiet_start":1320,"quiet_end":480,"auto_accent":false,"auto_tint":false,"accent":"#a8e6d2","tint":"#242d3b","text_size":14,"radius":12,"spacing":8,"motion":100,"hover_ms":400,"fox_tracking":true,"recent_first":false,"tray_all":false,"task_width":174,"banner_seconds":5,"rotation_folder":"","rotation_minutes":0},"fonts":{"ui":"Onest","heading":null,"numbers":"Inter","mono":null},"surface_opacity":62,"panel_style":"capsules","do_not_disturb":false,"wallpapers":{},"overview_blur":40,"layouts":{"*":{"top_left":["workspaces"],"top_center":["island"],"top_right":["tray","indicators"],"bottom_center":["tasks"],"bottom_right":["notifications"]}},"show_seconds":true}}
{"v":1,"ok":true,"changed":true,"config":{"version":12,"preferences":{"auto_width":false,"integrations":{"system":false,"frame":false,"kitty":false,"fastfetch":false,"starship":false,"btop":false,"fish":false,"bat":false,"zed":false,"strata":false,"cursor":"","cursor_size":0,"icons":"","logo":"sorae","opacity":90},"calendar":null,"clipboard_history":false,"lyrics_lrclib":false,"gallery_folder":"","theme":"dark","pinned_models":[],"pinned_sessions":[],"recent_models":[],"weather_city":"","widgets":{},"primary_output":"","cursor_motion_blur":true,"clock_12h":false,"date_format":"short","current_workspace_only":false,"record_launches":true,"hidden_tray":[],"hidden_indicators":[],"indicator_order":[],"notice_rules":{},"notice_sound":false,"retention_minutes":0,"quiet_schedule":false,"quiet_start":1320,"quiet_end":480,"auto_accent":false,"auto_tint":false,"accent":"#a8e6d2","tint":"#242d3b","text_size":14,"radius":12,"spacing":8,"motion":100,"hover_ms":400,"fox_tracking":true,"recent_first":false,"tray_all":false,"task_width":174,"banner_seconds":5,"rotation_folder":"","rotation_minutes":0},"fonts":{"ui":"Onest","heading":null,"numbers":"Inter","mono":null},"surface_opacity":62,"panel_style":"capsules","do_not_disturb":false,"wallpapers":{},"overview_blur":40,"layouts":{"*":{"top_left":["workspaces"],"top_center":["island"],"top_right":["tray","indicators"],"bottom_center":["tasks"],"bottom_right":["notifications"]}},"show_seconds":true}}
```

Другие подписчики получают только событие изменения. Повторная запись того же значения даёт `changed:false` без события и обращения к диску. `get` возвращает `v`, `ok` и `config`. `doctor` добавляет объект `core` с полями `pid`, `version`, `config_path`, `socket`, `watchers`, `niri` (есть данные композитора) и `startup` (created, loaded или recovered).

Поле `ui_api` в событии `snapshot` и `core.ui_api` в ответе doctor обозначает ревизию возможностей ядра для интерфейса. Текущая ревизия 6, отсутствие поля означает 0. Если ревизия ниже требуемой, интерфейс предлагает обновить ядро. CLI добавляет в doctor объект `compatibility` с полями `cli_api`, `core_api` и `matched`. Версия протокола остаётся 1.

После разрыва нужно подключиться снова и отправить `watch`. Истории событий нет. Если ответ на запись потерян, сначала прочитайте текущее значение. Одновременные изменения применяются в порядке обработки ядром.

## Ошибки

```json
{"v":1,"ok":false,"error":{"code":"invalid_value","message":"show_seconds requires a boolean"}}
```

Ветвитесь по `error.code`. Текст сообщения предназначен для диагностики.

| Код | Значение |
|---|---|
| usage, invalid_json | Неверные аргументы или синтаксис JSON |
| protocol, invalid_request | Версия, операция или структура не поддерживается |
| invalid_frame | Не получен LF в пределах лимита или слишком большой запрос |
| invalid_value, unknown_key | Не прошла проверка настройки |
| invalid_config, unsupported_version | Ошибка загрузки схемы |
| environment, locked | Проверить XDG и наличие другого ядра |
| unavailable, disconnected, busy | Нет соединения, потерян ответ или исчерпан лимит клиентов |
| niri | Нет NIRI_SOCKET, недоступен композитор или отклонено действие |
| io | Ошибка файловой системы или транспорта, включая тайм-аут |

При нарушении границ кадра или синтаксиса JSON сервер отправляет ошибку и закрывает соединение. При ошибке настройки подписка сохраняется.

## Лаунчер

| Запрос IPC | Действие |
|---|---|
| `{"v":1,"op":"catalog","reset":true,"apps":[{"id":"firefox","name":"Firefox","terms":"браузер"}]}` | Заменить каталог соединения. Следующие порции с reset=false дополняют его до 8192 записей. Сохраняется лимит 8192 байт на строку |
| `{"v":1,"op":"search","seq":1,"query":"ffx","recent":false}` | Ответ содержит seq, rows с индексами от нуля и history_available. Необязательный recent ограничивает выдачу недавними приложениями в порядке последнего запуска |
| `{"v":1,"op":"launched","app":"firefox"}` | Учесть вызов приложения один раз. Повтор запроса увеличивает счётчик |
| `{"v":1,"op":"history"}` | CLI `sorae launcher history` возвращает history.counts и history.recent (до 50 ID с повторами, новые первыми) |
| `{"v":1,"op":"clear_history"}` | CLI `sorae launcher clear` обнуляет оба поля |

При `watch` с `"launcher":true` после записи приходит событие `{"v":1,"ok":true,"event":"usage"}` без перечня приложений. Ошибка чтения повреждённой истории даёт invalid_history. Для поиска допускается несколько запросов в потоке, клиент присваивает им разные seq (u32).

## Панели, уведомления и яркость

`set` принимает целое `surface_opacity` от 0 до 100 (непрозрачность фона в процентах), строку `panel_style` (capsules или solid) и логическое `do_not_disturb`. Пример значения для CLI — `sorae config set panel_style '"solid"'`. Настройки входят в обычные snapshot и changed.

| Команда или запрос | Результат |
|---|---|
| `{"v":1,"op":"watch","notifications":true}` | В snapshot добавляются executable, notifications и unread. Последующие события notifications заменяют список и флаг целиком |
| `{"v":1,"op":"notify","key":"ui-1","app":"Demo","summary":"Title","body":"Text"}` | Добавить или заменить запись. Ключ от 1 до 128 байт. При `notice_icons: true` в snapshot можно отправить поле `icon` с именем значка темы до 256 байт. Пути и URL в истории не сохраняются. Хранятся последние 50, новые первыми |
| `{"v":1,"op":"read_notifications"}` | Сбросить общий флаг непрочитанных |
| `{"v":1,"op":"dismiss_notification","key":"ui-1"}` | Удалить запись и скорректировать счётчик, если она не прочитана. Повторный запрос безопасен |
| `{"v":1,"op":"dismiss_notifications","keys":["ui-1","ui-2"]}` | Удалить до 50 записей одним событием. Дубликаты и неизвестные ключи игнорируются. Пустой ключ или длина выше 128 байт отклоняют запрос целиком |
| `sorae notifications list` / `{"v":1,"op":"notifications"}` | Прочитать notifications и unread |
| `sorae notifications clear` / `{"v":1,"op":"clear_notifications"}` | Очистить историю и флаг. Живыми действиями управляет UI |
| `sorae brightness` | Локальный запрос вне сокета. Возвращает devices с id и level в процентах |
| `sorae brightness ID LEVEL` | Изменить уровень в диапазоне 1–100 для обнаруженного устройства, вернуть id и фактический level |

Поле received_ms хранит время получения по Unix в миллисекундах. Снимки и события с уведомлениями содержат число непрочитанных записей `unread_count` вместе с логическим `unread`. Замена непрочитанного уведомления не увеличивает счётчик. Открытие списка помечает записи прочитанными.

## Сеанс и оборудование

CLI добавляет к ответу doctor поле `environment` с окружением вызывающего процесса. `tools` отражает наличие файлов в PATH, `services` показывает владельцев D-Bus (true, false или null при ошибке проверки). `quickshell` и `managed_quickshell` описывают найденную и установленную для службы сборки, включая qt.runtime, qt.built и qt.compatible. При недоступном ядре CLI сохраняет ошибку и ненулевой код выхода, но добавляет диагностику. Формат ответа самого IPC не изменился.

Команды `start|stop|restart|status|logs [core|ui]` и `reload [ui]` работают локально с пользовательским systemd. Без аргумента выбираются обе службы, для reload только UI. Ответ содержит v, ok, action, units. В status дополнительно есть services с полями systemd в виде строк и connected для проверки связи с ядром. В logs поле lines содержит до 50 записей журнала. Ошибки вызова возвращают код session. Успех команды означает успешное завершение задания systemd. Готовность UI проверяется отдельно.

`brightness up` и `brightness down` используют фокус из desktop, меняют уровень на 5 процентных пунктов в диапазоне 1–100 и возвращают id, output и level. Для одновременных нажатий действует блокировка в XDG_RUNTIME_DIR. Явное указание ID работает и при остановленном ядре.

Через Quickshell IPC доступны `launcher current` (имя выхода или пустая строка), `launcher toggle`, `launcher screen NAME` и `media toggle|previous|next`. Медиадействие направляется выбранному плееру, если он его поддерживает.

## Оформление и размещение в схеме 12

Для fonts и layouts команда `set` заменяет объект целиком. Для `fonts` поле `ui` обязательно. Отсутствие или null у `numbers` и `heading` означает наследование. Для `fonts.mono` отсутствие или null выбирает системный моноширинный шрифт. Название занимает 1–128 байт UTF-8 без управляющих символов и внешних пробелов. Ядро отклоняет некорректные значения с `invalid_value`. Доступность гарнитуры проверяет интерфейс.

```json
{"v":1,"op":"set","key":"fonts","value":{"ui":"Onest","numbers":"Inter","mono":"JetBrains Mono"}}
```

Для `layouts` см. [формат карты](../README.md#размещение-на-мониторах) и [размещение индикаторов](#размещение-индикаторов). Старый формат принимается для совместимости. Подписчики получают списки модулей. Обновляйте UI вместе с ядром.

## Предпочтения

`sorae config set preferences '{"text_size":15,"fox_tracking":false}'` изменяет только переданные поля одним запросом. Пустой объект не меняет состояние. Неизвестные имена и значения вне диапазонов дают invalid_value. Значения по умолчанию приведены в snapshot.

| Поле | Допустимые значения |
|---|---|
| theme | `dark` по умолчанию или `light`. Не изменяет сохранённые значения accent и tint |
| lyrics_lrclib | По умолчанию false. Резервный поиск синхронного текста после Яндекса. При включённых титрах название трека, исполнитель и длительность могут передаваться LRCLIB |
| clipboard_history | Логическое значение, по умолчанию false. Автоматический запуск записи буфера, без сохранения содержимого на диск |
| calendar | null или пара `{"url":"https://example.org/dav/","user":"demo"}`. Полная замена одним запросом. [Пароль через Secret Service](calendar.md) |
| gallery_folder | Абсолютный путь к папке галереи. По умолчанию пустая строка. Выбор независим от rotation_folder |
| weather_city | Город до 160 байт UTF-8 без внешних пробелов и управляющих символов. Пустая строка отключает погодный сервис |
| widgets | Карта до 16 выходов по имени, до 16 карточек на выход и до 32 КиБ JSON на всю карту |
| primary_output | Имя основного выхода. Пустая строка или отсутствующий выход означает выбор по фокусу |
| integrations | Параметры синхронизации приложений, см. ниже. Поддерживается частичное обновление. |
| auto_width | Логический флаг автоматической ширины колонок Niri. По умолчанию выключен. |
| cursor_motion_blur | Логический флаг шлейфа курсора, по умолчанию true с ui_api 5. Применяется сразу. |
| clock_12h, current_workspace_only, record_launches, notice_sound, quiet_schedule | Логические флаги |
| date_format | short, numeric, weekday, iso |
| quiet_start, quiet_end | Разные минуты локальных суток от 0 до 1439. Конец исключён, переход через полночь допустим |
| retention_minutes | 0–10080. При нуле хранить до остановки ядра без переноса или вытеснения |
| hidden_tray | До 64 уникальных идентификаторов |
| indicator_order | Порядок значков в старых группах `indicators` и `status_icons`. Допустимы wifi, wired, offline, bluetooth, monitor, mic, sound, battery, bell без повторов. Пропущенные элементы идут в конце в штатном порядке. По умолчанию пустой массив. |
| hidden_indicators | Скрытые значки в старых группах без повторов. Допустимы keyboard, network, wifi, wired, offline, bluetooth, mic, monitor, sound, battery, bell. network скрывает сразу все состояния сети, сохраняя выбор отдельных значков. monitor отвечает за захват экрана. Старое значение hex принимается для совместимости и ни на что не влияет. По умолчанию пустой массив. |
| notice_rules | До 64 отправителей. Для каждого нужны логические banner, sound, history |
| accent, tint | Цвет #RRGGBB |
| auto_accent, auto_tint | Независимые флаги автоподбора. Запись собственного цвета отключает соответствующий флаг, если он не указан явно в том же запросе |
| text_size, radius, spacing | 12–17, 0–20, 6–12 px |
| motion | 0–200 % длительности |
| hover_ms, banner_seconds | 100–1500 мс, 2–20 с, по умолчанию 5 с |
| fox_tracking, recent_first, tray_all | Логическое значение |
| task_width | 90–260 px |
| rotation_folder, rotation_minutes | Абсолютный путь к папке, период 5–1440 минут. При отключении период 0, путь может быть пустым |

`sorae config set reset_appearance true` сбрасывает шрифты, прозрачность, цвета, размеры и время анимаций. Локальные команды settings, preset, effects и displays не проходят через сокет.

### Правила уведомлений и история запусков

`sorae config set preferences '{"notice_rules":{"Чат":{"banner":false,"sound":false,"history":true}}}'` заменяет всю карту правил. Имена отправителей, выхода и значков до 320 байт UTF-8 без управляющих символов. Сопоставление по имени отправителя чувствительно к регистру. Правило влияет на новые сообщения. Запрет истории не закрывает действующее уведомление. Ручная тишина и расписание подавляют баннеры и звук независимо друг от друга.

`sorae launcher forget ID` отправляет `{"v":1,"op":"forget_launch","app":"ID"}`. Удаляются счётчик и недавний запуск. Событие usage сообщает клиентам об изменении. При record_launches=false команда launched подтверждается без записи и без события. Прошлые запуски продолжают влиять на поиск до очистки.

## Рабочий стол и инструменты
n### Свойства виджетов

Порядок массива `preferences.widgets[имя выхода]` задаёт слои от заднего к переднему отдельно для визуализаторов и остальных карточек. Визуализаторы всегда позади карточек. Необязательный флаг `locked` по умолчанию выключен. Значение `true` фиксирует геометрию в редакторе и не ограничивает запись через IPC. Старые раскладки работают без миграции.

`set` с ключом preferences заменяет переданную карту widgets полностью. Прочитайте актуальное состояние перед изменением одного экрана. В примере показано значение preferences для одной заметки.

```json
{"widgets":{"DP-1":[{"kind":"note","x":500,"y":0,"width":280,"height":160,"opacity":70,"text":"Планы"}]}}
```

Допустимы clock, calendar (дата), weather, music, visualizer и note. Параметры visualizer описаны ниже. Только note допускает непустой text до 2048 байт. x и y — тысячные доли свободного хода по соответствующей оси после вычитания размеров виджета, от 0 до 1000. Ширина обычных карточек 180–720, высота 112–600 логических пикселей. Непрозрачность фона 0–100.

Только visualizer допускает размер до 16384 по каждой оси и следующие необязательные поля. `visualizer_style` принимает bars, split, dots, segments, wave, ribbon, curtain, line, frame, radial, orb, spiral, aura. Отсутствие поля означает wave для совместимости. Редактор создаёт curtain. Флаги `full_width`, `gradient` по умолчанию выключены, `idle_wave` включён. Целочисленные `gain` от 0 до 300, `smoothing` от 0 до 100 и `angle` от −180 до 180 имеют начальные значения 100, 50 и 0.

В `preferences` списки `pinned_models`, `pinned_sessions` и `recent_models` хранят уникальные идентификаторы OpenCode. До 64 закреплений каждого типа и 8 недавних моделей. Все три списка по умолчанию пусты. Обновляются частичным изменением preferences.

В схеме 12 только виджет clock принимает необязательные логические поля show_date, show_weekday и show_seconds. Без явного значения дата и день недели видны, секунды наследуются от глобального show_seconds. Изменение карточки не затрагивает глобальное значение.

```json
{"kind":"clock","x":500,"y":0,"width":260,"height":158,"opacity":70,"text":"","show_date":true,"show_weekday":false,"show_seconds":false}
```

Локальная команда `sorae wallpaper list PATH` возвращает объект `{"v":1,"ok":true,"files":[],"truncated":false}`. Путь абсолютный. Команда обходит подпапки, пропускает скрытые записи и символические ссылки внутри каталога. Пределы составляют 20 000 записей и 4096 картинок. Лента обоев отправляет одно изменение wallpapers с ключом `*`, заменяя индивидуальные пути.

Команды [desktop](desktop.md), [clipboard watch](clipboard.md) и [capture](capture.md) локальные. Байты буфера и видео не передаются подписчикам общего состояния.

Команды `sorae desktop screenshot` и `sorae desktop record` вызывают одноимённые методы цели desktop в Quickshell. Успешный ответ означает доставку команды. Сохранение асинхронно. Повторный record останавливает активную запись.


## Блокировка и вход

Локальная команда `sorae lock` вызывает метод `session lock` по IPC Quickshell. Ответ ok подтверждает отправку запроса. Подтверждение блокировки даёт композитор через secure. Метод разблокировки отсутствует.

`sorae login-sync PATH ACCENT TINT` публикует изображения [для темы SDDM](sddm.md) только в подготовленном каталоге. Цвета задаются как #RRGGBB, путь к картинке абсолютный. Поле published равно false, если каталог не создан.

### Размещение индикаторов

Команда `sorae rawline key` принимает одну строку из stdin. Она атомарно заменяет отдельный файл ключа с правами 0600. Ключ не передаётся по IPC, не включается в снимок настроек или ответ CLI. Проверка формата локальная, доступность API проверяется отдельно через rawlinectl.

Начиная с `ui_api` 4 поле `preferences.wireguard_uuid` хранит UUID выбранного профиля NetworkManager в формате 8-4-4-4-12 либо пустую строку. Ключи и содержимое профиля через IPC Sorae не передаются.

Начиная с `ui_api` 3 в `layouts` можно размещать значки по отдельности. Массив каждой зоны задаёт порядок слева направо. Отсутствие модуля во всех зонах выхода скрывает его на этом выходе. Каждый модуль можно указать один раз на выход.

- `keyboard` — раскладка, `control` — центр управления, `notifications` — уведомления Sorae, `tasks` — приложения.
- `wifi`, `wired`, `offline` — Wi-Fi, проводная сеть и отсутствие подключения.
- `bluetooth`, `monitor`, `mic`, `sound`, `battery` — Bluetooth, захват экрана, использование микрофона, звук и питание.
- `bell` — непрочитанные при внешнем сервере уведомлений. Может находиться в одной зоне с `notifications`, поскольку эти два значка работают в разных режимах.

В этом примере `layouts` уведомления расположены между звуком и центром управления.

```json
{"*":{"top_left":["workspaces"],"top_center":["island"],"top_right":["tray","keyboard","wifi","wired","offline","bluetooth","monitor","mic","battery","sound","notifications","control"],"bottom_center":["tasks"]}}
```

Старые профили сохраняют совместимость. Группа `status_icons` объединяет девять значков от `wifi` до `bell`, а `indicators` дополнительно включает `keyboard` и `control`. Группа и любой её участник на одном выходе вызывают `invalid_value`, даже если они в разных зонах. На разных выходах разрешены разные форматы.

Интерфейс учитывает `preferences.indicator_order` и `preferences.hidden_indicators` при раскрытии старых групп. На выходе с `status_icons` сохраняется и старое скрытие отдельной раскладки. После перехода выхода на индивидуальное размещение видимость и порядок задаёт только `layouts`.

## Интеграции

Начиная с ui_api 6, ядро хранит preferences.integrations, preferences.auto_width и fonts.mono. Версия конфигурации остаётся 12. Файлы без этих полей читаются с настройками по умолчанию. При возврате на более раннюю версию используйте сохранённую копию конфигурации, прежнее ядро отклоняет неизвестные поля.

```sh
sorae integrations list
sorae integrations preview kitty
sorae config set preferences '{"integrations":{"kitty":true,"fastfetch":true,"opacity":90,"logo":"sorae"}}'
sorae config set preferences '{"integrations":{"kitty":false}}'
sorae config set preferences '{"auto_width":true}'
```

С ui_api 7 добавлено поле `preferences.integrations.frame` для рамок Niri и Biri, по умолчанию выключено. [Условия применения и возврат исходных цветов](preset.md#рамки-из-палитры). В ui_api 8 добавлены независимые переключатели fish, bat, zed и strata. Все четыре по умолчанию выключены. Значение logo — sorae, system либо none. Непрозрачность opacity задаётся в процентах от 40 до 100. Пустые cursor и icons оставляют текущие темы. Размер cursor_size допускает 0 для сохранения исходного размера или 16–96 пикселей. Имена каталогов тем ограничены 128 байтами. Настройки меняются через ядро. Успех записи preferences ещё не подтверждает обновление внешних приложений.

Сервис IntegrationSync в запущенной оболочке ожидает 400 мс после смены оформления и вызывает Rust CLI. Команда `integrations list` возвращает installed, cursors, icons и сведения о портале. `integrations preview APP` проверяет план и возвращает files без изменения целевых файлов. `integrations sync` применяет включённые интеграции и восстанавливает отключённые. При ошибках поле issues содержит сообщения по идентификаторам приложений. UI передаёт дополнительным аргументом массив шести RGB-цветов в порядке accent, secondaryAccent, panel, text, muted, warning.

Синхронизация сериализована файловой блокировкой. Файлы заменяются атомарно по одному. В `$XDG_STATE_HOME/sorae/integrations/APP/files.json` сохраняются исходное, применённое и ожидающее записи содержимое. Каталог приватный, не прикладывайте его к отчётам об ошибках. При отключении созданные файлы удаляются, исходные восстанавливаются, журнал удаляется после успешного возврата. При ручном изменении управляемого файла операция прерывается для конкретного приложения. Сохраните собственные правки отдельно, верните согласованную версию, затем повторите синхронизацию. Для Niri изменения вне управляемых полей курсора и блока рамки переносятся. Символические ссылки в управляемых путях не поддерживаются.
