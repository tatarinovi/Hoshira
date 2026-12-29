# Где ещё используется Sorae

Инвентаризация для второго этапа на одном ПК. Сейчас эти имена связывают новую оболочку со старой установкой. [Первый переход и откат](migration.md) не требуют переименовывать их вручную.

| Область | Где искать | Что переносить вместе |
|---|---|---|
| Сборка и CLI | Cargo.toml, Cargo.lock, dev, tools/install-session, src/rebuild.rs, src/upgrade.rs | Бинарники sorae и sorae-magnifier, пути target, обычный файл ~/.local/bin/sorae, ссылка hoshira, проверка inode, блокировка, временные файлы и откат |
| Сеанс | integrations/systemd, src/session.rs, src/diagnostics.rs, tools/vm | sorae-core.service, sorae-ui.service, sorae-upgrade.service, drop-in и пользовательский автозапуск, ~/.local/lib/sorae с UI и Quickshell |
| IPC | src/ipc.rs, src/ipc/handover.rs, ui/services/CoreLink.qml, ui/services/DevReload.qml | sorae.sock, sorae.lock, sorae.handover в XDG_RUNTIME_DIR, soraeDev, клиенты и ExecReload. Не копировать живые сокеты |
| Настройки и данные | src/config.rs, activity.rs, launcher.rs, assistant.rs, integrations.rs, updates.rs, thumbnails.rs | Подкаталоги sorae в XDG_CONFIG_HOME, XDG_STATE_HOME, XDG_DATA_HOME и XDG_CACHE_HOME. Сверить config.json, activity.json, launcher.json, assistant, integrations, updates и thumbs-v1. Сохранить права |
| Ключи и протокол | src/help.rs, src/updates.rs, src/upgrade.rs, src/integrations.rs, ui/settings, ui/services | Источник обновлений и цель upgrade `sorae`, значение logo, objectName upgradeSorae, переменные SORAE_*. Изменять с чтением прежних значений и тестами |
| Программы | src/integrations/, integrations/sorae.fish, src/audio.rs | kitty/sorae.conf, fish/conf.d/sorae-colors.fish, palettes.sorae, btop/themes/Sorae.theme, zed/themes/sorae.json, strata/themes/sorae.toml, 90-sorae-audio.conf. Сверить селекторы тем, маркеры, резервные копии и контрольные суммы управляемых файлов |
| Рабочий стол | integrations/niri, biri, motion, switcher, src/preset*, src/displays.rs, ui/layout | spawn, include, *.sorae-backup, маркеры KDL, помощники, пространства имён слоёв от sorae-wallpaper до sorae-naomi. Менять правила одновременно с клиентами |
| Дополнительные компоненты | integrations/sddm, yandex, skills, tools/install-*, ui/services/caldav_worker.py | Theme-Id, системные пути, сервисы, ключи Secret Service sorae-calendar, имена навыков. Для секретов проверить доступ без вывода значений |
| Снимки и видео | src/capture.rs, src/capture/compress.rs | Videos/Sorae, префикс Sorae-. Старые записи не переносить автоматически |
| Разработка | .github/workflows, .agents, AGENTS.md, tests, docs, tools | Артефакты, пути CI, тестовый пользователь, имена фикстур и примеры команд |

## Воспроизводимый список

Из корня репозитория получи точные строки и имена файлов текущего дерева. Содержимое этого документа исключено. Просматривай результаты локально.

```bash
git grep -nIi sorae -- . ':(exclude)docs/legacy-names.md'
git ls-files | grep -i sorae
git remote -v
type -a sorae hoshira
systemctl --user list-unit-files 'sorae*'
systemctl --user cat sorae-core.service sorae-ui.service
for root in "${XDG_CONFIG_HOME:-$HOME/.config}" "${XDG_STATE_HOME:-$HOME/.local/state}" \
            "${XDG_DATA_HOME:-$HOME/.local/share}" "${XDG_CACHE_HOME:-$HOME/.cache}" \
            "$HOME/.local/bin" "$HOME/.local/lib"; do
  if test -d "$root"; then find "$root" -iname '*sorae*' -print; fi
done
```

Отдельно проверь свои скрипты, бинды и конфиги вне репозитория. Поиск по имени файла не находит команды внутри config.kdl. Не публикуй дампы своего профиля.

## Порядок окончательного перехода

1. Сохрани снимок, проверь откат и зафиксируй фактические пути на ПК. Если есть два профиля, сравни их вручную до копирования.
2. В отдельной ветке согласованно поменяй сборку, обычный файл hoshira, rebuild, upgrade, установщик, службы, сокет и клиентов. Проверь чистую установку и обновление с копии данных.
3. Останови обе службы. Скопируй профиль с правами, сравни файлы, перенеси настройки интеграций и привязки. Оставь исходники и старые данные для отката.
4. После повторного входа проверь единственный процесс ядра, doctor, IPC, rebuild, историю, темы, Fastfetch, календарь, Наоми и запуск с клавиатуры. Только после этого убирай переходную команду и старые ссылки из активной конфигурации.

История Git сохраняется. Лицензии, атрибуция Nayori, iNiR и Ryoku, исходные описания ресурсов и tools/naomi-2d/concepts/Naomi-Sorae.png, исторические замеры и тесты миграции могут содержать прежнее имя. Критерий завершения — отсутствие зависимости действующей установки от прежних идентификаторов.
