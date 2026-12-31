# Разработка и проверки

## Быстрый запуск для разработки

В терминале Wayland-сессии из корня проекта выполни `./dev run`. Скрипт требует Bash и findmnt. Автозапуск и настройки сеанса не меняются.

| Команда | Действие |
|---|---|
| `./dev run` | Собрать debug, использовать доступное ядро или запустить своё и открыть UI. Ctrl+C завершает только процессы этого запуска. После правки Rust перезапусти ядро. |
| `./dev umbriel` | [Запуск в Umbriel](umbriel.md) с отдельной проверкой подключения к композитору |
| `./dev ipc TARGET METHOD` | Вызвать обработчик Quickshell в UI этой рабочей копии |
| `./dev core` | Собрать и запустить только ядро |
| `./dev ui` | Запустить отдельный экземпляр интерфейса без сборки |
| `./dev check` | Выполнить tests/check.sh. Для отдельного теста с виртуальным композитором см. «Проверки» |
| `./dev doctor` | Показать пути и версии в stderr, получить JSON от уже собранного клиента в stdout |
| `./dev rebuild` | Пересобрать установленное ядро и CLI из рабочей копии |

На VirtioFS и при отсутствии прав записи в корень проекта сборка идёт в `$XDG_CACHE_HOME/hoshira/target` (обычно `~/.cache/hoshira/target`). Локально используется `target`. Явный `CARGO_TARGET_DIR` имеет приоритет.

### Горячая перезагрузка через VirtioFS

Файлы с хоста могут изменяться без локального уведомления в госте. На VirtioFS команды `run` и `ui` раз в секунду сверяют имена, inode, размер и время изменения файлов QML, JS, MJS и qmldir внутри ui. При изменении скрипт вызывает через IPC Quickshell обработчик `hoshiraDev.reload` у своего PID. При перезагрузке QML подписка на ядро создаётся заново. Изменения Rust и ресурсов изображений этот механизм не отслеживает.

На обычной ФС работает штатный механизм Quickshell. Для принудительного включения проверки используй `env HOSHIRA_POLL_QML=1 ./dev run`, для отключения — `env HOSHIRA_POLL_QML=0 ./dev run`. При проверке измени цвет surface в ui/design/Tokens.qml на хосте и верни его обратно. В госте должны смениться цвет и появиться сообщения о перезагрузке. Сверь PID ядра через `./dev doctor` до и после.

## Запуск

Нужны 64-битный Linux, Rust с Cargo (в манифесте указан минимум 1.89), Qt 6, совместимая сборка Quickshell и Wayland-композитор с layer-shell. Сборка Rust использует `serde` и `serde_json`. Для работы готового бинарника Cargo и Python не нужны.

Из корня проекта в первом терминале выполните

```sh
cargo build --locked --release
./target/release/hoshira core
```

Во втором терминале той же сессии запустите UI

```sh
quickshell -p "$PWD/ui"
```

В третьем проверьте связь и настройки

```sh
./target/release/hoshira doctor
./target/release/hoshira config get
./target/release/hoshira config set show_seconds true
./target/release/hoshira config set show_seconds false
```

Для ручной проверки запустите ещё один UI, измените `show_seconds` через CLI и сравните формат в обоих интерфейсах с выводом `config get`. Остановите ядро через Ctrl+C. Часы продолжат идти, в острове появится «Нет связи». Запустите ядро снова и проверьте, что формат сохранился. Остановка UI не завершает ядро. Автозапуск не настраивается.

## CI на GitHub Actions

Проверки разделены на три независимых workflow; локальная команда `./dev check` по-прежнему запускает полный набор Rust-тестов, линтеры и JavaScript.

| Workflow | Запуск | Проверки |
|---|---|---|
| Fast | каждый push, PR, вручную | Rustfmt, Clippy, сборка, unit-тесты Rust, qmllint, JavaScript |
| Integration | push в main, PR, вручную | IPC, ACP, валидация Niri, таймер уведомлений; отдельный Wayland job с OpenCode UI, PAM и виртуальной сессией |
| Performance | push в main, PR, вручную | release Core: старт, idle CPU/RSS/PSS, IPC get и set + watch |

Повторный запуск для той же ветки/PR отменяет предыдущий незавершённый запуск. Workflow не устанавливают Hoshira в пользовательскую сессию. Wayland-проверки работают от отдельного непривилегированного пользователя в контейнере с приватными HOME, XDG и D-Bus.

На GitHub тест блокировки использует Sway с виртуальным выходом и Pixman. Микшер и виджеты проверяются с Qt offscreen. Вложенный Niri получает отдельный виртуальный выход Sway после теста переподключения экранов KWin. Остальные проверки рабочего стола выполняются на виртуальных экранах KWin и Niri. Сборка Quickshell кэшируется по версии исходников и набору версий пакетов контейнера.

Сценарий `tests/cli.sh` проверяет вывод в псевдотерминале и канале, явные форматы, коды завершения, структурированные ошибки и совместимость потоковых режимов. GitHub запускает его от непривилегированного пользователя на собранном бинарнике.

### Замер производительности

```sh
cargo build --locked --release
python3 tests/benchmark.py --binary target/release/hoshira --output /tmp/hoshira-performance.json
```

Сценарий запускает отдельный Core в временных каталогах, измеряет старт до первого успешного IPC, CPU за 10 секунд простоя и RSS/PSS, затем 250 чтений состояния и 40 изменений с подтверждением подписчиком. В JSON сохраняются p50, p95 и максимум; CI публикует таблицу в Summary и JSON как artifact на 30 дней. Ошибка запуска, IPC, подтверждения или сбора метрик завершает проверку с ошибкой. Пороги производительности будут определены после накопления baseline; общие CI runners дают шумные замеры. QML, GPU и энергопотребление требуют отдельного стенда и не входят в этот тест.

Дополнительно сценарий проверяет тишину в течение секунды на подписке настроек и 300 раз подключает и закрывает клиента с подписками UI. После отключения ядро должно освободить подписки, дескрипторы и потоки. В блоке `reconnects` сохраняются счётчики и память до и после. Колебания RSS или PSS сами по себе не считаются утечкой. Для воспроизводимости используйте бинарник из `target/release`, поскольку установленный выпуск требует активный Wayland.

## Проверки

Для проверки установки соберите `cargo build --locked --release --bin hoshira` в стандартный `target` и запустите `bash tests/hoshira.sh`. Временный профиль проверяет конфликты имён, единственный файл CLI, две службы, повторную установку, перезапуск ядра и возврат к резервной копии. В тесте Quickshell и команды systemd заменены заглушками. Дополнительно проверьте [реальную установку](session.md) в отдельной тестовой сессии.

Запускать из корня. Скрипты ничего не устанавливают. Cargo может загрузить отсутствующие крейты из lock-файла. С заполненным кешем можно задать `CARGO_NET_OFFLINE=true`.

```sh
tests/check.sh
tests/home.sh
tests/keyboard-controls.sh
tests/wireguard.sh
tests/network-quick.sh
tests/ngate.sh
tests/throne.sh
tests/account.sh
tests/lock.sh
tests/polkit.sh
tests/sddm.sh
tests/yandex-captions.sh
tests/theme.sh
tests/wallpaper.sh
tests/calendar.sh  # с зависимостями CalDAV
tests/personalization.sh
tests/night-light-ui.sh
tests/night-light-umbriel.sh  # нужны Umbriel, jq и доступ к рендерингу GLES
tests/magnifier.sh            # нужен Biri
tests/magnifier-umbriel.sh    # нужны Umbriel, jq и доступ к рендерингу GLES
tests/magnifier-render.sh     # дополнительно ffmpeg и Python 3
tests/island-tools.sh
cargo test --locked --test notification-history
tests/notification-filters.sh
tests/notification-banners.sh
tests/notification-stack.sh
bash tests/live-activities.sh
bash tests/island-progress.sh
bash tools/build-motion
python3 tests/motion-lifetime.py target/motion/hoshira-motion
tests/clipboard.sh
tests/capture.sh
tests/capture-editor.sh
tests/brightness.sh
tests/widget-backdrop.sh
tests/visualizer.sh
tests/visualizer-render.sh
tests/assistant-ui.sh
tests/yandex-ui.sh
tests/yandex-restore.sh
tests/yandex-track-change.sh
tests/yandex-track-change.sh --mpv
tests/yandex-audio.sh
tests/rebuild.sh
HOSHIRA_TEST_HOTPLUG=1 HOSHIRA_TEST_DISPLAY_TIMEOUT=1 tests/displays.sh
cargo test --locked --test core notification_retention -- --ignored
tests/ui.sh
```

- `keyboard-controls.sh` проверяет выбор источника при записи экрана и навигацию по вложенным меню трея в отдельном профиле.
- `check.sh` проверяет [каталоги подписей](localization.md), запускает rustfmt, Clippy с запретом предупреждений, сборку, интеграционные тесты и qmllint с нулевым лимитом предупреждений. При наличии Node.js проверяет поведение и границы спрайта лисы. Нужны Qt Declarative tools и метаданные Quickshell. Для нестандартного каталога импорта задайте `QML_IMPORT_PATH`. Тесты создают приватные каталоги в `/tmp` и Unix-сокеты.
- `night-light-ui.sh` проверяет управление ночным светом через CoreLink, включая предпросмотр, расписание и ошибку при отсутствии Wayland. `night-light-umbriel.sh` запускает отдельный Umbriel с двумя виртуальными выходами и проверяет оба фильтра, смену температуры, защиту чужого эффекта и восстановление при остановке. Тесты Rust проверяют таблицы гаммы и смену мониторов на тестовых сокетах, передачу команд Biri и переход через полночь.
- `magnifier-umbriel.sh` проверяет двойное нажатие, временные привязки, конфликты, восстановление эффекта курсора и выход после сбоя Core. `magnifier-render.sh` сравнивает пиксели тестовой сетки на двух виртуальных выходах при увеличении 2×, 3× и 4× и после закрытия лупы. Оба сценария используют изолированный стенд `umbriel-headless.inc`.
- `ui.sh` использует готовый `target/debug/hoshira`, Bash, jq, dbus-run-session, KWin с виртуальным бэкендом, Niri, quickshell, Qt 6 qml, PipeWire и WirePlumber с профилем policy. Создаёт отдельные HOME, XDG и шину D-Bus. Два клиента запускаются до ядра. Временная копия QML позволяет подать сигнал наведения, проверить раскрытие с обоих краёв и календарь, вызвать кнопки через `AbstractButton.click()`. Лаунчер проверяется на временном файле .desktop с запуском touch в тестовом HOME. Звук проверяется на отдельном виртуальном выходе. Для полного стенда нужны Python 3, dbus, gi, busctl и notify-send. Команды питания и профилей подменены в приватном PATH. Проверяются оба вида панелей, а на свободной шине также уведомления и действия. Тестовые службы NetworkManager, BlueZ, UPower и уведомлений работают на приватной шине. Виртуальные выход и микрофон PipeWire изолированы от рабочей сессии. Сценарий проверяет четыре представления, файл, потерю связи, рестарт и изменение из CLI. Дополнительно проверяются смена размещения на отдельном выходе и две перезагрузки через dev. Во вложенном Niri тест открывает окно Qt, проверяет слои, фокус через CLI и кнопки UI, закрытие последнего окна и отключение композитора. Тест снимает рабочий стол и Overview во вложенном Niri. При наличии ffmpeg сравнивает резкость фона с включённым и выключенным размытием, проверяет смену обоев и программный рендеринг. Для сохранения снимков задайте HOSHIRA_TEST_SHOTS с абсолютным путём к существующему каталогу.
- В Quickshell 0.3.2 метаданные помечают интерфейс `PanelWindow` как несоздаваемый. В `ui/layout/EdgePanel.qml` и `ui/layout/DesktopWindow.qml` точечно отключена эта диагностика на строке создания окна. Работоспособность проверяет запуск под Wayland.

Стенд этапа — CachyOS, Rust 1.101.0, Quickshell 0.3.2, Qt 6.12.1, KWin 6.8.4, Niri 26.04. На стенде с Biri Quickshell пересобран с Qt 6.12.1. Если при запуске появляется `Quickshell was built against Qt`, проверьте `type -a quickshell` в среде запуска. Используйте пакет под точную версию Qt этой системы или пересоберите Quickshell из исходников в чистом каталоге сборки. Пересборка Rust Core на это предупреждение не влияет.

## Производительность оболочки · 09.0–09.4

После сборки debug из корня проекта запустите проверки в отдельных сеансах.

```sh
bash tests/check.sh
HOSHIRA_BENCHMARK=1 bash tests/ui.sh
HOSHIRA_PANEL_BENCHMARK=1 bash tests/ui.sh
HOSHIRA_PANEL_BENCHMARK=1 HOSHIRA_TEST_FOX_ACTIVE=1 bash tests/ui.sh
bash tests/launcher-terminal.sh
bash tests/thumbnails.sh
bash tests/wallpaper-preview.sh
bash tests/personalization.sh
```

Стенд использует виртуальные выходы KWin, собственные D-Bus, PipeWire, HOME и ядро. Он добавляет 500 записей к доступному каталогу программ. Число записей зависит от машины. Строки RANKED показывают размер каталога и миллисекунды от открытия до ответа ядра. Сравнивайте отдельно первый запуск и медиану следующих семи. Проверяются одна отправка каталога за восемь открытий и повторная отправка после переподключения. Порог времени зависит от машины. Тест терминала подменяет systemd-run и gtk-launch. Для проверки сгенерированных миниатюр нужны ffmpeg, ffprobe и jq.

Для замера процесса используйте `bash tools/profile.sh PID 10`. В JSON указаны число потоков и открытых дескрипторов, CPU в процентах одного ядра, RSS и PSS в КиБ. Поля cgroup_processes и cgroup_memory_bytes относятся ко всей группе cgroup v2 и могут включать другие приложения. Чтобы пропустить nvidia-smi, задайте HOSHIRA_PROFILE_GPU=0.

В режиме `HOSHIRA_PANEL_BENCHMARK=1` стенд открывает и закрывает центр уведомлений и страницу нагрузки 24 раза на двух виртуальных выходах. Проверяются выгрузка компонентов, прекращение запросов нагрузки после закрытия и освобождение подписки после выхода UI. До, между и после серий снимаются PSS, CPU одного ядра, потоки, дескрипторы и количество сообщений сокета за 4 с. Последняя выборка отключает анимации во временном профиле. Цифры программного рендера не отражают нагрузку на физическую видеокарту.

## Проверки новых функций оболочки

После сборки запустите нужный сценарий из корня проекта.

| Функция | Команда |
| --- | --- |
| [Распознавание выделения](screenshots.md) | `bash tests/capture-ocr.sh` |
| [Копия записи под лимит](screenshots.md#копия-записи-под-лимит) | `bash tests/capture-compress.sh` |
| Поиск сочетаний в лаунчере | `bash tests/launcher-shortcuts.sh` |
| [Контраст часов](widget-contrast.md) | `bash tests/widget-contrast.sh` |
| [Панели, подписки и нагрузка](panel-performance.md) | `HOSHIRA_PANEL_BENCHMARK=1 bash tests/ui.sh` |
| [Память слоёв Umbriel](panel-performance.md#память-слоёв-рабочего-стола-umbriel) | `tests/umbriel-memory.sh` |
| [Смена обоев и виджеты Umbriel](panel-performance.md#смена-обоев-рабочие-столы-и-виджеты) | `tests/umbriel-memory.sh cycle` |
| [Память истории и панелей](clipboard-memory.md) | `tests/clipboard-memory.sh 4k-stream` и `tests/clipboard-memory.sh panels` |
| [Вставка в исходное окно](clipboard.md) | `python3 tests/clipboard-paste.py`, `tests/clipboard-umbriel.sh` и `tests/clipboard.sh` |
| [Ход операций](island-progress.md) | `bash tests/island-progress.sh` |
| [Прогресс скриптов](live-activities.md) | `bash tests/live-activities.sh` |
| [Архив и отложенные сообщения](notification-history.md) | `cargo test --locked --test notification-history` и `bash tests/notification-banners.sh` |
| Автоматический выбор темы | `bash tests/theme.sh` |
| [Игровой режим по экранам](game-outputs.md) | `bash tests/visualizer.sh` |

Чтобы проверить оба языка, передайте путь к русской модели через `HOSHIRA_TEST_RUS="$HOME/.local/share/hoshira/tessdata/rus.traineddata" bash tests/capture-ocr.sh`. Английская модель для этого сценария должна находиться в `/usr/share/tessdata`.

Для предпросмотра после сборки выполните `bash tests/shelf-cli.sh`, `bash tests/shelf-preview.sh` и `bash tests/island-tools.sh`. Тест интерфейса подменяет запуск внешнего приложения. Перетаскивание из файлового менеджера и реальный обработчик Enter проверяйте отдельно. Тест `bash tests/launcher-shortcuts.sh` также проверяет переход к настройке, калькулятор, выбор и копирование эмодзи.
