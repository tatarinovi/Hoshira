# Stage 09.5 · Совместимость с qs-rs

**Оставить установленный Quickshell.** В [qs-rs 0.1.23, ревизия 472c6bb](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/Cargo.toml) найдены все 12 URI модулей Quickshell, которые импортирует Hoshira. Однако в [регистрации PipeWire](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/quickshell-services-pipewire/build.rs) и остальных исходниках нет `PwNodePeakMonitor`. [Остров](../ui/services/island/IslandMedia.qml#L146) объявляет этот объект безусловно, а [корень оболочки](../ui/shell.qml#L87) создаёт IslandMedia при загрузке. Отключение анимаций оставляет зависимость от типа.

## Что проверено

1. Сравнили импорты из `ui` с URI в `build.rs`. Штатный `qmllint` Qt 6.12.1 принимает IslandMedia. Если в изолированной копии метаданных скрыть ровно один экспорт `PwNodePeakMonitor`, проверка сообщает об отсутствующем типе на строке 146. Это воспроизводит конкретную несовместимость по метаданным.
2. Во временной копии убрали монитор и подключили [AudioHistory.energy](../ui/services/audio/AudioHistory.qml). Повторная проверка без экспорта прошла. Затем штатный Quickshell в режиме offscreen получил синтетический сигнал из частного PipeWire. При имитации состояния «играет» у острова появилась ненулевая энергия. Два виджета и остров использовали один монитор выхода. После скрытия обоих виджетов осталось ноль мониторов.
3. [Анализатор Rust](../src/spectrum.rs#L117) выдаёт среднеквадратичный уровень сигнала (RMS). Реакция на пики может отличаться. Без активного виджета визуализации поток останавливается, и лиса теряет реакцию на музыку. Запуск полного FFT ради одной лисы требует отдельного замера. Для сохранения поведения лучше сначала реализовать недостающий тип в qs-rs или отдельный лёгкий измеритель уровня.

В рабочую оболочку эти изменения не внесены. Сам qs-rs не запускался. В локальном кэше зависимостей для `cargo metadata --locked --offline` отсутствовал как минимум `zbus`. Пакеты и готовая среда не устанавливались. Выигрыш для Hoshira по времени старта, CPU, GPU и PSS пока неизвестен. [Замеры iNiR](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/README.md#numbers) относятся к другой оболочке.

## Что ещё проверить перед переходом

| Область | Результат чтения исходников и следующий тест |
|---|---|
| Установка | [Сборка qs-rs](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/scripts/bundle.sh#L66-L89) использует соседние каталоги Qt, QML, плагинов и `bin/qt.conf`. [Установщик Hoshira](../tools/install-session#L22) копирует один исполняемый файл. Для пробы нужен целый комплект в отдельном каталоге. |
| Сессия и D-Bus | В [перечне компонентов KDE](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/scripts/bundle.sh#L44-L59) не указан `org.kde.plasma.workspace.dbus`. Без этого модуля [SessionLock](../ui/services/SessionLock.qml#L130) пропустит подписку на Lock от logind. Отдельно проверить пробуждение в [Displays](../ui/settings/Displays.qml#L161), события BlueZ и внешнего сервера уведомлений в [StatusService](../ui/services/StatusService.qml#L52). |
| CLI, IPC и перезагрузка | [Парсер](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/qs-rs/src/cli.rs) распознаёт параметры [user-unit](../integrations/systemd/hoshira-ui.service) и [вызовов CLI](../src/session.rs#L163). Есть реализация [Socket](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/quickshell-io/src/socket.rs). Проверить выбор процесса по пути и PID, подписку CoreLink, переподключение и горячую перезагрузку. |
| Панели и трей | Есть [слои и клавиатурный фокус](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/quickshell-wayland/include/layershell.h), [размытие](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/quickshell-wayland/include/backgroundeffect.h) и [QsMenuOpener](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/quickshell/qml/QsMenuOpener.qml). [Меню Hoshira](../ui/services/TrayMenuSource.qml) вызывает `triggered()` и обходится без неподдерживаемого [QsMenuEntry.display()](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/quickshell/qml/QsMenuEntry.qml). Проверить фокус, маски, вложенные меню, два выхода и отключение монитора. |
| Аутентификация | Найдены [PAM](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/quickshell-services-pam/src/context.rs), [polkit](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/quickshell-services-polkit/src/agent.rs) и [Wayland lock](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/quickshell-wayland/include/sessionlock.h). До использования в сессии нужны `tests/lock.sh` и `tests/polkit.sh` на отдельном виртуальном композиторе с тестовыми службами. |

## Воспроизведение

Из корня Hoshira передайте путь к уже распакованным [исходникам](https://github.com/snowarch/qs-rs/tree/472c6bb75ee5cb0ca7e77c366560630d5819f353). [Тест](../tests/qs-rs.sh) читает их как текст. Нужны Bash, qmake6, qmllint и метаданные штатного Quickshell.

```sh
bash tests/qs-rs.sh /path/to/qs-rs
```

Ожидаются предупреждение о скрытом типе и строка `QS_RS_STATIC_GAP_REPRODUCED`. Если в новой версии появится упоминание типа, тест остановится для повторной проверки. Для дополнительной проверки звука нужны debug-сборка Hoshira, совместимый Quickshell в PATH и зависимости [теста визуализаторов](../tests/visualizer.sh).

```sh
bash tests/qs-rs.sh /path/to/qs-rs --audio
```

После устранения препятствий стоит сравнить холодный и повторный старт на одинаковом стенде, затем [тест панелей](../tests/ui.sh) и [замеры ресурсов](testing.md#производительность-оболочки--090094). У каждого варианта должны быть собственные XDG-каталоги и одинаковые выходы, масштаб, рендерер и состояние виджетов. Наиболее интересны [сохранение пути и времени изменения QML для кэша](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/crates/qs-rs/src/scan.rs#L230) и [диагностика кадров и памяти](https://github.com/snowarch/qs-rs/blob/472c6bb75ee5cb0ca7e77c366560630d5819f353/README.md#what-it-adds).
