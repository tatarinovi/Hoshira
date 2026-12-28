# Командная строка Sorae

`sorae [--human | --json] КОМАНДА [АРГУМЕНТЫ]`

## Выбор формата

| Куда направлен stdout | По умолчанию | Пример |
| --- | --- | --- |
| Терминал или псевдотерминал | Русский текст | `sorae doctor` |
| Канал, файл или процесс Quickshell | Один объект JSON на строку | `sorae config get >config-response.json` |

Режим определяется по **stdout**. Отдельно можно указать один флаг перед командой. `--human` удобен, когда нужно прочитать текст через `less` или `head`. `--json` закрепляет машинный формат даже в терминале. Аргументы после команды принадлежат самой команде. Для совместимости `help --json` всегда возвращает JSON.

Если старый скрипт запускает CLI в псевдотерминале, добавьте `--json`. В сценариях, которым нужна текстовая справка в файле, укажите `--human help`. Новых требований к ядру нет. [IPC v1](ipc.md) и API интерфейса 12 не менялись.

## В терминале

```bash
sorae help
sorae --human help | head -14
sorae doctor
sorae config get
sorae config set show_seconds true
sorae config set preferences '{"game_mode":"auto"}'
sorae game
sorae updates status
sorae models list
```

Справка работает без ядра. `doctor` показывает версии API, доступность служб и утилит, связь с Niri и версии Qt. При отсутствии ядра локальная часть диагностики остаётся доступной.

`config get` показывает редактируемые настройки. Имена ключей и значения JSON сохранены для повторного использования. `config set` принимает JSON в одном аргументе и показывает подтверждённые значения запрошенных ключей. Для проверки всей конфигурации после изменения используйте `config get`.

`game` различает выбранный режим и фактическую активность. `updates status` читает кэш без обращения в сеть и показывает результат для каждого источника. `models list` перечисляет локальные языковые модели, их размеры и состояние. Для прочих обычных команд выводятся поля ответа с исходными именами и вложенными значениями.

## Скрипты и агенты

```bash
sorae --json help | jq -r '.commands[].usage'
sorae --json doctor | jq '.compatibility, .environment.tools'
sorae --json config get | jq '.config.preferences.game_mode'
sorae --json updates status | jq '.sources | map_values(.state)'
printf '%s\n' 'Hello!' | sorae --json translate en_ru
```

Для перевода нужна установленная модель. Опции формата не меняют способ ввода. Секреты для `rawline key` по-прежнему передаются через stdin. Для разбора JSON читайте только stdout и держите stderr отдельно.

У обычных команд код выхода 0 означает успех, 1 означает ошибку. Ответ с ошибкой тоже идёт в stdout. Например, `sorae --json config set show_seconds hello` возвращает `ok: false` с кодом `invalid_json`, поскольку значение не является JSON. Проверяйте код завершения и поле `ok`. У проверки обновлений возможен частичный успех. Дополнительно проверяйте поля `state`, `stale` и `error` каждого источника.

```bash
if response=$(sorae --json config get); then
    printf '%s\n' "$response" | jq '.config.show_seconds'
else
    printf '%s\n' "$response" | jq -r '.error | [.code, .message] | join(" — ")' >&2
    exit 1
fi
```

[Обновление](updates-page.md) через `upgrade` сохраняет интерактивные запросы и требует терминал. При явном `--json` вывод дочерних утилит направляется в stderr. Выбор формата не подтверждает установку. Для запуска после подтверждения в настройках предусмотрен отдельный режим `--gui`.

## Потоки и служебные протоколы

Команды ниже сохраняют собственные протоколы и коды завершения при любом флаге формата.

- `assistant` и `assistant resume` обмениваются событиями JSONL. `assistant-shell` использует отдельный ответ с полями `success` и `text`.
- `clipboard watch`, `displays preview`, `displays guard`, `capture freeze`, `capture record` и `capture record-region` могут выводить промежуточные события до итогового ответа.
- `spectrum SINK` передаёт аудиоданные, а `spectrum` читает их из stdin и выводит кадры спектра.
- `core` работает до завершения процесса. Для запросов к запущенному ядру служит [Unix-сокет](ipc.md).

## Проверка

После `cargo build --locked` запустите `bash tests/cli.sh`. Тест использует временный профиль, локальный сокет, псевдотерминал и подмены внешних программ. Требуются Python 3, jq и script из util-linux.
