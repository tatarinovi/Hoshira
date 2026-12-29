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

## Снимок и переход

Закрой важные диалоги. В терминале текущей Wayland-сессии останови оболочку командой `~/.local/bin/sorae stop`. Убедись, что обе службы остановлены. Сохрани путь снимка вне Git. При любой ошибке прерви переход.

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
  test ! -e "$bin/hoshira" && test ! -L "$bin/hoshira" || exit 1
  cp -a "$bin/sorae" "$save/cli"
  cp -a "$lib" "$save/lib"
  cp -a "$units"/sorae-{core,ui}.service "$save/"
  for path in "$cfg" "${XDG_STATE_HOME:-$HOME/.local/state}" "${XDG_DATA_HOME:-$HOME/.local/share}"; do
    if test -d "$path/sorae"; then cp -a --parents "$path/sorae" "$save"; fi
  done
  tools/install-session "$lib/quickshell"
  "$bin/hoshira" start
)
```

Проверь `hoshira status`, `hoshira doctor`, сравни `hoshira --json config get` и `sorae --json config get`. Проверь настройки, историю запусков, Наоми и горячие клавиши. В старом правиле Niri для окна настроек перенеси регулярное выражение из [примера](../integrations/niri/sorae.kdl). Проверь `hoshira rebuild`, повторное подключение UI, stop/start и новый вход. Для Fastfetch проверь предпросмотр интеграции и примени её через настройки. Существующие файлы установщик не перегенерирует.

Автообновление доступно только из чистой main с новым официальным origin. Для старого клона после проверки адреса можно выполнить `git remote set-url origin https://github.com/tatarinovi/Hoshira.git`. Для SSH используй `git@github.com:tatarinovi/Hoshira.git`. Не меняй origin форка.

## Откат

В том же Bash с переменными выше проверь путь save. При ошибке запуска вместо CLI останови службы через systemctl. Сохрани текущие файлы на случай повторной проверки.

```bash
(
  set -eu
  test -f "$save/cli"
  test -d "$save/lib/ui"
  systemctl --user stop sorae-ui.service sorae-core.service
  current=$(mktemp -d "$save/after.XXXXXXXX")
  if [[ $(readlink "$bin/hoshira" || :) == sorae ]]; then mv "$bin/hoshira" "$current/"; fi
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

Снимок пользовательских данных нужен для сравнения. Откат оставляет актуальные данные на месте, чтобы не потерять изменения после перехода. Если вручную менял правило Niri, верни его или оставь вариант для обоих заголовков.
