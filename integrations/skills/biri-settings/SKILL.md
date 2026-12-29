---
name: biri-settings
description: Настроить Biri или Niri в текущем профиле Hoshira. Горячие клавиши, ввод, раскладки, автозапуск, рабочие столы, плавающие окна, рамки, эффекты и мониторы. Найти нужный include KDL, безопасно применить и проверить изменение.
---

# Biri и Niri

Проверь доступность `niri` в PATH. Проверь `hoshira --json effects detect`, переменную NIRI_CONFIG и фактические include основного файла `${XDG_CONFIG_HOME:-$HOME/.config}/niri/config.kdl`. В таблице приведён пример структуры относительно каталога конфигурации. Не создавай отсутствующие include без проверки. Сверяй с полем file соответствующего preset.

| Что менять | Где искать | Раздел preset |
|---|---|---|
| Сочетания и запуск по клавише | cfg/keybinds.kdl | shortcuts |
| Клавиатура, мышь, тачпад | cfg/input.kdl | input |
| Запуск при входе | cfg/autostart.kdl | autostart |
| Имена столов и привязка к выходу | config.kdl | workspaces |
| Условия и размещение новых окон | cfg/window-rules.kdl, также правила в cfg/layout.kdl | rules |
| Отступы, фокус, тени и границы | cfg/layout.kdl | geometry |

## Обычная правка

1. Прочитай `hoshira --json preset geometry`. В ответе file, revision и value. Проверь старое значение. Для другой секции прочитай её собственную ревизию.
2. Если запрошен отступ 12, получи ревизию через `revision=$(hoshira --json preset geometry | jq -er 'select(.ok) | .revision')` и выполни `hoshira --json preset geometry "$revision" '{"gaps":12}'`. Проверь ok, перечитай value. При конфликте перечитай файл и сравни правки. Примеры остальных запросов в `docs/preset.md`.
3. Для правил возьми точный app_id из `niri msg --json windows | jq '.[] | {id,app_id,is_floating}'`. Сохраняй составные matches и excludes, переданные массивы заменяются целиком. Проверь на новом окне. Автозапуск выполняется при входе, сочетание по нажатию, правило при открытии подходящих окон. Не дублируй их.

## Особые случаи

- Выходы в cfg/layout.kdl. Сначала `hoshira --json displays list` и `niri msg --json outputs`. Для режима и позиции используй предпросмотр с подтверждением в настройках Hoshira. Яркость отдельно через `hoshira --json brightness`, затем `hoshira --json brightness ID LEVEL` для выбранного дисплея.
- Анимации композитора в cfg/animation.kdl. Эффекты Biri через `hoshira --json effects get`. Палитру рамки может задавать preferences.integrations.frame. Лупа и Alt+Tab используют preferences.magnifier и preferences.switcher, проверь также подключённые KDL.
- Если preset не поддерживает параметр, скопируй дерево конфигурации в приватный временный каталог, сохрани относительные include. Проверь копию командой `niri validate -c "$tmp/niri/config.kdl"`. Перед переносом сравни оригинал с начальной версией, сделай резервную копию изменяемого файла. Перенеси только проверенный файл, повтори проверку активного конфига. Biri следит за файлами. При ошибке верни свою правку из копии, сохрани чужие изменения.

Пути `docs/` указаны от корня исходников Hoshira. Если исходники доступны через установку, найди корень по `readlink -f "$HOME/.local/lib/hoshira/ui"`, поднявшись на каталог выше.
