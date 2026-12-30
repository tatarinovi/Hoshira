---
name: hoshira-development
description: Разработка Hoshira Shell на Rust и Quickshell. Используй для изменений конфигурации, CLI, IPC, QML-модулей, экранов и диагностики синхронизации.
---

Пути ниже отсчитывай от корня проекта. Выбери строки по задаче.

| Задача | Что прочитать и изменить | Проверка |
|---|---|---|
| Добавить настройку | Хранение в docs/architecture.md, затем Config и Store в src/config.rs. Для UI проследи show_seconds от ui/services/CoreLink.qml до ui/shell.qml | tests/core.rs, при наличии UI также tests/ui.sh |
| Команда, ошибка, событие | docs/ipc.md, src/ipc.rs, разбор CLI в src/main.rs, при необходимости CoreLink.qml | tests/core.rs, для подписки также tests/ui.sh |
| Рабочий стол и виджеты | docs/desktop.md, ui/layout/{DesktopTools,WidgetWindow}.qml, ui/modules/desktop, ui/services/ClockSource.qml, src/preferences.rs | tests/widget-backdrop.sh, tests/visualizer.sh, tests/visualizer-render.sh, tests/ui.sh |
| Календарь CalDAV | docs/calendar.md, ui/services/{CalendarService.qml,caldav_worker.py}, ui/settings/CalendarControls.qml, ui/modules/island/CalendarPane.qml | tests/calendar.sh |
| Погода, полка и поиск уведомлений | docs/island.md, ui/services/{WeatherService,FileShelf,Notices}.qml, ui/modules/island | tests/island-tools.sh, tests/notification-filters.sh |
| Буфер обмена | docs/clipboard.md, src/clipboard.rs, src/clipboard/, ClipboardService.qml, ClipboardPanel.qml | tests/clipboard.sh |
| Снимки и видео | docs/capture.md, docs/screenshots.md, src/capture.rs, CaptureService.qml, ShotEditor.qml | tests/capture.sh, tests/capture-editor.sh |
| Виджет или источник данных | Границы в docs/architecture.md, ui/modules/island/DynamicIsland.qml и ui/services/ClockSource.qml как образцы, сборка в ui/shell.qml | Линт QML и tests/ui.sh |
| Остров, лиса и звук | Раздел «Dynamic Island» в docs/architecture.md, ui/modules/island, ui/services/island, размещение в EdgePanel.qml, происхождение в LICENSES/Nayori.md | tests/check.sh с Node.js, tests/ui.sh с MPRIS |
| Лаунчер | Раздел «Лаунчер» в docs/architecture.md, src/launcher.rs, docs/ipc.md, ui/services/LauncherService.qml, ui/modules/launcher, DynamicIsland.qml и EdgePanel.qml | tests/check.sh, tests/ui.sh и tests/launcher.inc |
| Системный трей | Раздел «Системный трей» в docs/architecture.md, ui/services/TrayService.qml, ui/modules/TrayStrip.qml, EdgePanel.qml и src/layout.rs | tests/check.sh и tests/ui.sh с dbus и gi |
| Системные индикаторы | Раздел «Системные индикаторы» в docs/architecture.md, StatusService.qml, StatusButton.qml, для раскладки src/niri.rs | tests/check.sh и tests/ui.sh с tests/status.py |
| Центр управления и яркость | Раздел «Центр управления и уведомления» в docs/architecture.md, ControlCenter.qml, HoldAction.qml, SystemActions.qml и src/brightness.rs | tests/check.sh, tests/ui.sh с подменой команд сеанса |
| Уведомления | docs/ipc.md, src/ipc.rs, ui/settings/Alerts.qml, Notices.qml, NotificationCenter.qml, PanelPopup.qml и DynamicIsland.qml | tests/core.rs и tests/ui.sh с notify-send |
| Скрытые значки и история запусков | ui/settings/{LaunchSettings,Applications}.qml, ui/services/{TrayService,CoreLink}.qml, src/launcher.rs | tests/core.rs, tests/ui.sh |
| Окно настроек | README.md → Настройки, ui/settings/{SettingsWindow.qml,Navigation.js} и страницы по имени раздела, src/preferences.rs | tests/ui.sh, tests/personalization.sh |
| Экраны и режимы Niri | docs/displays.md, src/displays.rs, ui/settings/Displays.qml | HOSHIRA_TEST_HOTPLUG=1 HOSHIRA_TEST_DISPLAY_TIMEOUT=1 tests/displays.sh |
| KDL, горячие клавиши и Biri | docs/preset.md, src/preset.rs, src/preset/, ui/settings/{Shortcuts,Geometry,InputDevices,WindowRules,Workspaces,Autostart,Effects,BiriFilters}.qml | cargo test --bin hoshira preset, niri validate на копии |
| Оформление и шрифты | docs/design-system.md, ui/design/Tokens.qml, ui/services/WallpaperPalette.qml, ui/settings/ResetButton.qml, ui/modules/Appearance.qml, fonts в src/config.rs | tests/theme.sh, tests/core.rs, tests/ui.sh с tests/appearance.inc |
| Зоны и мониторы | src/layout.rs, ui/layout/PanelLayout.js и EdgePanel.qml, выбор выхода в ui/shell.qml | node tests/layout.cjs, оба выхода в tests/ui.sh |
| Обои и Overview | Раздел «Фон и Overview» в docs/architecture.md, src/wallpaper.rs, src/niri.rs, ui/layout/DesktopWindow.qml, ui/modules/Wallpaper.qml, ui/services/WallpaperGallery.qml | tests/wallpaper.sh, tests/personalization.sh, tests/ui.sh с ffmpeg |
| Задачи и пространства Niri | Раздел «Экраны и Niri» в docs/architecture.md, src/niri.rs, ui/modules/DesktopStrip.qml, контракт docs/ipc.md | cargo test, tests/ui.sh и tests/desktop.inc |
| Сессия Biri, диагностика и профилирование | docs/session.md, src/session.rs, integrations/systemd, tools/install-session и tools/profile.sh | tests/check.sh, для UI tests/ui.sh, systemd-analyze --user verify после установки |
| Блокировка и вход | docs/lock.md, docs/sddm.md, ui/auth/AuthView.qml, ui/services/{SessionLock,LoginSync}.qml, src/login.rs, integrations/sddm | tests/lock.sh и tests/sddm.sh в изоляции |
| Учётная запись | docs/account.md, ui/services/UserAccount.qml, ui/settings/Account.qml | tests/account.sh |
| Пересборка и передача истории | docs/session.md, src/rebuild.rs, src/ipc/handover.rs, src/session.rs | tests/rebuild.sh |
| Консоль OpenCode | docs/opencode.md, src/assistant.rs, ui/services/AssistantService.qml | tests/assistant-ui.sh, cargo test |
| Яндекс Музыка | docs/yandex-music.md, ui/services/YandexMusic.qml | tests/yandex-ui.sh, tests/yandex-audio.sh, tests/yandex-captions.sh |
| Пропали обновления | Сопоставь doctor, watch из docs/ipc.md и обработчики соединения CoreLink.qml | tests/ui.sh и tests/probe.inc |

Команды и зависимости проверок см. в разделе «Проверки» README.md. При изменении структуры обнови только затронутые маршруты.
