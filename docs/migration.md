# Переход на Hoshira Shell на одном ПК

При первом переходе нужен установщик. Один rebuild не создаст команду hoshira. Данные и формат IPC остаются прежними. [Карта совместимости](legacy-names.md).

## Подготовка

В старом каталоге запиши вывод `git status --short --branch`, `git log -1 --oneline` и `git remote -v`. Не сбрасывай изменения. Для проверки PR клонируй в новый постоянный каталог. Локальные правки в него не попадут. Сохрани старый каталог, он нужен для отката UI. После слияния в main убери флаг выбора ветки при клонировании.

```bash
git clone --branch rebrand/hoshira-shell https://github.com/tatarinovi/Hoshira.git "$HOME/Hoshira-review" &&
cd "$HOME/Hoshira-review" &&
cargo build --release --locked
```

Дальше используй Bash в каталоге новой сборки. Проверь `readlink -f ~/.local/lib/sorae/ui` и `type -a hoshira`. Если уже есть чужая команда, сначала разбери конфликт. При запуске только через ./dev run останови его Ctrl+C и следуй [чистой установке](session.md). Следующие шаги рассчитаны на старую установку с двумя штатными службами и без файла hoshira.

Сравни версии старого и нового UI до остановки. Если в старом каталоге есть локальные изменения или коммиты, после переключения они перестанут действовать. Реши, какие функции нужно сохранить.

### Сочетания клавиш и интеграции

1. Запиши старый путь из `readlink -f "$HOME/.local/lib/sorae/ui"` и новый из `readlink -f "$PWD/ui"`. Проверь основной файл Niri и подключённые KDL, включая `cfg/keybinds.kdl`. Учитывай `NIRI_CONFIG`, если он задан.
2. Для команд `quickshell ipc -p` с прежним путём подставь в **копии** новый абсолютный путь. Проверь `launcher toggle` и `media toggle|next|previous`. Quickshell 0.3.2 ищет экземпляр по пути. Сама ссылка `~/.local/lib/sorae/ui` в аргументе `-p` может не совпасть с путём запущенного экземпляра. Привязки через CLI `sorae` оставь без изменений.
3. В существующем правиле настроек укажи `match title="^Настройки (Sorae|Hoshira)$"` из [примера](../integrations/niri/sorae.kdl). Проверь копию всего пресета командой `niri validate -c /путь/к/копии/config.kdl`. Не запускай с ней второй сеанс.
4. Если включена интеграция Fastfetch, проверь `./target/release/sorae --json integrations preview fastfetch` при работающем ядре. Установщик не меняет настройки приложений. После запуска UI синхронизирует включённые интеграции автоматически, включая [созвездия Fastfetch](terminal-theme.md#созвездия-fastfetch) при выборе логотипа `sorae`. Сохрани затрагиваемые файлы до запуска нового UI.

## Снимок и переход

Заверши запись экрана и закрой важные диалоги. При остановке пропадут уведомления и содержимое истории буфера в памяти. Дождись завершения rebuild и upgrade. В терминале текущей Wayland-сессии останови оболочку командой `~/.local/bin/sorae stop`. Убедись, что обе службы остановлены. Сохрани путь снимка вне Git. При любой ошибке прерви переход.

```bash
bin=$HOME/.local/bin
lib=$HOME/.local/lib/sorae
cfg=${XDG_CONFIG_HOME:-$HOME/.config}
units=$cfg/systemd/user
save=$(mktemp -d "$HOME/hoshira-backup.XXXXXXXX")
printf '%s\n' "$save"
(
  set -eu
  test -d "$save"
  for service in sorae-{core,ui}.service; do
    test "$(systemctl --user show -p ActiveState --value "$service")" = inactive
  done
  test -x "$bin/sorae" && test ! -L "$bin/sorae" || exit 1
  test -L "$lib/ui" && test -d "$lib/ui" || exit 1
  test ! -e "$bin/hoshira" && test ! -L "$bin/hoshira" || exit 1
  cp -a "$bin/sorae" "$save/cli"
  cp -a "$lib" "$save/lib"
  cp -a "$units"/sorae-{core,ui}.service "$save/"
  for path in "$cfg" "${XDG_STATE_HOME:-$HOME/.local/state}" "${XDG_DATA_HOME:-$HOME/.local/share}"; do
    if test -d "$path/sorae"; then cp -a --parents "$path/sorae" "$save"; fi
  done
  # Для нестандартного NIRI_CONFIG сохрани фактическое дерево пресета отдельно.
  for path in "$cfg/niri" "$cfg/fastfetch/config.jsonc" "$cfg/fastfetch/hoshira"; do
    if test -e "$path"; then cp -a --parents "$path" "$save"; fi
  done
  cmp "$bin/sorae" "$save/cli"
  test "$(readlink "$save/lib/ui")" = "$(readlink "$lib/ui")"
  tools/install-session "$lib/quickshell"
  test "$bin/hoshira" -ef "$bin/sorae"
  test "$(readlink -f "$lib/ui")" = "$(readlink -f "$PWD/ui")"
  "$bin/hoshira" start
)
```

Проверь `hoshira status` и `hoshira doctor`. Дождись активности обеих служб, совпадения API и подключения интерфейса. Сравни поле `config` ответов `hoshira --json config get` и `sorae --json config get` без вывода значений. Проверь историю запусков, Наоми, настройки и Fastfetch. Если интеграция выключена, включай её только по желанию после предпросмотра.

Перед переносом подготовленных изменений Niri сверь исходные файлы со снимком. Перенеси только проверенные изменения и повтори `niri validate` для рабочего пресета. Проверь Alt+Space, медиаклавиши и окно настроек. При ошибке верни прежние строки. Проверь `hoshira rebuild`, переподключение UI, stop/start и следующий обычный вход в сеанс.

Автообновление доступно только из чистой main с новым официальным origin. Для старого клона после проверки адреса можно выполнить `git remote set-url origin https://github.com/tatarinovi/Hoshira.git`. Для SSH используй `git@github.com:tatarinovi/Hoshira.git`. Не меняй origin форка.

## Откат

В том же Bash с переменными выше проверь путь save. При ошибке запуска вместо CLI останови службы через systemctl. Сохрани текущие файлы на случай повторной проверки.

```bash
(
  set -eu
  test -x "$save/cli"
  test -d "$save/lib/ui"
  test -f "$save/sorae-core.service" && test -f "$save/sorae-ui.service" || exit 1
  if [[ -e $bin/hoshira || -L $bin/hoshira ]]; then
    IFS= read -r -d '' target < <(readlink -z -- "$bin/hoshira")
    test "$target" = sorae
  fi
  systemctl --user stop sorae-ui.service sorae-core.service
  current=$(mktemp -d "$save/after.XXXXXXXX")
  if [[ -L $bin/hoshira ]]; then mv "$bin/hoshira" "$current/"; fi
  cp -a "$units"/sorae-{core,ui}.service "$current/"
  mv "$bin/sorae" "$current/cli"
  mv "$lib" "$current/lib"
  cp -a "$save/cli" "$bin/sorae"
  cp -a "$save/lib" "$lib"
  cp -a "$save"/sorae-{core,ui}.service "$units/"
  systemctl --user daemon-reload
  "$bin/sorae" start
  "$bin/sorae" status
)
```

Снимок пользовательских данных нужен для сравнения. Откат оставляет актуальные данные на месте, чтобы не потерять изменения после перехода. В привязках `quickshell ipc -p` верни старый абсолютный путь к UI и проверь пресет. Правило для обоих заголовков можно оставить. Сверяй изменения со снимком, чтобы не затереть более поздние правки. После подключения UI проверь горячие клавиши и синхронизацию Fastfetch.
