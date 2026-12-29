---
name: hoshira-settings
description: Найти, прочитать или изменить параметры установленной оболочки Hoshira в личном профиле. Панели, остров, часы, уведомления, обои, оформление, буфер, таймеры, OSD, игра, ИИ и диагностика. Используй для настройки рабочего стола без правок исходников.
---

# Настройки оболочки

Проверь доступность CLI и состав команд через `command -v hoshira` и `hoshira --json help | jq -r '.commands[].usage'`. Работай от пользователя графического сеанса. После установки через tools/install-session CLI находится в `~/.local/bin/hoshira`. Ядро хранит состояние в `${XDG_CONFIG_HOME:-$HOME/.config}/hoshira/config.json` и предыдущую версию в `config.bak`. Пиши через CLI, чтобы ядро проверило данные и обновило все экраны.

## Найти ключ

`hoshira --json config get | jq '.config | keys, (.preferences | keys)'` показывает имена без личных значений. Читай только нужную ветку.

| Область | Поля |
|---|---|
| Верхний уровень | show_seconds, do_not_disturb, panel_style, layouts, fonts, surface_opacity, wallpapers, overview_blur, ai_usage_minutes, ai_usage_percent |
| preferences · вид | theme_mode, theme, accent, tint, auto_accent, auto_tint, spacing, radius, text_size, motion |
| preferences · рабочий стол | island, weather_city, widgets, gallery_folder, primary_output, switcher, magnifier, osd |
| preferences · поведение | banner_seconds, notice_rules, clipboard_history, privacy, game_mode, mic_ducking, shot_color, shot_weight |
| preferences · простой | idle_lock_minutes, idle_screen_minutes, idle_sleep_minutes |
| preferences · ИИ | opencode_model, ai_usage_enabled, ai_chatgpt, ai_openrouter |

Имена и ограничения сверяй с установленной CLI и при необходимости с разделом параметра в `docs/ipc.md`. Для сочетаний и окон используй biri-settings, для синхронизации приложений — hoshira-apps.

## Применить и проверить

Пример для запроса о длительности всплывающего уведомления в пять секунд. Сначала сохрани старое значение, пропусти запись, если оно уже совпадает.

```bash
old=$(hoshira --json config get | jq -er 'select(.ok) | .config.preferences.banner_seconds')
hoshira --json config set preferences '{"banner_seconds":5}' | jq -e '.ok'
hoshira --json config get | jq -e '.ok and .config.preferences.banner_seconds == 5'
```

Для верхнего уровня используй, например, `hoshira --json config set show_seconds true`. Строки передавай как JSON через `jq -Rn --arg s "$value" '$s'`. В preferences передавай только изменяемые поля. Перед заменой массива сохрани остальные элементы. Проверяй код выхода и `.ok`, при ошибке смотри `.error`. Для отката верни прежнее значение той же командой, предварительно исключив параллельное изменение.

Обычные правки действуют сразу. Если изменений не видно, проверь `hoshira --json status`, `hoshira --json doctor` и переопределения монитора. Не перезапускай оболочку для обычной записи. Не выводи приватные конфиги, ключи или историю целиком.

Пути `docs/` указаны от корня исходников Hoshira. Если исходники доступны через установку, найди корень по `readlink -f "$HOME/.local/lib/hoshira/ui"`, поднявшись на каталог выше.
