# Имена и пути Hoshira Shell

Оболочка использует один профиль и одну команду `hoshira`. Старые имена не обрабатываются. [Подготовка профиля и откат](migration.md) выполняются отдельно от установки.

## Сборка и сеанс

| Область | Контракт |
|---|---|
| Проект | [tatarinovi/Hoshira](https://github.com/tatarinovi/Hoshira), пакет Cargo `hoshira`, исполняемый файл `~/.local/bin/hoshira` |
| Интерфейс | `~/.local/lib/hoshira/quickshell` и ссылка `~/.local/lib/hoshira/ui` на UI выбранного выпуска `current`. Ссылка `current/source` указывает на репозиторий для сборок |
| Помощники | `hoshira-motion`, `hoshira-magnifier`, `hoshira-alt-gate`, `hoshira-preview`. Состав зависит от выбранных функций |
| Службы пользователя | В `$XDG_CONFIG_HOME/systemd/user` устанавливаются `hoshira-core.service` и `hoshira-ui.service`. Обновление через интерфейс создаёт временную `hoshira-upgrade.service` |
| Связь с ядром | В `$XDG_RUNTIME_DIR` находятся `hoshira.sock` и `hoshira.lock`. Для передачи истории при перезапуске служат `hoshira.handover` и `hoshira.handover.lock` |
| Версии | [JSON IPC](ipc.md) v1, UI API 37, схема настроек v14. Перезагрузка QML через `hoshiraDev.reload` |
| Обновления | `sources.hoshira` в ответах CLI, `hoshira updates check hoshira` для проверки и `hoshira upgrade hoshira` для обновления |
| Окружение | Собственные переменные имеют префикс `HOSHIRA_`. Навыки проекта — `hoshira-development`, `hoshira-apps`, `hoshira-settings` |

## Профиль

Каждый путь ниже указан относительно соответствующего корня XDG. Если переменная не задана, действует каталог по умолчанию.

| Корень | По умолчанию | Содержимое |
|---|---|---|
| `XDG_CONFIG_HOME` | `~/.config` | `hoshira/config.json`, предыдущая версия `hoshira/config.bak`, при восстановлении повреждённый файл `hoshira/config.corrupt` |
| `XDG_STATE_HOME` | `~/.local/state` | `hoshira/launcher.json`, `hoshira/activity.json`, журналы `hoshira/integrations/<программа>/files.json` |
| `XDG_DATA_HOME` | `~/.local/share` | `hoshira/assistant`, `hoshira/tessdata`, `hoshira/translation`. Маркер управляемых пакетов перевода — `.hoshira` |
| `XDG_CACHE_HOME` | `~/.cache` | `hoshira/updates/v1.json`, `hoshira/thumbs-v1`, временные данные |

## Внешние интеграции

- [Терминал](terminal-theme.md) использует `kitty/hoshira.conf`, `fish/conf.d/hoshira-colors.fish`, `palettes.hoshira` для Starship и `btop/themes/Hoshira.theme`. У Fastfetch поле `preferences.integrations.logo` принимает `hoshira`, `system` или `none`. Десять рисунков лежат в `fastfetch/hoshira/0.txt` … `9.txt`.
- Темы программ хранятся в `zed/themes/hoshira.json` и `strata/themes/hoshira.toml`. Файл `wireplumber/wireplumber.conf.d/90-hoshira-audio.conf` содержит заголовок `# Hoshira audio v1` с контрольной суммой.
- [Правила Niri и Biri](preset.md) учитывают заголовок `^Настройки Hoshira$`, слои `hoshira-*`, команды помощников и подключаемые KDL. Резервные копии имеют суффикс `.kdl.hoshira-backup`.
- Для CalDAV в Secret Service используются `application=hoshira-calendar` и `account`, для учёта OpenRouter — `service=hoshira` и `account=openrouter`. Для провайдеров ИИ используются `application=hoshira-ai` и `endpoint`.
- Видеозаписи по умолчанию попадают в `Videos/Hoshira`. Имена создаваемых файлов начинаются с `Hoshira-`. Существующие снимки и записи остаются на месте.
- Отдельная установка темы SDDM использует `/usr/share/sddm/themes/hoshira`, `/var/lib/hoshira-login/share` и `/etc/sddm.conf.d/90-hoshira.conf`. Установщик пользовательской сессии не изменяет эти пути. Имена сторонних служб, например `yandex-music.service`, сохраняются.
