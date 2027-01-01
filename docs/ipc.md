# IPC v1 и CLI

[Форматы CLI и примеры для скриптов](cli.md). Список локальных и серверных команд доступен без работающего ядра через `hoshira help`, `-h` или `--help`. Флаг `--json` после help возвращает массив commands с полями group, usage и description. Команда [rebuild](session.md#пересборка-ядра) выполняется локально, недоступна через IPC и при успехе возвращает pid и binary.

Транспорт — потоковый Unix-сокет `$XDG_RUNTIME_DIR/hoshira.sock` с правами 0600. Доверенная граница — пользовательская сессия. Любой процесс с доступом к сокету может изменять настройки.

Один JSON-объект UTF-8 на строку, разделитель LF, до 65536 байт для запроса и до 8 МиБ при чтении обычного ответа CLI, включая LF. Для ответа `notifications` CLI допускает до 64 МиБ на архив и 1 КиБ на служебные поля. Нельзя полагаться на границы системных вызовов. У каждого запроса есть `v` и `op`. Дополнительные поля запрещены. Клиенту следует отправлять по одной команде до получения ответа. Идентификаторов запросов нет.

| CLI | Запрос |
|---|---|
| `hoshira doctor` | `{"v":1,"op":"doctor"}` |
| [`hoshira performance`](performance.md) | `{"v":1,"op":"performance"}` |
| `hoshira config get` | `{"v":1,"op":"get"}` |
| `hoshira config set show_seconds true` | `{"v":1,"op":"set","key":"show_seconds","value":true}` |
| `hoshira config set preferences '{"naomi_upper":"tank"}'` | `{"v":1,"op":"set","key":"preferences","value":{"naomi_upper":"tank"}}` |
| `hoshira config set preferences '{"naomi_outfit":"iris"}'` | `{"v":1,"op":"set","key":"preferences","value":{"naomi_outfit":"iris"}}` |
| `hoshira config set preferences '{"naomi_ears":false}'` | `{"v":1,"op":"set","key":"preferences","value":{"naomi_ears":false}}` |
| `hoshira config set preferences '{"naomi_headphones":true}'` | `{"v":1,"op":"set","key":"preferences","value":{"naomi_headphones":true}}` |
| `hoshira config set preferences '{"naomi_base":true}'` | `{"v":1,"op":"set","key":"preferences","value":{"naomi_base":true}}` |
| `hoshira desktop get` | `{"v":1,"op":"desktop"}` |
| `hoshira magnifier toggle` | `{"v":1,"op":"magnifier","action":"toggle"}` |
| `hoshira focus workspace 2` | `{"v":1,"op":"focus","kind":"workspace","id":"2"}` |
| `hoshira focus window 42` | `{"v":1,"op":"focus","kind":"window","id":"42"}` |
| Подписка UI | `{"v":1,"op":"watch","desktop":true}` |
| Подписка только на настройки | `{"v":1,"op":"watch"}` |

`hoshira core` запускает сервер в текущем процессе. Остальные команды пишут один объект в stdout, завершаются с кодом 0 при успехе и 1 при ошибке. Последний аргумент `set` — JSON. Строка `"true"` не проходит проверку boolean.

## Рабочий стол

`desktop get` возвращает `desktop` и `config`. При `watch` с флагом `desktop:true` поле `desktop` входит в начальный снимок. Каждое последующее событие `desktop` заменяет его целиком. Значение null означает отсутствие данных, в том числе при разрыве связи. Поле `desktop.keyboard` содержит полное название текущей раскладки или null, если она неизвестна. Обычный watch не получает заголовков окон.

```json
{"v":1,"ok":true,"event":"desktop","game_active":false,"game_sources":[],"game_returning":false,"desktop":{"active_casts":0,"cast_output":null,"casts_ready":true,"keyboard":"English (US)","keyboard_layouts":["English (US)","Russian"],"keyboard_index":0,"overview":false,"workspaces":[{"id":"2","index":1,"name":null,"output":"DP-1","active_window":"42","active":true,"focused":true}],"recent_windows":["42"],"windows":[{"id":"42","workspace":"2","title":"Editor","app_id":"editor","focused":true}]}}
```

Поле `active_casts` содержит число активных потоков захвата экрана или окна по событиям Niri. `casts_ready` становится истинным после первого списка CastsChanged в текущем соединении. После получения списка поле `cast_output` содержит строку из `target.Output.name` единственного активного потока, например `"DP-1"`. Во всех других случаях поле равно `null`. При активном захвате неизвестная цель, окно, отсутствие поля, недоступный монитор или потеря связи означают защиту всех выходов. При повторном подключении UI сохраняет действующую приватность до подтверждения состояния. Приостановленные потоки, потоки одного курсора `ExtImageCopyCaptureCursor` и одноразовые снимки Hoshira (freeze и shot-region) не учитываются. Одновременная запись и сторонние демонстрации учитываются как обычно. Поле `keyboard_layouts` содержит список раскладок, а `keyboard_index` — активный индекс с нуля. Команда `{"v":1,"op":"switch_layout","index":1}` выбирает вторую раскладку. Клиент ждёт подтверждения от Niri в событии desktop.

С UI API 18 `desktop.recent_windows` содержит строковые ID окон от последнего активного к более ранним. В Niri начальный порядок задаёт focus_timestamp, затем ядро учитывает фактические события фокуса. Потеря фокуса при открытии слоя не меняет порядок.

Поле `desktop.overview` отражает состояние обзора композитора. Обновляется по событию открытия или закрытия. ID передаются десятичными строками для точности u64 в JavaScript. У окна workspace, title и app_id могут быть null, у пространства name и output могут быть null. Успешный ответ focus содержит v и ok. Подтверждение фокуса берите из состояния рабочего стола. Событие может прийти до ответа.

### Umbriel и UI API 31

Ответ `desktop`, начальный `snapshot` и `doctor.core` содержат `compositor`. Значения — `niri` для Niri/Biri, `umbriel` для [Umbriel](umbriel.md), `none` без выбранного композитора. Выбор сохраняется при временной потере данных. В версии 31 IPC остаётся v1, схема настроек — 14.

- В Umbriel ядро ждёт начальные списки окон и пространств. Клавиатура необязательна. Десятичные ID выдаёт Core на срок жизни объекта в текущей подписке. После разрыва перечитывайте их из нового снимка. Для `focus` передавайте поле `id`, а не позицию, имя или `windows[].native_id`. Последнее хранит исходный идентификатор для помощника миниатюр. Порядок недавних окон начинается со сфокусированного и уточняется событиями.
- `desktop.perches` — карта выходов с видимой частью активного окна для Наоми. Координаты `x`, `y`, `width`, `height` логические относительно выхода, `fullscreen` — признак полноэкранного режима. Запись может отсутствовать.
- `{"v":1,"op":"switch_layout","index":1}` задаёт индекс от нуля. При `keyboard_can_set:false` в Umbriel доступен только переход к следующей раскладке по кругу. Отображайте результат по событию.
- `{"v":1,"op":"power_monitors","on":false}` запрашивает выключение питания всех экранов через Umbriel. Включение — `on:true`. Поле ответа `monitors_on` повторяет принятое значение либо равно `null` при ошибке. Это подтверждение команды. Фактическое состояние проверяется через `displays list` в `outputs[имя].powered`. Другие композиторы отвечают `unsupported`.
- `casts_ready:false` с `active_casts:0` в Umbriel означает отсутствие данных о трансляциях. Пока включена защита, UI постоянно скрывает выбранные категории на всех выходах, в том числе при переподключении.
- `displays list` возвращает карту `outputs` и схему `plan`. Изменения экранов, профили и KDL в Umbriel возвращают `unsupported`. С UI API 34 доступны снимки и запись экрана или области через Wayland. Захват отдельного окна возвращает `unsupported`. См. [контракт захвата](capture.md#umbriel).

## Настройки фона

`set` для `wallpapers` принимает объект из необязательного ключа `*` и максимум 16 имён выходов со значениями в виде абсолютных путей к локальным файлам. Пустой объект возвращает встроенный фон. `overview_blur` принимает целое число 0–64. Код ошибки проверки — `invalid_value`. События настроек не содержат данных окон.

## Подписка и изменение

После `watch` приходит снимок. Регистрация и запись снимка сериализованы с изменениями. При последующем `set` со значением true на том же соединении последовательность выглядит так

```jsonl
{"v":1,"ok":true,"event":"snapshot","ui_api":61,"revision":null,"capabilities":null,"compositor":"none","game_outputs":[],"game_active":false,"game_sources":[],"game_returning":false,"night_light":{"active":false,"applied":false,"override":false,"kelvin":6500,"backend":"","error":""},"magnifier":{"active":false,"options":null,"error":""},"config":{"ai_usage_minutes":5,"ai_usage_percent":true,"do_not_disturb":false,"fonts":{"heading":null,"mono":null,"numbers":"Inter","ui":"Onest"},"layouts":{"*":{"bottom_center":["tasks"],"bottom_right":["notifications"],"top_center":["island"],"top_left":["workspaces"],"top_right":["tray","keyboard","status_icons","ai_usage","control"]}},"overview_blur":40,"panel_style":"capsules","preferences":{"accent":"#a8e6d2","activity_tracking":false,"ai":{"base_url":"http://127.0.0.1:8080/v1","context":8192,"enabled":false,"max_tokens":1024,"model":"","provider":"openai","stream":true,"temperature":0.7,"thinking":"auto","timeout":120,"top_p":0.95,"use_key":false},"ai_chatgpt":true,"ai_openrouter":true,"ai_usage_enabled":true,"attachment_limit_mb":20,"auto_accent":false,"auto_tint":false,"auto_width":false,"banner_seconds":5,"calendar":null,"clipboard_history":false,"component_style":"classic","clock_12h":false,"current_workspace_only":false,"cursor_motion_blur":true,"dark_start":1170,"edge_attached":false,"date_format":"short","fox_tracking":true,"gallery_folder":"","game_apps":{},"game_mode":"off","game_pause_motion":true,"game_pause_notifications":true,"game_pause_sound":true,"game_pause_visualizers":true,"game_scope":"all","glass_material":"classic","hidden_indicators":[],"hidden_tray":[],"hover_ms":400,"idle_lock_minutes":0,"idle_screen_minutes":0,"idle_sleep_minutes":0,"indicator_order":[],"integrations":{"bat":false,"btop":false,"cursor":"","cursor_size":0,"fastfetch":false,"fish":false,"frame":false,"icons":"","kitty":false,"logo":"hoshira","opacity":90,"starship":false,"strata":false,"system":false,"zed":false},"island":{"compact_player":true,"cycle_seconds":5,"hidden":[],"meeting_minutes":10,"order":["date","weather","record","update","assistant","tasks","track"],"pause_seconds":30,"shelf_middle":true},"light_start":480,"lyrics_lrclib":false,"magnifier":{"crisp":false,"shape":"circle","size":280,"zoom":200},"mic_ducking":false,"motion":100,"naomi_3d":{"accent":"#d592e2","clips":false,"ears":false,"enabled":false,"headphones":false,"ornaments":true,"outfit":"eclipse"},"naomi_base":false,"naomi_chat":{"count":5,"enabled":false,"integration":"system","name":"Наоми","private":true,"prompt":"","reactions":true,"save":true,"user":"Вы"},"naomi_ears":true,"naomi_enabled":false,"naomi_fit_area":true,"naomi_headphones":false,"naomi_hidden_until":0,"naomi_hide_fullscreen":true,"naomi_outfit":"cargo","naomi_output":"","naomi_dock_left":false,"naomi_scale":100,"naomi_upper":"top","night_end":420,"night_filter":"warm","night_kelvin":4500,"night_mode":"off","night_start":1200,"night_transition":30,"notice_rules":{},"notice_sound":false,"opencode_activity":true,"opencode_model":"","osd":{"brightness":true,"duration_ms":950,"keyboard":true,"mic":true,"output":"","position":4,"sound":true},"pinned_models":[],"pinned_sessions":[],"primary_output":"","privacy":{"calendar":true,"clipboard":true,"enabled":true,"naomi":true,"notes":true,"notifications":true},"quiet_end":480,"quiet_schedule":false,"quiet_start":1320,"radius":12,"recent_first":false,"recent_models":[],"record_launches":true,"recording":{"format":"mkv","fps":30},"retention_minutes":0,"rotation_folder":"","rotation_minutes":0,"shot_color":"","shot_weight":3,"spacing":8,"switcher":{"current_workspace_only":false,"thumbnail_scale":100},"task_width":174,"text_size":14,"theme":"dark","theme_mode":"manual","tint":"#242d3b","tray_all":false,"update_aur":false,"update_interval_hours":0,"weather_city":"","widgets":{},"wireguard_uuid":""},"show_seconds":false,"surface_opacity":62,"version":14,"wallpapers":{}}}
{"v":1,"ok":true,"event":"changed","game_outputs":[],"game_active":false,"game_sources":[],"game_returning":false,"night_light":{"active":false,"applied":false,"override":false,"kelvin":6500,"backend":"","error":""},"config":{"ai_usage_minutes":5,"ai_usage_percent":true,"do_not_disturb":false,"fonts":{"heading":null,"mono":null,"numbers":"Inter","ui":"Onest"},"layouts":{"*":{"bottom_center":["tasks"],"bottom_right":["notifications"],"top_center":["island"],"top_left":["workspaces"],"top_right":["tray","keyboard","status_icons","ai_usage","control"]}},"overview_blur":40,"panel_style":"capsules","preferences":{"accent":"#a8e6d2","activity_tracking":false,"ai":{"base_url":"http://127.0.0.1:8080/v1","context":8192,"enabled":false,"max_tokens":1024,"model":"","provider":"openai","stream":true,"temperature":0.7,"thinking":"auto","timeout":120,"top_p":0.95,"use_key":false},"ai_chatgpt":true,"ai_openrouter":true,"ai_usage_enabled":true,"attachment_limit_mb":20,"auto_accent":false,"auto_tint":false,"auto_width":false,"banner_seconds":5,"calendar":null,"clipboard_history":false,"component_style":"classic","clock_12h":false,"current_workspace_only":false,"cursor_motion_blur":true,"dark_start":1170,"edge_attached":false,"date_format":"short","fox_tracking":true,"gallery_folder":"","game_apps":{},"game_mode":"off","game_pause_motion":true,"game_pause_notifications":true,"game_pause_sound":true,"game_pause_visualizers":true,"game_scope":"all","glass_material":"classic","hidden_indicators":[],"hidden_tray":[],"hover_ms":400,"idle_lock_minutes":0,"idle_screen_minutes":0,"idle_sleep_minutes":0,"indicator_order":[],"integrations":{"bat":false,"btop":false,"cursor":"","cursor_size":0,"fastfetch":false,"fish":false,"frame":false,"icons":"","kitty":false,"logo":"hoshira","opacity":90,"starship":false,"strata":false,"system":false,"zed":false},"island":{"compact_player":true,"cycle_seconds":5,"hidden":[],"meeting_minutes":10,"order":["date","weather","record","update","assistant","tasks","track"],"pause_seconds":30,"shelf_middle":true},"light_start":480,"lyrics_lrclib":false,"magnifier":{"crisp":false,"shape":"circle","size":280,"zoom":200},"mic_ducking":false,"motion":100,"naomi_3d":{"accent":"#d592e2","clips":false,"ears":false,"enabled":false,"headphones":false,"ornaments":true,"outfit":"eclipse"},"naomi_base":false,"naomi_chat":{"count":5,"enabled":false,"integration":"system","name":"Наоми","private":true,"prompt":"","reactions":true,"save":true,"user":"Вы"},"naomi_ears":true,"naomi_enabled":false,"naomi_fit_area":true,"naomi_headphones":false,"naomi_hidden_until":0,"naomi_hide_fullscreen":true,"naomi_outfit":"cargo","naomi_output":"","naomi_dock_left":false,"naomi_scale":100,"naomi_upper":"top","night_end":420,"night_filter":"warm","night_kelvin":4500,"night_mode":"off","night_start":1200,"night_transition":30,"notice_rules":{},"notice_sound":false,"opencode_activity":true,"opencode_model":"","osd":{"brightness":true,"duration_ms":950,"keyboard":true,"mic":true,"output":"","position":4,"sound":true},"pinned_models":[],"pinned_sessions":[],"primary_output":"","privacy":{"calendar":true,"clipboard":true,"enabled":true,"naomi":true,"notes":true,"notifications":true},"quiet_end":480,"quiet_schedule":false,"quiet_start":1320,"radius":12,"recent_first":false,"recent_models":[],"record_launches":true,"recording":{"format":"mkv","fps":30},"retention_minutes":0,"rotation_folder":"","rotation_minutes":0,"shot_color":"","shot_weight":3,"spacing":8,"switcher":{"current_workspace_only":false,"thumbnail_scale":100},"task_width":174,"text_size":14,"theme":"dark","theme_mode":"manual","tint":"#242d3b","tray_all":false,"update_aur":false,"update_interval_hours":0,"weather_city":"","widgets":{},"wireguard_uuid":""},"show_seconds":true,"surface_opacity":62,"version":14,"wallpapers":{}}}
{"v":1,"ok":true,"changed":true,"game_outputs":[],"game_active":false,"game_sources":[],"game_returning":false,"night_light":{"active":false,"applied":false,"override":false,"kelvin":6500,"backend":"","error":""},"magnifier":{"active":false,"options":null,"error":""},"config":{"ai_usage_minutes":5,"ai_usage_percent":true,"do_not_disturb":false,"fonts":{"heading":null,"mono":null,"numbers":"Inter","ui":"Onest"},"layouts":{"*":{"bottom_center":["tasks"],"bottom_right":["notifications"],"top_center":["island"],"top_left":["workspaces"],"top_right":["tray","keyboard","status_icons","ai_usage","control"]}},"overview_blur":40,"panel_style":"capsules","preferences":{"accent":"#a8e6d2","activity_tracking":false,"ai":{"base_url":"http://127.0.0.1:8080/v1","context":8192,"enabled":false,"max_tokens":1024,"model":"","provider":"openai","stream":true,"temperature":0.7,"thinking":"auto","timeout":120,"top_p":0.95,"use_key":false},"ai_chatgpt":true,"ai_openrouter":true,"ai_usage_enabled":true,"attachment_limit_mb":20,"auto_accent":false,"auto_tint":false,"auto_width":false,"banner_seconds":5,"calendar":null,"clipboard_history":false,"component_style":"classic","clock_12h":false,"current_workspace_only":false,"cursor_motion_blur":true,"dark_start":1170,"edge_attached":false,"date_format":"short","fox_tracking":true,"gallery_folder":"","game_apps":{},"game_mode":"off","game_pause_motion":true,"game_pause_notifications":true,"game_pause_sound":true,"game_pause_visualizers":true,"game_scope":"all","glass_material":"classic","hidden_indicators":[],"hidden_tray":[],"hover_ms":400,"idle_lock_minutes":0,"idle_screen_minutes":0,"idle_sleep_minutes":0,"indicator_order":[],"integrations":{"bat":false,"btop":false,"cursor":"","cursor_size":0,"fastfetch":false,"fish":false,"frame":false,"icons":"","kitty":false,"logo":"hoshira","opacity":90,"starship":false,"strata":false,"system":false,"zed":false},"island":{"compact_player":true,"cycle_seconds":5,"hidden":[],"meeting_minutes":10,"order":["date","weather","record","update","assistant","tasks","track"],"pause_seconds":30,"shelf_middle":true},"light_start":480,"lyrics_lrclib":false,"magnifier":{"crisp":false,"shape":"circle","size":280,"zoom":200},"mic_ducking":false,"motion":100,"naomi_3d":{"accent":"#d592e2","clips":false,"ears":false,"enabled":false,"headphones":false,"ornaments":true,"outfit":"eclipse"},"naomi_base":false,"naomi_chat":{"count":5,"enabled":false,"integration":"system","name":"Наоми","private":true,"prompt":"","reactions":true,"save":true,"user":"Вы"},"naomi_ears":true,"naomi_enabled":false,"naomi_fit_area":true,"naomi_headphones":false,"naomi_hidden_until":0,"naomi_hide_fullscreen":true,"naomi_outfit":"cargo","naomi_output":"","naomi_dock_left":false,"naomi_scale":100,"naomi_upper":"top","night_end":420,"night_filter":"warm","night_kelvin":4500,"night_mode":"off","night_start":1200,"night_transition":30,"notice_rules":{},"notice_sound":false,"opencode_activity":true,"opencode_model":"","osd":{"brightness":true,"duration_ms":950,"keyboard":true,"mic":true,"output":"","position":4,"sound":true},"pinned_models":[],"pinned_sessions":[],"primary_output":"","privacy":{"calendar":true,"clipboard":true,"enabled":true,"naomi":true,"notes":true,"notifications":true},"quiet_end":480,"quiet_schedule":false,"quiet_start":1320,"radius":12,"recent_first":false,"recent_models":[],"record_launches":true,"recording":{"format":"mkv","fps":30},"retention_minutes":0,"rotation_folder":"","rotation_minutes":0,"shot_color":"","shot_weight":3,"spacing":8,"switcher":{"current_workspace_only":false,"thumbnail_scale":100},"task_width":174,"text_size":14,"theme":"dark","theme_mode":"manual","tint":"#242d3b","tray_all":false,"update_aur":false,"update_interval_hours":0,"weather_city":"","widgets":{},"wireguard_uuid":""},"show_seconds":true,"surface_opacity":62,"version":14,"wallpapers":{}}}
```

Другие подписчики получают только событие изменения. Повторная запись того же значения даёт `changed:false` без события и обращения к диску. `get` возвращает `v`, `ok` и `config`. `doctor` добавляет объект `core` с полями `pid`, `version`, `config_path`, `socket`, `watchers`, `compositor`, `desktop_connected` (есть данные рабочего стола), `niri` (есть данные Niri/Biri) и `startup` (created, loaded или recovered).

Поле `ui_api` в событии `snapshot` и `core.ui_api` в ответе doctor обозначает ревизию возможностей ядра для интерфейса. Текущая ревизия 57, отсутствие поля означает 0. Если ревизии различаются, интерфейс предлагает обновить ядро. CLI добавляет в doctor объект `compatibility` с полями `cli_api`, `core_api`, `ui_api`, `cli_revision` и `matched`. Для установленного выпуска сверяются также коммит и версия API из QML. Версия протокола остаётся 1.

В ревизии 43 добавлены независимые параметры оформления `component_style`, `edge_attached` и материал `glow`.

В ревизии 42 редактор использует [общее полотно мониторов и разметку снимка окна](screenshots.md#контракт-редактора).

В ревизии 41 поле `preferences.naomi_3d.enabled` выбирает модель Наоми для рабочего стола.

В ревизии 40 акцент [гардероба Наоми 3D](#гардероб-наоми-3d) можно брать из обоев.

Ревизия 39 объединяет гардероб 3D, напоминания и прогресс операций. Две экспериментальные сборки с ревизией 38 имели разные наборы возможностей. Обновляйте ядро и интерфейс вместе.

В API 37 снимок и `doctor.core` передают `revision` (коммит выпуска, в разработке `null`) и `capabilities`. При подключении рабочего стола и после переподключения событие `desktop` обновляет `capabilities` с полями `biri_effects`, `window_previews` и `magnifier`. При потере связи значение сбрасывается в `null`. Отсутствие поля в последующих событиях сохраняет прошлое значение.

В ревизии 30 клиенты подключаются к `hoshira.sock`. В конфигурации v14 поле `preferences.integrations.logo` принимает `hoshira`, `system` или `none`. Источник обновлений оболочки — `sources.hoshira`, команды — `hoshira updates check hoshira` и `hoshira upgrade hoshira`. Для прежних имён команд, ключей и сокетов нет псевдонимов. См. [перенос профиля](migration.md).

При загрузке старых файлов ядро игнорирует поля `naomi_model`, `naomi_tracking`, `naomi_glance_seconds` и `naomi_accent` в `preferences`. Остальные параметры сохраняются. Устаревшие поля отсутствуют в снимках и новых записях на диске. Команда `set` отклоняет весь патч с любым из них и возвращает `invalid_value`.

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
| umbriel | Ошибка протокола Umbriel или действие отклонено |
| niri | Нет NIRI_SOCKET, недоступен композитор или отклонено действие |
| io | Ошибка файловой системы или транспорта, включая тайм-аут |

При нарушении границ кадра или синтаксиса JSON сервер отправляет ошибку и закрывает соединение. При ошибке настройки подписка сохраняется.

## Лаунчер

| Запрос IPC | Действие |
|---|---|
| `{"v":1,"op":"catalog","reset":true,"apps":[{"id":"firefox","name":"Firefox","terms":"браузер"}]}` | Заменить каталог соединения. Следующие порции с reset=false дополняют его до 8192 записей. Сохраняется лимит 8192 байт на строку |
| `{"v":1,"op":"search","seq":1,"query":"ffx","recent":false}` | Ответ содержит seq, rows с индексами от нуля и history_available. Необязательный recent ограничивает выдачу недавними приложениями в порядке последнего запуска |
| `{"v":1,"op":"launched","app":"firefox"}` | Учесть вызов приложения один раз. Повтор запроса увеличивает счётчик |
| `{"v":1,"op":"history"}` | CLI `hoshira launcher history` возвращает history.counts и history.recent (до 50 ID с повторами, новые первыми) |
| `{"v":1,"op":"clear_history"}` | CLI `hoshira launcher clear` обнуляет оба поля |

При `watch` с `"launcher":true` после записи приходит событие `{"v":1,"ok":true,"event":"usage"}` без перечня приложений. Ошибка чтения повреждённой истории даёт invalid_history. Для поиска допускается несколько запросов в потоке, клиент присваивает им разные seq (u32).

## Прогресс локальных задач

В UI API 39 доступны `progress_set`, `progress_finish`, `progress_remove` и `progress_list`.
Подписка `watch` с `"progress":true` добавляет список задач в снимок и присылает
событие `progress` при изменении списка. Протокол JSON остаётся версии 1.
См. [примеры команд и ограничения](live-activities.md).

## Панели, уведомления и яркость

`set` принимает целое `surface_opacity` от 0 до 100 (непрозрачность фона в процентах), строку `panel_style` (capsules или solid) и логическое `do_not_disturb`. Пример значения для CLI — `hoshira config set panel_style '"solid"'`. Настройки входят в обычные snapshot и changed.

| Команда или запрос | Результат |
|---|---|
| `{"v":1,"op":"watch","notifications":true}` | В snapshot добавляются executable, notifications и unread. Путь executable фиксируется при запуске ядра и сохраняется при атомарной замене CLI до перезапуска ядра. Последующие события notifications заменяют список и флаг целиком |
| `{"v":1,"op":"notify","key":"ui-1","app":"Demo","summary":"Title","body":"Text"}` | Добавить или заменить запись. Ключ от 1 до 128 байт. При `notice_icons: true` в snapshot можно отправить поле `icon` с именем значка темы до 256 байт. Пути и URL в истории не сохраняются. Число записей не ограничено, новые первыми |
| `{"v":1,"op":"read_notifications"}` | Сбросить общий флаг непрочитанных |
| `{"v":1,"op":"dismiss_notification","key":"ui-1"}` | Удалить запись и скорректировать счётчик, если она не прочитана. Повторный запрос безопасен |
| `{"v":1,"op":"dismiss_notifications","keys":["ui-1","ui-2"]}` | Удалить записи одним событием. Большие наборы ключей разбивайте на запросы до 65536 байт. Дубликаты и неизвестные ключи игнорируются. Пустой ключ или длина выше 128 байт отклоняют запрос целиком |
| `hoshira notifications list` / `{"v":1,"op":"notifications"}` | Прочитать notifications и unread |
| `hoshira notifications clear` / `{"v":1,"op":"clear_notifications"}` | Очистить историю и флаг. Живыми действиями управляет UI |
| `hoshira brightness` | Локальный запрос вне сокета. Возвращает devices с id и level в процентах |
| `hoshira brightness ID LEVEL` | Изменить уровень в диапазоне 1–100 для обнаруженного устройства по ID или имени выхода (например, DP-3), вернуть id и фактический level |

Поле received_ms хранит время получения по Unix в миллисекундах. Снимки и события с уведомлениями содержат число непрочитанных записей `unread_count` вместе с логическим `unread`. Замена непрочитанного уведомления не увеличивает счётчик. Открытие списка помечает записи прочитанными.

В UI API 39 уведомления можно откладывать командой `snooze_notification`, а тишину включать
до заданного срока через `quiet_notifications`. Снимки и события дополнительно содержат
`snoozed` и `notification_storage_error`. Отложенные записи не входят в счётчик.
За передачу напоминаний интерфейсу отвечает `take_notification_reminders`.
Снимок для управляемого перезапуска размером от 8 МиБ передаётся через закрытый сокет по частям. Сначала идут данные производительности, счётчик и число записей в каждой вкладке, затем по одному уведомлению на строку. Для небольших снимков сохраняется прежний формат одного кадра. См. [сроки, хранение и примеры JSON](notification-history.md).

### Ночной свет

UI API 35. Параметры входят в `preferences` схемы 14. Отсутствующие поля получают значения по умолчанию. Пример включения тёплого фильтра по вечерам

```sh
hoshira config set preferences '{"night_mode":"schedule","night_filter":"warm","night_kelvin":4500,"night_start":1200,"night_end":420,"night_transition":30}'
```

| Поле | Значение |
|---|---|
| `night_mode` | `off` по умолчанию, `on` или `schedule` |
| `night_filter` | `warm` по умолчанию или `mono` |
| `night_kelvin` | Целое 2500–6500 К, по умолчанию 4500. Сохраняется и в сером режиме |
| `night_start`, `night_end` | Разные целые числа от 0 до 1439 в минутах от местной полуночи. По умолчанию 1200 и 420. Конец интервала исключён |
| `night_transition` | Целое 0–60, по умолчанию 30. Длительность каждого перехода в минутах внутри тёплого интервала, максимум половина интервала |

`{"v":1,"op":"night_light","action":"toggle"}` переключает `on` и `off` через Store. В режиме `schedule` команда инвертирует действие расписания до следующей границы. Повторное нажатие, `{"v":1,"op":"night_light","action":"resume"}`, изменение времени или перезапуск Core отменяют временный выбор. Временное переключение не меняет файлы настроек.

В `get`, `snapshot`, `changed` и ответах на команды есть объект `night_light`. Подписчики `watch` с `desktop:true` получают также событие `night_light` при изменении состояния вне записи конфигурации. Применение асинхронное. Успех `set` подтверждает сохранение параметров. Поля состояния

- `active` — должен ли фильтр работать сейчас с учётом расписания и временного выбора `override`.
- `applied` — ядро успешно передало активный фильтр композитору. При выключении, ожидании или отказе значение false. `error` содержит сообщение об ошибке либо пустую строку.
- `kelvin` — текущая заданная температура с учётом плавного перехода, 6500 для серого или выключенного режима.
- `backend` — `gamma` для Wayland, `shader` для эффекта Umbriel, `ctm` для аппаратного переключателя Biri или пустая строка, если применение не подтверждено. Для Biri подтверждается только приём команды.

## Сеанс и оборудование

CLI добавляет к ответу doctor поле `environment` с окружением вызывающего процесса. `tools` отражает наличие файлов в PATH, `services` показывает владельцев D-Bus (true, false или null при ошибке проверки). `quickshell` и `managed_quickshell` описывают найденную и установленную для службы сборки, включая qt.runtime, qt.built и qt.compatible. При недоступном ядре CLI сохраняет ошибку и ненулевой код выхода, но добавляет диагностику. Формат ответа самого IPC не изменился.

`environment.screencast_portal` показывает, публикует ли уже запущенный портал интерфейс `org.freedesktop.portal.ScreenCast`. Значение `true` означает наличие интерфейса, `false` — портал ответил без него, `null` — проверить не удалось. Отдельно `environment.services["org.gnome.Mutter.ScreenCast"]` показывает наличие владельца службы захвата композитора. Проверка не создаёт поток и не проверяет передачу кадров.

Команды `start|stop|restart|status|logs [core|ui]` и `reload [ui]` работают локально с пользовательским systemd. Без аргумента выбираются обе службы, для reload только UI. Ответ содержит v, ok, action, units. В status дополнительно есть services с полями systemd в виде строк и connected для проверки связи с ядром. В logs поле lines содержит до 50 записей журнала. Ошибки вызова возвращают код session. Успех команды означает успешное завершение задания systemd. Готовность UI проверяется отдельно.

`brightness up` и `brightness down` используют фокус из desktop, меняют уровень на 5 процентных пунктов в диапазоне 1–100 и возвращают id, output и level. Для одновременных нажатий действует блокировка в XDG_RUNTIME_DIR. Явное указание ID работает и при остановленном ядре.

Через Quickshell IPC доступны `launcher current` (имя выхода или пустая строка), `launcher toggle`, `launcher screen NAME` и `media toggle|previous|next`. Медиадействие направляется выбранному плееру, если он его поддерживает.

## Оформление и размещение в схеме 14

Для fonts и layouts команда `set` заменяет объект целиком. Для `fonts` поле `ui` обязательно. Отсутствие или null у `numbers` и `heading` означает наследование. Для `fonts.mono` отсутствие или null выбирает системный моноширинный шрифт. Название занимает 1–128 байт UTF-8 без управляющих символов и внешних пробелов. Ядро отклоняет некорректные значения с `invalid_value`. Доступность гарнитуры проверяет интерфейс.

```json
{"v":1,"op":"set","key":"fonts","value":{"ui":"Onest","numbers":"Inter","mono":"JetBrains Mono"}}
```

Параметр `panel_mode` выбирает `dynamic` (по умолчанию) или `line`, независимо от `panel_style` и оформления. `line_layouts` хранит отдельную карту верхних зон `top_left`, `top_midleft`, `top_center`, `top_midright`, `top_right` по мониторам. В ней вместо `island` и `tasks` доступны `start`, `clock`, `weather`, `activities` и `player`. С UI API 46 стандартная раскладка Line при чтении получает погоду и Live Activities левее центра и плеер правее центра. Изменённые раскладки сохраняют порядок и видимость модулей. При явной записи прежней стандартной раскладки ядро сохраняет пустые массивы обеих промежуточных зон, чтобы выбор не сбросился после перезапуска. Положение нижнего дока приложений по-прежнему задаёт `layouts`. Избранное Пуска хранится в `preferences.line_favorites` (до 64 уникальных идентификаторов приложений).

Для `layouts` см. [формат карты](usage.md#размещение-на-мониторах) и [размещение индикаторов](#размещение-индикаторов). Старый формат принимается для совместимости. Подписчики получают списки модулей. Обновляйте UI вместе с ядром.

## Предпочтения

`hoshira config set preferences '{"text_size":15,"fox_tracking":false}'` изменяет только переданные поля одним запросом. Пустой объект не меняет состояние. Неизвестные имена и значения вне диапазонов дают invalid_value. Значения по умолчанию приведены в snapshot.

С ревизии 12 доступна фоновая установка обновлений из интерфейса и настройка разметки. Для разметки снимков команда `hoshira config set preferences '{"shot_weight":5,"shot_color":"#FF9150"}'` задаёт оба параметра. Команда `hoshira config set preferences '{"shot_color":""}'` возвращает системный акцент, сохраняя толщину. При чтении старых конфигураций отсутствующие поля получают значения по умолчанию.

| Поле | Допустимые значения |
|---|---|
| theme | `dark` по умолчанию или `light`. Не изменяет сохранённые значения accent и tint |
| lyrics_lrclib | По умолчанию false. Резервный поиск синхронного текста после Яндекса. При включённых титрах название трека, исполнитель и длительность могут передаваться LRCLIB |
| privacy | Независимые логические поля `enabled`, `notifications`, `clipboard`, `calendar`, `notes`, `naomi`. Все по умолчанию true. Например, `{"privacy":{"naomi":false}}` отключает только скрытие Наоми. Частичный патч сохраняет остальные поля. |
| clipboard_history | Логическое значение, по умолчанию false. Автоматический запуск записи буфера, без сохранения содержимого на диск |
| calendar | null или пара `{"url":"https://example.org/dav/","user":"demo"}`. Полная замена одним запросом. [Пароль через Secret Service](calendar.md) |
| gallery_folder | Абсолютный путь к папке галереи. По умолчанию пустая строка. Выбор независим от rotation_folder |
| weather_city | Город до 160 байт UTF-8 без внешних пробелов и управляющих символов. Пустая строка отключает погодный сервис |
| widgets | Карта до 16 выходов по имени, до 16 карточек на выход и до 32 КиБ JSON на всю карту |
| primary_output | Имя основного выхода. Пустая строка или отсутствующий выход означает выбор по фокусу |
| ai | С UI API 27 параметры OpenAI-compatible API. Частичный патч. По умолчанию `enabled=false`, `provider="openai"`, `base_url="http://127.0.0.1:8080/v1"`, `model=""` (до 320 байт), `use_key=false` (сам ключ запрещён), `timeout=120` с (1–900), `context=8192` (512–1048576), `max_tokens=1024` (от 1 до размера контекста минус один), `temperature=0.7` (0–2), `top_p=0.95` (0.01–1), `stream=true`, `thinking="auto"` (также `on/off` для enable_thinking и `low/medium/high` для reasoning_effort, сброс при смене адреса или модели) |
| naomi_3d | С UI API 39 отдельный [гардероб 3D](#гардероб-наоми-3d). Принимает частичный патч. Не меняет настройки Наоми 2.5D и оформления Hoshira |
| naomi_chat | Частичный патч. По умолчанию `enabled=false`, `integration="system"` (отвязать через `"none"`), `name="Наоми"`, `user="Вы"` (имена до 128 байт), `prompt=""` (стандартный, до 16384 байт), `count=5` (1–10), `save=true`, `reactions=true`, `private=true` |
| naomi_hidden_until | Срок скрытия в секундах Unix, 0 для показа, −1 до ручного возврата |
| naomi_fit_area | В новом профиле `true` задаёт базовый размер от рабочей области. При чтении старых настроек без этого поля сохраняется прежний расчёт |
| naomi_enabled | С UI API 16 показывать Наоми. По умолчанию `false` |
| naomi_output | Имя монитора до 320 байт UTF-8 без управляющих символов. По умолчанию пустая строка фиксирует монитор, активный при запуске Наоми. Смена фокуса не переносит персонажа |
| naomi_dock_left | С UI API 44 нижний угол Наоми. `true` — левый, `false` — правый (по умолчанию). После переноса интерфейс сохраняет угол и `naomi_output` одной командой. |
| naomi_scale | Масштаб Наоми в целых процентах от 60 до 150. По умолчанию 100 |
| naomi_base | С UI API 25 значение `true` включает базовый образ Наоми и скрывает одежду, обувь и аксессуары комплекта. Значение `false` (по умолчанию) возвращает выбранный комплект. Переключение сохраняет значения `naomi_outfit` и `naomi_upper`. Наушники настраиваются отдельно |
| naomi_outfit | С UI API 26 выбирает комплект Наоми. Допустимы строки `cargo` («Карго», по умолчанию) и `iris` («Ирис»). При смене комплекта сохраняется выбранный верх «Карго» |
| naomi_upper | С UI API 25 выбирает верх для комплекта «Карго». Допустимы строки `top` («Топ», по умолчанию) и `tank` («Майка») |
| naomi_ears | С UI API 28 показывает кошачьи ушки во всех комплектах и базовом образе. Логическое значение, по умолчанию `true`, в том числе при чтении старого профиля без этого поля. Независимо от `naomi_headphones` |
| naomi_headphones | С UI API 26 включает наушники при воспроизведении музыки в любом комплекте и базовом образе. По умолчанию `false`. Пауза, остановка или закрытие плеера запускают отсчёт 1,8 секунды до снятия. Возобновление музыки отменяет отсчёт. Состояние воспроизведения не записывается в настройки |
| naomi_hide_fullscreen | Скрывать Наоми при полноэкранном окне на её мониторе. По умолчанию `true` |
| integrations | Параметры синхронизации приложений, см. ниже. Поддерживается частичное обновление. |
| game_mode | off, auto или on. По умолчанию off |
| shot_weight | Толщина линии разметки снимков. Целое число 3, 5 или 8, по умолчанию 3 |
| shot_color | Цвет разметки снимков в формате `#RRGGBB`. Пустая строка использует текущий системный акцент и служит значением по умолчанию |
| recording | С UI API 29 задаёт [формат и частоту записи](capture.md). По умолчанию `{"format":"mkv","fps":30}`. Поле `format` принимает `mkv`, `mp4` или `webm`, поле `fps` — целое число 24, 30 или 60. При частичном изменении второе поле сохраняется. |
| attachment_limit_mb | Целое от 1 до 2000 МБ, по умолчанию 20. Применяется только при создании сжатой копии |
| game_scope | all для всех экранов, game для экранов с играми в автоматическом режиме |
| game_pause_sound | Приостанавливать звук обычных уведомлений во время игры. Действует глобально |
| theme_mode | manual, schedule или wallpaper. Вручную используется theme |
| component_style | С UI API 43 стиль компонентов. Значения `classic` (по умолчанию) и `expressive`. |
| edge_attached | С UI API 43 примыкание к краям экрана, по умолчанию `false`. Не меняет внутренний интервал и расположение модулей. |
| glass_material | С UI API 33 материал стекла для всех экранов. Допустимы `classic` (по умолчанию и при отсутствии поля), `frost`, `lens`, `prism`, `glow` (с UI API 43), `liquid-glass` (с UI API 60, только Umbriel, на других композиторах сохраняется выбор и отображается `classic`). Неизвестное значение отклоняет весь патч с `invalid_value`. |
| light_start, dark_start | Минуты от начала суток, от 0 до 1439. Значения различаются. По умолчанию 480 и 1170 |
| game_apps | До 64 нормализованных app_id со значениями auto, always или never |
| game_pause_notifications, game_pause_motion, game_pause_visualizers | Независимые флаги игрового режима. По умолчанию true |
| auto_width | Логический флаг автоматической ширины колонок Niri. По умолчанию выключен. |
| cursor_motion_blur | Логический флаг шлейфа курсора, по умолчанию true с ui_api 5. Применяется сразу. |
| switcher | Параметры Alt+Tab с частичным обновлением. По умолчанию `{"thumbnail_scale":100,"current_workspace_only":false}`. Допустимый масштаб — 75, 100 или 125 %. Фильтр независим от `preferences.current_workspace_only` на панели. |
| magnifier | С UI API 17 настройки лупы. По умолчанию `{"zoom":200,"size":280,"shape":"circle","crisp":false}`. При частичной записи остальные поля сохраняются. |
| clock_12h, current_workspace_only, record_launches, notice_sound, quiet_schedule | Логические флаги |
| date_format | short, numeric, weekday, iso |
| quiet_start, quiet_end | Разные минуты локальных суток от 0 до 1439. Конец исключён, переход через полночь допустим |
| retention_minutes | 0–10080. При нуле хранить до остановки ядра без переноса или вытеснения |
| hidden_tray | До 64 уникальных идентификаторов |
| opencode_model | С UI API 15 идентификатор модели для новых сеансов OpenCode, до 320 байт, без управляющих символов и крайних пробелов. Пустая строка оставляет выбор OpenCode. |
| island | Параметры острова. Частичный патч сохраняет остальные поля. Подробности ниже. |
| opencode_activity | С UI API 15 показывать генерацию в острове, по умолчанию включено. Запросы подтверждения остаются видны. |
| ai_usage_enabled, ai_chatgpt, ai_openrouter | С UI API 14 общий выключатель модуля и независимые флаги провайдеров. По умолчанию все включены. Отключение сохраняет раскладку и ключ. |
| indicator_order | Порядок значков в старых группах `indicators` и `status_icons`. Допустимы wifi, wired, offline, bluetooth, monitor, mic, sound, battery, bell без повторов. Пропущенные элементы идут в конце в штатном порядке. По умолчанию пустой массив. |
| hidden_indicators | Скрытые значки в старых группах без повторов. Допустимы keyboard, network, wifi, wired, offline, bluetooth, mic, monitor, sound, battery, bell. network скрывает сразу все состояния сети, сохраняя выбор отдельных значков. monitor отвечает за захват экрана. Старое значение hex принимается для совместимости и ни на что не влияет. По умолчанию пустой массив. |
| notice_rules | До 64 отправителей. Обязательны banner, sound, history. Необязательное progress разрешает прогресс в острове, по умолчанию true |
| accent, tint | Цвет #RRGGBB |
| auto_accent, auto_tint | Независимые флаги автоподбора. Запись собственного цвета отключает соответствующий флаг, если он не указан явно в том же запросе |
| text_size, radius, spacing | 12–17, 0–20, 6–12 px |
| motion | 0–200 % длительности |
| osd | Объект с частичным обновлением. `keyboard`, `sound`, `mic`, `brightness` по умолчанию true. `output` — имя монитора или пустая строка для автоматического выбора. `position` — индекс ячейки 0–8 по строкам слева направо, по умолчанию 4. `duration_ms` — 300–3000 мс, по умолчанию 950 |
| hover_ms, banner_seconds | 100–1500 мс, 2–20 с, по умолчанию 5 с |
| fox_tracking, recent_first, tray_all | Логическое значение |
| task_width | 90–260 px |
| rotation_folder, rotation_minutes | Абсолютный путь к папке, период 5–1440 минут. При отключении период 0, путь может быть пустым |

`hoshira config set reset_appearance true` сбрасывает шрифты, прозрачность, материал стекла, цвета, тему и размеры. Локальные команды settings, preset, effects и displays не проходят через сокет.

### Гардероб Наоми 3D

Команда `hoshira config set preferences '{"naomi_3d":{"outfit":"auto","clips":true}}'` сохраняет расписание и включает заколки. Остальные поля остаются без изменений. Старые профили v14 без `naomi_3d` получают при чтении значения по умолчанию. Если в сохранённом гардеробе нет поля `enabled`, ядро подставляет `false`, сохраняя выбранные одежду и акцент.

Команда `hoshira config set preferences '{"naomi_3d":{"enabled":true}}'` выбирает 3D. Общий переключатель `naomi_enabled` по-прежнему управляет видимостью Наоми. Если ресурсы 3D недоступны, оболочка показывает модель 2,5D и сохраняет выбор 3D в профиле.

| Поле | По умолчанию | Значения |
|---|---|---|
| `enabled` | `false` | С UI API 41 логическое значение `true` выбирает модель 3D, `false` — 2,5D |
| `outfit` | `eclipse` | `eclipse`, `nova`, `lunaria`, `afterglow` или `auto`. Только при явном выборе `auto` предусмотрен Afterglow с 22:00 до 07:00 по местному времени и Eclipse в остальное время. Ядро хранит сам режим |
| `accent` | `#d592e2` | Сирень `#d592e2`, роза `#ffa6b9`, мята `#97ded1`, небо `#92bfff`, мёд `#ffd68d` или `wallpaper` для выбора цвета из обоев с UI API 40 |
| `ears`, `clips`, `headphones` | `false` | Независимые логические флаги ушек, заколок и наушников |
| `ornaments` | `true` | Логический флаг украшений костюма |

Команда `hoshira config set preferences '{"naomi_3d":{"accent":"wallpaper"}}'` сохраняет режим «Из обоев». Интерфейс определяет цвет по обоям. В профиле остаётся `wallpaper` даже при смене обоев. Общие настройки `accent` и `auto_accent` независимы от этого режима.

Бельё входит в каждый комплект. Eclipse и Nova не содержат шорт. Полей для изменения этих свойств нет. При неизвестном поле или недопустимом значении ядро отклоняет весь запрос с кодом `invalid_value`.

### Остров

Объект `preferences.island` добавляется в старые профили со стандартными значениями при чтении. Изменения передаются через обычную команду `set` для `preferences`. Например, `hoshira config set preferences '{"island":{"cycle_seconds":8,"hidden":["tasks"]}}'` меняет интервал и заменяет только список скрытых источников.

| Поле | По умолчанию | Допустимые значения |
|---|---|---|
| order | `["date","weather","record","update","assistant","tasks","track"]` | Любая перестановка этих семи источников без повторов |
| hidden | `[]` | Уникальные элементы из order кроме assistant. Для генерации действует preferences.opencode_activity |
| cycle_seconds | 5 | 2–30 |
| compact_player | true | Уменьшать плеер на паузе |
| pause_seconds | 30 | 5–120 |
| meeting_minutes | 10 | 1–60 или 0 для отключения карточки |
| shelf_middle | true | Открывать полку средней кнопкой мыши |

### Лупа

Если в старом профиле нет `preferences.magnifier`, ядро подставляет значения по умолчанию. Команда `hoshira config set preferences '{"magnifier":{"zoom":300}}'` меняет только увеличение. Подписчики получают полный объект в `config.preferences.magnifier`.

- `zoom` задаёт увеличение в процентах. Допустимы 150, 200, 300, 400, 600, 800 и 1200.
- `size` задаёт диаметр круга или сторону квадрата в пикселях от 120 до 900 включительно с шагом 20.
- `shape` принимает `circle` или `square`.
- `crisp` включает отображение чётких пикселей без сглаживания при значении `true`.

С UI API 36 команда `hoshira magnifier ACTION` управляет [лупой Umbriel](umbriel.md#лупа) в текущем сеансе. В других сеансах Core отвечает `unsupported`. Обработчик `hoshira-magnifier` для Biri по-прежнему работает отдельно.

| `action` | Действие |
|---|---|
| `toggle`, `on`, `off` | Переключить, открыть или закрыть лупу |
| `tap` | Переключить после двух вызовов с интервалом до 350 мс |
| `zoom-in`, `zoom-out` | Следующая или предыдущая ступень увеличения |
| `grow`, `shrink` | Увеличить или уменьшить размер на 20 логических пикселей |

При открытии ядро берёт `config.preferences.magnifier`. Команды увеличения и размера действуют до закрытия, при выключенной лупе ничего не меняют. Успешный ответ, `get` и `snapshot` содержат верхнеуровневый объект `magnifier` с подтверждённым состоянием. Подписчики `watch` с `desktop:true` получают изменения и ошибки применения в событии `magnifier`. Поле `options` содержит действующие параметры или `null`, поле `error` — сообщение об ошибке или пустую строку. Пример после открытия

```json
{"v":1,"ok":true,"event":"magnifier","magnifier":{"active":true,"options":{"zoom":200,"size":280,"shape":"circle","crisp":false},"error":""}}
```

### Правила уведомлений и история запусков

`hoshira config set preferences '{"notice_rules":{"Чат":{"banner":false,"sound":false,"history":true}}}'` заменяет всю карту правил. Имена отправителей, выхода и значков до 320 байт UTF-8 без управляющих символов. Сопоставление по имени отправителя чувствительно к регистру. Запрет истории удаляет прежние записи и напоминания этого отправителя. Действующее уведомление остаётся открытым. Ручная тишина, временная тишина и расписание независимо подавляют баннеры и звук.

`hoshira launcher forget ID` отправляет `{"v":1,"op":"forget_launch","app":"ID"}`. Удаляются счётчик и недавний запуск. Событие usage сообщает клиентам об изменении. При record_launches=false команда launched подтверждается без записи и без события. Прошлые запуски продолжают влиять на поиск до очистки.

## Рабочий стол и инструменты
### Свойства виджетов

В UI API 47 необязательное логическое поле `hidden` скрывает слой без удаления. Отсутствие поля соответствует `false`. При сохранении учитываются также скрытые карточки и лимиты числа слоёв.

Порядок массива `preferences.widgets[имя выхода]` задаёт слои от заднего к переднему. В API 54 поле `behind_object` помещает виджет за передним планом обоев (true) или перед ним (false). Без поля часы остаются за объектом, остальные виджеты перед ним. Для совместимости визуализаторы без этого поля размещаются под обычными карточками своей группы. Ручное изменение порядка сохраняет их явное положение. Когда маски нет, положение относительно объекта игнорируется, но сохраняется. Необязательный флаг `locked` по умолчанию выключен. Значение `true` фиксирует геометрию в редакторе и не ограничивает запись через IPC. Старые раскладки работают без миграции.

`set` с ключом preferences заменяет переданную карту widgets полностью. Прочитайте актуальное состояние перед изменением одного экрана. В примере показано значение preferences для одной заметки.

```json
{"widgets":{"DP-1":[{"kind":"note","x":500,"y":0,"width":280,"height":160,"opacity":70,"text":"Планы"}]}}
```

Допустимы clock, calendar (дата), weather, music, scene, visualizer, note, graph, network, bluetooth и phone. Параметры visualizer описаны ниже. Только note допускает непустой text до 2048 байт. x и y — тысячные доли свободного хода по соответствующей оси после вычитания размеров виджета, от 0 до 1000. Ширина обычных карточек 180–720, высота 112–600 логических пикселей. Непрозрачность фона 0–100.

Для visualizer и scene допустимы размеры до 16384 по каждой оси и следующие параметры спектра. `visualizer_style` принимает bars, pixel, split, dots, segments, wave, ribbon, curtain, line, frame, radial, orb, spiral, aura, flame, fall, ring, stars, city, rain. Отсутствие поля означает wave для совместимости. Редактор создаёт curtain. Флаги `full_width` (только visualizer), `gradient` по умолчанию выключены, `idle_wave` включён. Целочисленные `gain` от 0 до 300, `smoothing` от 0 до 100 и `angle` от −180 до 180 имеют начальные значения 100, 50 и 0.

В `preferences` списки `pinned_models`, `pinned_sessions` и `recent_models` хранят уникальные идентификаторы OpenCode. До 64 закреплений каждого типа и 8 недавних моделей. Все три списка по умолчанию пусты. Обновляются частичным изменением preferences.

С UI API 48 поле `face` меняет вид карточки. Для `clock` допустимы `analog`, `stack`, `arc`, для `calendar` только `month`. При отсутствии поля действует исходный вид. Параметр не применим к другим типам.

В схеме 14 только виджет clock принимает необязательные логические поля show_date, show_weekday и show_seconds. Без явного значения дата и день недели видны, секунды наследуются от глобального show_seconds. Изменение карточки не затрагивает глобальное значение.

```json
{"kind":"clock","x":500,"y":0,"width":260,"height":158,"opacity":70,"text":"","show_date":true,"show_weekday":false,"show_seconds":false}
```

Локальная команда `hoshira wallpaper list PATH` возвращает объект `{"v":1,"ok":true,"files":[],"truncated":false}`. Путь абсолютный. Команда обходит подпапки, пропускает скрытые записи и символические ссылки внутри каталога. Пределы составляют 20 000 записей и 4096 картинок. Лента обоев отправляет одно изменение wallpapers с ключом `*`, заменяя индивидуальные пути.

Команды [desktop](desktop.md), [clipboard watch](clipboard.md) и [capture](capture.md) локальные. Байты буфера и видео не передаются подписчикам общего состояния.

Команды `hoshira desktop screenshot` и `hoshira desktop record` вызывают одноимённые методы цели desktop в Quickshell. Успешный ответ означает доставку команды. Сохранение асинхронно. Повторный record останавливает активную запись.


## Блокировка и вход

Локальная команда `hoshira lock` вызывает метод `session lock` по IPC Quickshell. Ответ ok подтверждает отправку запроса. Подтверждение блокировки даёт композитор через secure. Метод разблокировки отсутствует.

`hoshira login-sync PATH ACCENT TINT` публикует изображения [для темы SDDM](sddm.md) только в подготовленном каталоге. Цвета задаются как #RRGGBB, путь к картинке абсолютный. Поле published равно false, если каталог не создан.

### Размещение индикаторов

Команда `hoshira rawline key` принимает одну строку из stdin. Она атомарно заменяет отдельный файл ключа с правами 0600. Ключ не передаётся по IPC, не включается в снимок настроек или ответ CLI. Проверка формата локальная, доступность API проверяется отдельно через rawlinectl.

Начиная с `ui_api` 4 поле `preferences.wireguard_uuid` хранит UUID выбранного профиля NetworkManager в формате 8-4-4-4-12 либо пустую строку. Ключи и содержимое профиля через IPC Hoshira не передаются.

Начиная с `ui_api` 3 в `layouts` можно размещать значки по отдельности. Массив каждой зоны задаёт порядок слева направо. Отсутствие модуля во всех зонах выхода скрывает его на этом выходе. Каждый модуль можно указать один раз на выход.

- `ai_usage` — [лимиты Codex и расходы OpenRouter](usage.md#лимиты-ии), начиная с `ui_api` 13. Команда `{"v":1,"op":"set","key":"ai_usage_percent","value":false}` скрывает процент на всех экранах. По умолчанию он включён. Для `ai_usage_minutes` допустимы 1, 5, 15, 30 и 60 минут либо 0 для ручного режима. По умолчанию 5. В схемах 1–12 при чтении перед `control` добавляется `ai_usage`, для чего старая группа `indicators` раскрывается в `keyboard`, `status_icons`, `ai_usage`, `control`. Выходы без центра управления остаются без нового значка. В схеме 14 скрытый модуль не возвращается.
- `keyboard` — раскладка, `control` — центр управления, `notifications` — уведомления Hoshira, `tasks` — приложения.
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

Начиная с ui_api 6, ядро хранит preferences.integrations, preferences.auto_width и fonts.mono. В ревизии 6 использовалась схема 12. Файлы без этих полей читаются с настройками по умолчанию. При возврате на более раннюю версию используйте сохранённую копию конфигурации, прежнее ядро отклоняет неизвестные поля.

```sh
hoshira integrations list
hoshira integrations preview kitty
hoshira config set preferences '{"integrations":{"kitty":true,"fastfetch":true,"opacity":90,"logo":"hoshira"}}'
hoshira config set preferences '{"integrations":{"kitty":false}}'
hoshira config set preferences '{"auto_width":true}'
```

С ui_api 7 добавлено поле `preferences.integrations.frame` для рамок Niri и Biri, по умолчанию выключено. [Условия применения и возврат исходных цветов](preset.md#рамки-из-палитры). В ui_api 8 добавлены независимые переключатели fish, bat, zed и strata. Все четыре по умолчанию выключены. Значение logo — hoshira, system либо none. Непрозрачность opacity задаётся в процентах от 40 до 100. Пустые cursor и icons оставляют текущие темы. Размер cursor_size допускает 0 для сохранения исходного размера или 16–96 пикселей. Имена каталогов тем ограничены 128 байтами. Настройки меняются через ядро. Успех записи preferences ещё не подтверждает обновление внешних приложений.

Сервис IntegrationSync в запущенной оболочке ожидает 400 мс после смены оформления и вызывает Rust CLI. Команда `integrations list` возвращает installed, cursors, icons и сведения о портале. `integrations preview APP` проверяет план и возвращает files без изменения целевых файлов. `integrations sync` применяет включённые интеграции и восстанавливает отключённые. При ошибках поле issues содержит сообщения по идентификаторам приложений. UI передаёт дополнительным аргументом массив шести RGB-цветов в порядке accent, secondaryAccent, panel, text, muted, warning.

Синхронизация сериализована файловой блокировкой. Файлы заменяются атомарно по одному. В `$XDG_STATE_HOME/hoshira/integrations/APP/files.json` сохраняются исходное, применённое и ожидающее записи содержимое. Каталог приватный, не прикладывайте его к отчётам об ошибках. При отключении созданные файлы удаляются, исходные восстанавливаются, журнал удаляется после успешного возврата. При ручном изменении управляемого файла операция прерывается для конкретного приложения. Сохраните собственные правки отдельно, верните согласованную версию, затем повторите синхронизацию. Для Niri изменения вне управляемых полей курсора и блока рамки переносятся. Символические ссылки в управляемых путях не поддерживаются.

## Локальный кэш миниатюр

Команда `hoshira wallpaper thumbnails PATH...` принимает от одного до восьми абсолютных путей. В ответе `{"v":1,"ok":true,"files":[null],"revisions":["7eb614ab5aa22140"]}` каждый элемент соответствует аргументу по порядку. Строка содержит абсолютный путь к JPEG 512×288. Значение null означает, что интерфейсу следует открыть исходник. Это также поведение при недоступности команды. Необязательный массив `revisions` содержит ключ версии файла для повторного показа без перекодирования или null. Для файлов меньше 128 КиБ ключ зависит от пути, устройства, inode, размера и времени изменения файла и его метаданных. Галерея добавляет ключ к URL как фрагмент. При отсутствии ключа интерфейс работает по прежней схеме. Обязательная версия IPC осталась прежней.

Галерея запрашивает до четырёх миниатюр за раз для созданных делегатов. Файлы до 128 КиБ открываются напрямую. Для больших PNG, JPEG и WebP Rust последовательно запускает ffmpeg через timeout с ограничением в четыре секунды на файл. При повторном обращении проверяются путь, устройство, inode, размер, время изменения файла и его метаданных. Готовые файлы публикуются переименованием с правами 0600. В `$XDG_CACHE_HOME/hoshira/thumbs-v1` остаются до 256 последних созданных миниатюр. По умолчанию используется `~/.cache`. Удаление обоев не удаляет миниатюру немедленно.

## Игровой режим

С ui_api 9 настройки версии 12 поддерживают [игровой режим](usage.md#игровой-режим). Для старых файлов используются значения по умолчанию. В `desktop.workspaces[].active_window` передаётся десятичная строка ID или null. Подписка `watch` с `desktop:true` получает состояние в `snapshot`, `changed`, `desktop` и в отдельном событии `game` после истечения срока возврата. В `get`, `set` и `desktop get` доступны те же поля.

```json
{"v":1,"ok":true,"event":"game","game_active":false,"game_sources":[],"game_returning":false}
```

`game_active` обозначает фактическое состояние. Массив `game_sources` содержит ID игр, удерживающих авторежим. Если все такие окна временно потеряли активность, `game_returning` становится true до возврата или истечения последнего срока. При ручном включении список пустой. Для короткого ответа CLI `hoshira game [off|auto|on]` использует `mode`, `active`, `sources` и `returning`.

```sh
hoshira game auto
hoshira config set game_rule '{"app_id":"org.example.Game","rule":"always"}'
hoshira config set game_rule '{"app_id":"steam_app_123","rule":"never"}'
hoshira config set game_rule '{"app_id":"steam_app_123","rule":"forget"}'
hoshira config set preferences '{"game_pause_motion":false}'
```

Ключ `game_rule` в `set` изменяет одну запись на основе последнего состояния. Поле `rule` принимает auto, always, never или forget. Ядро удаляет пробелы по краям ID и переводит латинские буквы ASCII в нижний регистр. Пустые ID, управляющие символы и строки длиннее 256 байт после нормализации отклоняются. При передаче всей карты `preferences.game_apps` ключи должны быть уже нормализованы. Полная карта заменяет предыдущую целиком. Автоматическое обнаружение запоминает только ID и действует с тем же ограничением количества записей.

## Ревизия интерфейса 10

Версия IPC остаётся 1, конфигурации — 14. Старые профили сохраняют ручную тему. Настройка расписания сопоставляет местное время с полуинтервалом от light_start включительно до dark_start исключительно. Если начало позже конца, интервал переходит через полночь. При автоматическом выборе из обоев используется яркость фона основного выхода. Выбор вручную на главной странице отключает автоматику. Сброс оформления восстанавливает исходный режим и время, сохраняя список виджетов.

В запись часов можно добавить логическое поле `local_contrast`. В отсутствие поля используются общие цвета оболочки. Другие виды виджетов отклоняют этот параметр. Сетка яркости существует только в памяти интерфейса.

Поле `game_outputs` дополняет `game_sources` в сообщениях игрового режима. В автоматическом режиме перечислены экраны с активными играми, в том числе на время задержки выхода. При ручном включении режим действует на всех экранах и массив пуст. Параметры `game_pause_notifications` и `game_pause_sound` управляют баннерами и звуком независимо.

Команда интеграций принимает старый массив из шести цветов и объект с полями `colors` и `light`. Разрешённый интерфейсом признак светлой темы учитывается при автоматическом переключении. Повторная синхронизация из CLI читает сохранённую палитру.

## Предпросмотр файла на полке

Локальная команда `hoshira shelf preview PATH` принимает абсолютный путь к обычному файлу. Ядро-демон и история не участвуют. Вывод содержит данные выбранного файла, его не следует записывать в журнал. Текст UTF-8 до 64 КиБ возвращается в поле `text` при `kind=text`. Для PNG, JPEG, WebP до 32 МиБ и MOV, MP4, M4V, MKV, WebM до 2 ГиБ возвращается `kind=image` или `kind=video`. В поле `source` передаётся JPEG в виде data URL. FFmpeg получает только открытый дескриптор, декодирует один кадр и ограничивает размер до 1024×640. Кэш на диске не создаётся. При отказе CLI возвращает `ok=false` и `error.message`.

## Диагностика служб

`hoshira diagnostics` параллельно запрашивает фиксированный список пользовательских и системных служб через systemd. Поле `available` показывает доступность пользовательских служб. В `services` сохранены поля `unit`, `title`, `state`, `result` и `enabled` (UnitFileState). Состояние `missing` означает отсутствие службы, `unknown` — недостаток данных. Журнал, аргументы и окружение процессов не читаются.

- `category` принимает значения `shell`, `modules`, `external`. Поле `scope` различает пользовательские службы (`user`), системные (`system`) и процессы интерфейса (`process`). У процессов есть `parent` и `process_count`.
- `cpu_percent` измеряется за `sample_ms` всего отчёта, где 100% соответствует одному ядру. Для служб используются `cpu.stat` и `memory.current` cgroup v2, для процессов — счётчики CPU и RSS из procfs. Память передаётся в `memory_bytes`. Недоступные значения равны `null`. Дочерние процессы уже входят в показатели интерфейса.
- `restartable` разрешает показать подтверждение перезапуска Hoshira Connect и Яндекс Музыки в настройках. Сама диагностика ничего не перезапускает.

`hoshira performance top cpu|ram` возвращает `unit` (% всех логических ядер или MiB RSS) и до пяти строк `processes` с именем `name`, значением `value` и числом процессов `count`. Имена берутся из comm в /proc/PID/stat и могут быть сокращены ядром Linux. Группировка по одинаковым именам приблизительная. Общие страницы могут учитываться несколько раз. Для CPU сравниваются два среза через 450 мс, PID сверяется со временем старта. Аргументы и окружение процессов не читаются.

Поля preferences.idle_lock_minutes, idle_screen_minutes и idle_sleep_minutes задают интервалы автоблокировки, выключения экранов и сна. Целые значения от 0 до 1440 минут. Ноль выключает соответствующее действие и используется по умолчанию. [Правила бездействия](power-idle.md).

Для обновлений `preferences.update_interval_hours` принимает 0 (только вручную), 6, 12 или 24 часа, `preferences.update_aur` разрешает проверять сторонние пакеты в AUR. Оба параметра отключены по умолчанию. Само обновление выполняется только по запросу из интерактивного терминала.

## Статистика приложений · API 24

Параметр `preferences.activity_tracking` по умолчанию выключен. Подписчик `watch` передаёт `{"v":1,"op":"activity_state","active":true,"offset":180}` при смене состояния и раз в минуту во время учёта. Смещение задаётся в минутах к UTC. Через минуту без ввода или при блокировке UI передаёт `active:false`. При отключении подписчика ядро завершает интервал. Источник идентификатора активного окна — события Niri. На несколько экранов и клиентов приходится один счётчик времени.

`activity_get` возвращает `{"v":1,"ok":true,"days":[{"date":"2026-12-28","apps":{"kitty":120}}]}` со временем в секундах. `activity_clear` удаляет накопленные данные и начинает новый интервал, если учёт включён. Подробности в [CLI](cli.md).

Параметр `preferences.mic_ducking` включает [плавное приглушение](mic-ducking.md). По умолчанию выключен.

### Диалог Наоми в Quickshell

Команды интерфейса доступны через `quickshell ipc -p "$PWD/ui/shell.qml" call naomi ...`.

| Команда | Действие |
|---|---|
| `menu`, `quick` | Открыть меню или быстрый диалог рядом с видимым персонажем. Во время демонстрации диалог заблокирован |
| `history` | Открыть единственное окно истории, если это разрешено настройками приватности |
| `close` | Закрыть текущую поверхность без отмены ответа |
| `restore` | Через Core сбросить `naomi_hidden_until`. Остальные причины скрытия не меняются |
| `status` | JSON с полями `visible` (видимость персонажа), `view` (пустая строка, `quick`, `menu`, `history`) и `busy` (генерация). Текст сообщений и ключи не возвращаются |

Внутренние каналы провайдера и локальной истории не публикуются в IPC оболочки.

В API 49 настройки рабочего стола дополнены полями preferences.desktop_effect (пустая строка, snow, rain, sakura, fireflies) и preferences.wall_layers (до 32 соответствий пути обоев или * для встроенной картинки и ключа локального кэша SHA-256). Пустая карта отключает все слои. Настройки не инициируют инференс.

В UI API 50 необязательный флаг виджета `material_background` включает сплошную поверхность Material или полностью убирает фон. Без флага сохраняется прежнее оформление, включая прозрачность визуализаторов. Значение `opacity` в стиле Hoshira от флага не зависит.

В UI API 51 поле `face` принимает `forecast` только для `weather` и `vinyl` только для `music`. Без поля сохраняется обычный вид.

В UI API 52 для часов доступны также `digits`, `day` и `outline`. Визуализатор принимает `visualizer_style: "pixel"`.

### Виджеты в UI API 53

Для `graph` поле `face` выбирает `cpu` (по умолчанию), `gpu`, `ram`, `swap` или `temp` (температура CPU). Для сети и устройств используются отдельные типы `network`, `bluetooth` и `phone`.
Точки истории `performance` дополнены `swap` (used и total в байтах) и `network` (iface, rx, tx). Скорости приёма и передачи выражены в байтах в секунду. При смене интерфейса или сбросе счётчиков значения могут быть null. Это разрыв графика, а не нулевая скорость.


### Музыкальные сцены в UI API 54

Виджет `scene` принимает `face` из набора `stage` (по умолчанию), `turntable`, `lyrics` и `city`. Минимальный размер 320 × 112. Геометрия задаётся относительно области для карточек. Поле `full_width` запрещено даже со значением false. В режиме `city` встроенный спектр всегда рисует город, а сохранённый `visualizer_style` вновь применяется при выборе другой сцены.

### Оформление виджетов в UI API 56

Отсутствие поля сохраняет прежнюю отрисовку. Для сброса удалите поле из записи виджета. Варианты music дополнены face=poster и face=strip.

- `plate_shape` — square, round, line
- `plate_tone` — glass, solid, tint, clear
- `plate_shadow` — hard, soft, none
- `graph_style` — bars, line, blocks, wave, dots
- `graph_animation` — scroll, rise, flicker, none
- `cover` — sharp, disc, cubes, vinyl
- `spectrum_color` — theme, cover, hue, mono
- `widget_color` — wall, #RRGGBB или cover для музыки и сцен.

Поля graph_* доступны для graph и network, cover для music и scene, spectrum_color для visualizer и scene.

### Выравнивание в UI API 58

У часов, заметок и обычных карточек погоды, даты и музыки доступно необязательное поле `content_align` со значениями `left`, `center`, `right`. Без поля используется исходная компоновка. При переключении на специальный макет погоды, календаря или плеера выравнивание обычной карточки сохраняется до возврата. Команды размера и размещения обновляют только геометрию в черновике редактора.

### Параметры Liquid Glass (UI API 61)

В сеансе Umbriel `hoshira --json umbriel liquid-status` возвращает `controls` активного пресета. Для применения передайте этот объект целиком в `hoshira --json umbriel liquid-set JSON`. Радиус размытия `blur_radius` принимает 0–16, число проходов `blur_passes` 1–5, смещение `refraction` от −128 до 128, ширина кромки `bezel` 1–256. Значения `dispersion`, `highlight`, `outline` заданы в целых процентах, цвет `tint` — в формате #RRGGBBAA. Успех подтверждается после чтения активного правила и параметров из IPC композитора.
