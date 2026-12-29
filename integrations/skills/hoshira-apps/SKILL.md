---
name: hoshira-apps
description: Настроить пользовательские интеграции Hoshira, цвета и шрифты Kitty, Fastfetch, Fish, Starship, bat, btop, Zed и Strata. Определить владельца настройки, сменить диалог выбора файлов XDG в Zen и проверить применение.
---

# Приложения и порталы

Для стандартной установки пути ниже относительно `${XDG_CONFIG_HOME:-$HOME/.config}`. Проверь `hoshira --json config get | jq '.config.preferences.integrations'` и `hoshira --json integrations list`. Отличай наличие программы от включённой синхронизации.

| Программа | Основные настройки | Что обновляет Hoshira |
|---|---|---|
| Kitty | kitty/kitty.conf | подключённый kitty/hoshira.conf |
| Fish | fish/config.fish | fish/conf.d/hoshira-colors.fish, подключение ~/.local/lib/hoshira/hoshira.fish |
| Starship | starship.toml или STARSHIP_CONFIG | палитра hoshira |
| Fastfetch | fastfetch/config.jsonc | цвета и логотип |
| bat, btop | bat/config, btop/btop.conf | тема, btop/themes/Hoshira.theme |
| Zed | zed/settings.json | тема zed/themes/hoshira.json |
| Strata | strata/settings.toml | тема strata/themes/hoshira.toml |

Для выбранной программы сначала проверь план, например `hoshira --json integrations preview kitty`. Если запросили включение Kitty, выполни `hoshira --json config set preferences '{"integrations":{"kitty":true}}'`, перечитай ключ и проверь include. Оболочка синхронизирует оформление автоматически. Команда `hoshira --json integrations sync` применяет все включённые интеграции. Не запускай её ради проверки одного файла.

Меняй параметры генератора через Hoshira. Пользовательские сочетания и формат приглашения меняй в основном файле с резервной копией, сохраняя генерируемые блоки. Сверь изменения после синхронизации. Fish проверяй через `fish -n` с путём файла, Starship в новом приглашении, Fastfetch при новом запуске. Подробности в `docs/terminal-theme.md`.

## Кнопка «Обзор»

- Проверяй выбор файлов отдельно от ассоциации inode/directory и темы Strata. Проверь XDG_CURRENT_DESKTOP, xdg-desktop-portal/niri-portals.conf и xdg-desktop-portal/portals.conf. Для Strata первым в org.freedesktop.impl.portal.FileChooser поставь strata, сохрани прежние резервные варианты. Остальные интерфейсы сохраняй.
- Штатные команды `strata --install-portal` и `strata --uninstall-portal` меняют пользовательские файлы и перезапускают портал. Проверь активные демонстрации перед изменением. Детали в /usr/share/doc/strata-bin/portal-file-chooser.md.
- Найди активный профиль Zen через about:profiles или zen/profiles.ini. В about:config параметр `widget.use-xdg-desktop-portal.file-picker` равен 1 для принудительного портала. Проверь user.js активного профиля, он задаёт параметр при запуске. Не перезаписывай prefs.js работающего браузера.
- Проверь через «Обзор», затем `niri msg --json windows | jq '.[] | select(.app_id=="io.github.lgse.Strata.FileChooser") | {app_id,is_floating}'`. Для плавающего диалога правило относится только к FileChooser. Обычный менеджер имеет app_id io.github.lgse.Strata.

Пути `docs/` указаны от корня исходников Hoshira. Если исходники доступны через установку, найди корень по `readlink -f "$HOME/.local/lib/hoshira/ui"`, поднявшись на каталог выше.
