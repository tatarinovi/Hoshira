# Yami 4.0.1 → Hoshira. Сравнение и порядок переноса

На старте локальная main — `198df0c6f532a187cc6e211ef992c28e454b8707`. Работа изолирована от шести локальных коммитов Naomi на базе `736822f9054025e848ad554fa49045b6370bcaa7` (origin/main). Перед интеграцией потребуется прогон на общей версии. Установку, сеанс, greeter, настройки пользователя и конфигурацию композиторов не меняли.

Проверены исходники [shell и px](https://github.com/Trendorin/yami/tree/ee5955dbb50a4efaf84c0ad3842e7c9859e7d337/shell), [modules.lock](https://github.com/Trendorin/yami/blob/ee5955dbb50a4efaf84c0ad3842e7c9859e7d337/modules.lock) и нужные внешние модули тега v4.0.1 — [connect](https://github.com/Trendorin/yami-connect/tree/4e5a536a35da1d74b9ae105c8623d327eb96265a), [files](https://github.com/Trendorin/yami-files/tree/480ffcefcbae3be713266a731a6f7535191e6686), [shot](https://github.com/Trendorin/yami-shot/tree/61c933f3d8852d6a26cd8abda82b35c42a526698). У каждого рассмотренного модуля MIT. Уведомления для заимствований лежат в LICENSES. Код files и shot не переносился. Другие внешние модули из lock не включены в оценку лицензий.

## В работе

1. [Телефон](yami-phone.md). Сохранить один источник доверия в hoshira-connect (на базе yami-connect). Сначала ограниченный профиль демона, затем клиент IPC и страница настроек, затем тест с реальным Android. Для дальнейшего обмена нужны раздельные разрешения на устройство, вид данных и направление, проверяемые в демоне и отзываемые без удаления пары. Пока чувствительный обмен полностью закрыт.
2. [Виджеты](yami-widgets.md). Оставить WidgetBoard, редактор и хранение по выходам. Добавить скрытие слоя без удаления, исключить его из ввода и вычислений, затем привязку к видимым соседям с временным обходом Shift. После проверки с физическим hotplug можно рассмотреть подсказки по маске обоев.

## Предложения по ценности и зависимостям

Пути без префикса проекта в колонке Yami относятся к shell/src. Сложность относительная, без переноса рендерера Yami. P1 — следующий кандидат, P2 — отдельное согласование, P3 — отложить.

| Приоритет и функция | Yami, файлы и символы | Что уже есть в Hoshira | Что взять | Сложность | Ограничения Umbriel / Niri и ценность |
|---|---|---|---|---|---|
| P1. Маска и часы | cutout.rs TIERS, cut_start, depth_mask, ScreenMap::uv, wallobj.rs bake, preview_layer, maskedit.rs paint_segment | ui/modules/Wallpaper.qml, ui/layout/DesktopWindow.qml, WidgetBoard | [Единая сцена и ручная маска](yami-layers.md), затем локальный ONNX | Высокая | Оба — внутри сцены обоев, без захвата экрана. Высокая ценность для часов и предпросмотра |
| P1. Галерея и смена | walls.rs list, spawn, walls_scroll, walls_thumb, wall.rs Job::key, sync_wall, wall_ready, wall_park, wall_need | src/wallpaper.rs gallery/next, Wallpaper.qml prepare/commit и nextFrame, WallpaperPalette.qml | Переиспользовать ключ варианта декода и номер поколения, видимые миниатюры, освобождать временные CPU-буферы после покоя (у Yami 20 с). Сохранить dissolve и reduced motion | Средняя | На обоих различать размер вывода и DPR, не удерживать полную копию на каждый preview. Ценно при быстром выборе и слоях |
| P1. Полка файлов | shelf.rs shelf_take, shelf_regroup, shelf_go, shelf_tick, shelf_done, squeeze.rs formats, kind_all, fit_kbit, image_args, video_args | ui/services/FileShelf.qml localEntry/add, до 48 локальных URI без дублей, Live Activities | Команда сжатия подборки до целевого размера. Новый файл, отмена, прогресс только во время задачи (у Yami 10 Гц) | Средняя | На обоих DnD зависит от MIME источника, предусмотреть выбор файла. Высокая ценность для отправки подборок |
| P1. OCR колонок | yami-shot/src/ocr.rs parse_tsv, pick, layout, rescue, merge, columns | ui/services/ShotOcrService.qml и Tesseract | Обработка TSV и порядок колонок, контроль смешанной кириллицы и латиницы с сохранением исходного текста | Средняя | Независимо от композитора после снимка. Высокая ценность для таблиц, проверить на эталонах RU/EN |
| P2. Безопасные операции с файлами | fileops.rs rename_new, with_free_name, copy_rec, inside, yami-files/src/ops.rs spawn, Ctx::target, copy_file, copy_contents, copy_tree, Resolve | Полка хранит ссылки, отдельный файловый менеджер | Для экспорта взять стратегию конфликтов имён и тест cancel_keeps_existing_destination. Не заменять менеджер | Средняя | Оба — учитывать права и разные ФС, симлинки, частичные копии. Важно при экспорте |
| P2. Простой | tick.rs tick_interval, uses, bar_has_live_sensors, render.rs flush, draw, frame_hash, pools_rest | QML bindings, ClockSource, существующие тесты idle, визуализатор | Проверять наличие потребителей перед обновлением. Yami меняет шаг между 100/500/1000 мс, быстрее для текста, освобождает пулы через 3 с. Не хешировать GPU-кадры Qt | Низкая для счётчиков | Оба — тестировать отдельно скрытый слой и видимый. Ценность при подтверждённой нагрузке |
| P2. Переход темы | prefs.rs settings_changed, wave.rs wave_begin, wave_panels, wave_shot, wave_end | Палитра и анимации своих поверхностей | Волна при смене палитры только внутри своих окон. Исключить снимок чужих окон через grim | Средняя | Нет универсального доступа к кадру на обоих, риск приватности. Эстетическая ценность |
| P3. Снимок и запись | yami-shot/src/snap.rs niri_windows, cur_sel, color_at, cap.rs Ctl::finish | src/capture/window.rs hits/picked, canvas.rs compose, umbriel.rs open | Оставить текущую реализацию, взять тесты отмены и смены выхода | Низкая | Niri IPC и Umbriel различаются, геометрия не заменяет разрешение захвата. Малая добавочная ценность |
| P3. Иконки файлов | desktop.rs scan, compute_layout, plan_move, save_positions, watch, deskops.rs desk_band, desk_transfer, desk_trash, desk_undo | Редактор виджетов с отдельными областями ввода | При запросе добавить отдельный слой файлов с отменой. Без фонового сканирования при выключении | Высокая | На обоих конфликт за ввод с меню рабочего стола и Naomi. Польза только для пользователей значков |
| P3. Desk | titles.rs snap_zone, draw_snap, title_snap, de_maximize_toggle, de_place, settabs.rs tab_desk | Адаптеры композиторов, автоширина, хоткеи и правила окон | Не переносить режим с собственными декорациями, оставить управление оконному менеджеру | Высокая | Зависит от изменений Niri в экосистеме Yami, нет гарантии эквивалентного IPC Umbriel. Низкая ценность |

## Проверка сборки и нагрузки

Проверялись debug-сборки 736822f (API 46) и 33643f8 (API 47). UI и Core должны обновляться вместе. Ниже CPU процесса Quickshell в процентах одного ядра и PSS в КиБ, до → после. Два виртуальных выхода 2560×1440, 60 Гц. В роли Niri работал /usr/bin/niri из biri-git 26.04.g64218b5. Оригинальный upstream Niri отдельно не запускался. Панель телефона закрыта, сетевой демон не запускался в этой серии.

| Выходы, фаза | CPU % | PSS КиБ | Кадры поверхности рабочего стола за интервал |
|---|---:|---:|---:|
| Biri, пусто, Qt software, 6 с | 0,67 → 0,67 | 253673 → 250766 | 0 → 0 |
| Umbriel, пусто, Qt software, 6 с | 0,67 → 0,83 | 226435 → 228331 | 0 → 0 |
| Biri, часы с секундами, default, 5 с | 1,80 → 1,80 | 526180 → 531235 | 5 → 6 |
| Umbriel, часы с секундами, default, 5 с | 1,00 → 1,20 | 559857 → 538420 | 5 → 5 |
| Biri, активный спектр, default, 5 с | 6,39 → 7,00 | 439388 → 448027 | 158 → 157 |
| Umbriel, активный спектр, default, 5 с | 5,00 → 5,00 | 477163 → 457230 | 158 → 157 |

Запуск из корня каждой сборки с доступным Quickshell в PATH, в тестовых окружениях скриптов:

```bash
cargo build --locked
bash tests/niri-cpu.sh 6 ui software empty
bash tests/umbriel-memory.sh cpu 6 ui software empty
bash tests/niri-cpu.sh 5 ui default widgets
bash tests/umbriel-memory.sh cpu 5 ui default widgets
```

Один короткий прогон на вариант не доказывает ускорения или отсутствия регрессии. Разница 0,16–0,20 п.п. соответствует одному тику при 100 Гц. Рост на активном спектре Biri стоит перепроверить длинной серией. В измеренных окнах счётчики сообщений CoreLink показали 0 в обе стороны. Для GPU слишком мало валидных отсчётов, нули вместо пропусков не подставлялись. У исходной сборки тест анимированного спектра на Qt software не прошёл порог кадров на обоих бэкендах (6 за 6 с, только часы). Для этой сцены в таблице обе версии используют default, обе прошли порог. У пустого стола отдельная серия software.

Отдельная проверка клиента телефона в сетевом пространстве только с lo — 5515 КиБ PSS и 0 тиков за 2 с у процесса подписки. Это не потребление всего демона или Android. После сопряжения и reload прямые запросы clip, send, text, browse, media и notes-clear отклонены ограниченной сборкой. Штатный демон не получает никаких новых ограничений от одной установки страниц Hoshira.

В первом параллельном запуске тест startup_references_checked_under_the_preset_lock вернул busy вместо workspace. Повторный параллельный cargo test --locked --bin hoshira и последовательный RUST_TEST_THREADS=1 bash tests/check.sh fast прошли (137/137, clippy, форматирование, локализация, QML и JS). Причину единичного сбоя блокировки не установили, проверку не ослабляли. Дополнительно прошли tests/ui.sh, tests/widgets-umbriel.sh, tests/home.sh, core widget и subscriptions. Проверки по направлениям и оставшиеся сценарии — в связанных отчётах.
