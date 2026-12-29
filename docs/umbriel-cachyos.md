# Как попробовать Umbriel рядом с Biri и Plasma на CachyOS

Проверено 29 декабря 2026 года · CachyOS · Fish · SDDM

**Короткий маршрут.** На полностью обновлённой системе установи `umbriel`, проверь файлы и выйди из Biri. В SDDM слева внизу выбери **Umbriel**. Открой kitty через **Super+Enter**. Чтобы вернуться, нажми **Super+Esc → Enter** и в SDDM выбери **Niri**. Это твой Biri с Hoshira. Запасной вариант — **Plasma (Wayland)**.

**Пропусти `cachyos-umbriel-settings`.** Профиль с Noctalia и Luciole конфликтует с установленным `cachyos-kde-settings`. Оба объявляют `cachyos-desktop-settings` в `provides` и `conflicts`. См. рецепты CachyOS для [Umbriel](https://github.com/CachyOS/CachyOS-PKGBUILDS/blob/master/cachyos-umbriel-settings/PKGBUILD) и [KDE](https://github.com/CachyOS/CachyOS-PKGBUILDS/blob/master/cachyos-kde-settings/PKGBUILD). Откажись от операции, если предлагают удалить или заменить настройки KDE, Biri, Plasma, SDDM, Quickshell или действующие порталы.

## Первый вход и возврат

### 1. Подготовь систему в обычном сеансе

Сохрани работу. Держи под рукой [инструкцию для чёрного экрана](#если-экран-чёрный-или-нет-терминала) и запомни **Ctrl+Alt+F3** для аварийной консоли. Super — клавиша с логотипом Windows.

В конфигурации [SDDM](https://man.archlinux.org/man/sddm.conf.5.en) автовход выключен. В `[Autologin]` пусты `User` и `Session`, задано `Relogin=false`. Ничего менять не нужно. Если позднее включишь автовход, перед пробой убедись, что сможешь выбрать сеанс. При пустом `Session` возможен вход в последний сеанс, а с `Relogin=true` — повторный вход сразу после выхода.

Если только что полностью обновила CachyOS, переходи к проверке пакетов. Иначе сначала выполни обычное [полное обновление CachyOS](https://wiki.cachyos.org/configuration/post_install_setup/#updating-the-system) отдельно от эксперимента.

```fish
sudo pacman -Syu
```

Дождись успешного завершения. После обновления ядра или драйвера NVIDIA перезагрузись, выбери Niri и убедись, что Biri и Hoshira по-прежнему работают. После обновления Qt проверь также [совместимость Quickshell](session.md#установка-и-обновление). При ошибках остановись здесь. Не используй `pacman -Sy` отдельно от полного обновления.

```fish
pacman -Qq | grep -Ex 'umbriel|xdg-desktop-portal-umbriel'
pacman -Sp --needed --print-format '%r/%n %v' umbriel
```

Первый список должен быть пуст — сейчас оба пакета отсутствуют. Если появилось имя, запиши его, чтобы при откате сохранить этот пакет. Вторая команда [показывает план без установки](https://man.archlinux.org/man/pacman.8.en). Сейчас в нём семь пакетов, включая `umbriel`, `xdg-desktop-portal-umbriel` и `wlroots0.20`. Состав может измениться.

### 2. Установи и проверь до выхода из Niri

```fish
sudo pacman -S --needed umbriel
```

Перед подтверждением сравни список с планом. [Портал установится как зависимость](https://archlinux.org/packages/extra/x86_64/umbriel/). [Запись для SDDM](https://archlinux.org/packages/extra/x86_64/umbriel/files/) уже входит в пакет по пути `/usr/share/wayland-sessions/umbriel.desktop`. Это проверено и в [сборке CachyOS](#на-чём-основана-инструкция). Отдельный пакет сеанса, AUR, включение служб и настройка SDDM не нужны.

```fish
pacman -Q umbriel xdg-desktop-portal-umbriel
grep -HE '^(Name|Exec)=' /usr/share/wayland-sessions/{niri,plasma,umbriel}.desktop
command -v start-umbriel
command -v kitty
umbriel config validate
grep -E '^"Mod\+(Return|Escape)"' /usr/share/umbriel/config.toml
```

Если какая-либо проверка не прошла, пока оставайся в Niri.

- В первой строке вывода ожидается `umbriel 1.1.0-2.1` для CachyOS. Если версия изменилась, сверь сочетания с установленным примером.
- Видны три сеанса. У Niri осталось `Exec=niri-session`, у [Umbriel](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/data/umbriel.desktop) стоит `Exec=start-umbriel`. Должны найтись `/usr/bin/start-umbriel` и `/usr/bin/kitty`. Терминал kitty уже установлен.
- [Проверка конфигурации](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/src/main.cpp#L45-L93) без запуска рабочего стола показывает `config: ok (/usr/share/umbriel/config.toml)`. Последняя команда показывает `spawn kitty` и `session-quit`. Если путь другой, проверь сочетания и автозапуск в указанном файле, включая подключённые файлы. Не перезаписывай существующий профиль.

### 3. Войди в Umbriel

После установки Umbriel перезагрузка не нужна. Сохрани документы и **заверши сеанс**. В твоём Biri это **Ctrl+Alt+Delete** с подтверждением. Блокировка экрана оставит сеанс открытым.

В SDDM открой список **слева внизу**, выбери **Umbriel** и войди как обычно. Если пункта нет, вернись в Niri и повтори проверки шага 2. Не запускай второй композитор из терминала Biri. [Сценарий входа](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/data/start-umbriel.in) поддерживает Fish и сам запускает пользовательскую службу.

Если открылась [памятка клавиш](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/docs/user/getting-started.md#first-keys), закрой её любой клавишей. Пустой фон без панели допустим. Нажми **Super+Enter** для kitty. По [настройкам версии 1.1.0](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/examples/config.toml#L215-L231) одиночная Super и часть мультимедийных клавиш вызывают Noctalia, которой здесь нет.

```fish
echo "$XDG_CURRENT_DESKTOP" "$XDG_SESSION_TYPE"
umbriel outputs
```

Ожидай [`umbriel wayland`](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/src/server/server.cpp#L1060-L1067) и [ответ композитора](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/docs/user/ipc.md#queries) со списком выходов. Сверь оба подключённых дисплея, их разрешение и частоту. Проверь, что курсор и окна видны на обоих. На машине уже включён NVIDIA DRM modeset. Для первой пробы оставь [штатную синхронизацию NVIDIA](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/docs/user/configuration.md#nvidia-synchronization), параметры загрузки и драйвер как есть.

### 4. Вернись в Biri и Hoshira

Сохрани работу. Нажми **Super+Esc**, дождись **Quit Umbriel?** и нажми **Enter**. Если сочетание не сработало, из kitty внутри Umbriel можно вызвать тот же [запрос выхода](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/docs/user/actions.md) и [подтвердить его Enter](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/src/scene/quit_confirm.cpp#L171-L200).

```fish
umbriel msg session-quit
```

В SDDM **вручную выбери Niri перед вводом пароля**. Здесь [SDDM запоминает последний успешный вход](https://man.archlinux.org/man/sddm.conf.5.en) (`RememberLastSession=true`), поэтому может быть выбран Umbriel. После входа в Niri снова запомнится Niri.

Здесь `/usr/bin/niri`, `niri-session` и `niri.desktop` принадлежат `biri-git`. В `~/.config/niri/cfg/autostart.kdl` уже есть запуск Hoshira. После входа проверь [её службы](session.md#управление).

```fish
echo "$XDG_CURRENT_DESKTOP"
~/.local/bin/hoshira status
```

Ожидай `niri`, работающие ядро и интерфейс. Если оболочка не появилась, только внутри Niri проверь `~/.local/bin/hoshira doctor`. Если службы просто остановлены, запусти их через `~/.local/bin/hoshira start`. Если Niri не открывается, выбери Plasma (Wayland) в SDDM.

## Если экран чёрный или нет терминала

Сначала попробуй **Super+Enter**, затем **Super+Esc** и подтверждение выхода. Если сеанс завис, перейди в [текстовую консоль](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/src/server/server_keybinds.cpp#L48-L76) через **Ctrl+Alt+F3** или **Ctrl+Alt+F4**. Войди под той же учётной записью. При вводе пароля символы не отображаются.

```fish
systemctl --user status umbriel.service --no-pager
journalctl --user -b -u umbriel.service -n 50 --no-pager
```

Если [служба Umbriel](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/data/umbriel.service.in) работает или застряла при запуске и это твоя пробная сессия, [останови только её](https://man.archlinux.org/man/systemctl.1.en). Несохранённые данные её приложений могут пропасть.

```fish
systemctl --user stop umbriel.service
```

[Сценарий входа](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/data/start-umbriel.in) ждёт завершения службы. Если SDDM появился, выбери **Niri**. Если осталась консоль, проверь [список сеансов](https://man.archlinux.org/man/loginctl.1.en).

```fish
loginctl list-sessions
```

Если видишь `greeter` на `ttyN`, нажми Ctrl+Alt и функциональную клавишу с номером N. Например, для `tty2` это **Ctrl+Alt+F2**. Если зависший графический сеанс остался, укажи его **ID из столбца SESSION**, отдельно от номера консоли. Введи команду `read` одной строкой, ответь на вопрос и выполни проверку.

```fish
read -P 'ID зависшего сеанса Umbriel: ' probe_id
```

```fish
loginctl show-session "$probe_id" -p Name -p Class -p Type -p Desktop -p Service -p VTNr
```

Завершай сеанс только при совпадении всех признаков — твоя учётная запись, `Class=user`, `Type=wayland`, `Desktop` указывает на Umbriel, `VTNr` отличается от номера консоли. При сомнении остановись. Не завершай TTY, greeter, Niri или Plasma и не перезапускай SDDM.

```fish
if test -n "$probe_id"
    loginctl terminate-session "$probe_id"
end
```

Закрой вход в текстовой консоли командой `exit`, вернись в SDDM и выбери Niri. Если экран входа появился автоматически, после восстановления вернись в консоль через то же сочетание и выйди из неё. Для разбора сбоя есть [журнал Umbriel](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/docs/user/troubleshooting.md#logs) в `~/.cache/umbriel/umbriel.log`. Не публикуй журнал целиком без проверки личных данных.

## Если захочешь оставить Umbriel

### Личная конфигурация

Для первой пробы личный файл не нужен. Umbriel сам его не создаёт. [Порядок поиска](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/docs/user/configuration.md) здесь такой — `~/.config/umbriel/config.toml`, затем `/etc/xdg/umbriel/config.toml`, затем пакетный пример. Первых двух файлов при проверке нет. Для своих изменений скопируй пример только при отсутствии личного файла. Не переноси KDL из Niri и не редактируй системный файл.

```fish
mkdir -p ~/.config/umbriel
cp -i /usr/share/umbriel/config.toml ~/.config/umbriel/config.toml
umbriel config validate
```

Если программа предложит перезаписать файл, откажись. После копирования проверка должна показать путь к личному файлу. Большинство изменений применяются при сохранении, автозапуск — при следующем входе.

### Hoshira и Noctalia

[Umbriel работает самостоятельно](https://github.com/noctalia-dev/umbriel/tree/v1.1.0). Для теста оставь Hoshira в автозапуске Niri. Не добавляй Hoshira или Noctalia в общий XDG-автозапуск, Fish или общие службы. Если позже выберешь оболочку для Umbriel, запускай только одну и только в этом сеансе. Hoshira получает окна и рабочие пространства через [сокет Niri](architecture.md#экраны-и-niri) и меняет [пресет Niri/Biri](preset.md). Успешный вход в Umbriel не подтверждает совместимость этих функций.

### Порталы и демонстрация экрана

Сохрани установленные порталы GNOME, GTK, KDE и личный `~/.config/xdg-desktop-portal/niri-portals.conf`. В [пакет портала](https://archlinux.org/packages/extra/x86_64/xdg-desktop-portal-umbriel/files/) входит `/usr/share/xdg-desktop-portal/umbriel-portals.conf`. [Выбор зависит от рабочего стола](https://man.archlinux.org/man/portals.conf.5.en). В [профиле Umbriel](https://github.com/noctalia-dev/xdg-desktop-portal-umbriel/blob/v1.1.0/data/umbriel-portals.conf) для выбора файлов без Luciole предусмотрен GTK. Проверь открытие файла и демонстрацию экрана из браузера, затем повтори в Niri. При сбое смотри [диагностику порталов](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/docs/user/troubleshooting.md#screen-sharing-picker-missing-after-login).

## Необязательное удаление

Можно просто продолжать выбирать Niri. Для удаления сначала вернись в него. Шаги ниже рассчитаны на случай, когда **оба** пакета появились только при этой установке. Если портал был раньше, исключи его из обеих команд. Если сам Umbriel уже был, пропусти удаление.

```fish
pacman -Rp umbriel xdg-desktop-portal-umbriel
```

Убедись, что в списке только пакеты, добавленные на шаге 2.

```fish
sudo pacman -R umbriel xdg-desktop-portal-umbriel
```

[Обычный `-R`](https://man.archlinux.org/man/pacman.8.en) удаляет только названные пакеты. Если от них зависят другие программы, откажись от удаления. Общие библиотеки, личный каталог и полное обновление системы останутся. Пункт Umbriel должен исчезнуть при следующем открытии SDDM.

## На чём основана инструкция

В локальных базах на 29.12.2026 есть `cachyos-extra-v3/umbriel 1.1.0-2.1` и [`extra/umbriel 1.1.0-2`](https://archlinux.org/packages/extra/x86_64/umbriel/). По приоритету выбирается первый. Пакеты композитора и портала не объявляют конфликтов или замен. Для [архива композитора](https://cdn77.cachyos.org/repo/x86_64_v3/cachyos-extra-v3/umbriel-1.1.0-2.1-x86_64_v3.pkg.tar.zst) и [архива портала](https://download.cachyos.org/repo/x86_64_v3/cachyos-extra-v3/xdg-desktop-portal-umbriel-1.1.0-1.1-x86_64_v3.pkg.tar.zst) сверены SHA-256 с локальными базами и прочитано содержимое без установки.

Файл `/usr/share/umbriel/config.toml` побайтно совпал с [примером](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/examples/config.toml) из [релиза v1.1.0](https://github.com/noctalia-dev/umbriel/releases/tag/v1.1.0). В [ветке main на момент проверки](https://github.com/noctalia-dev/umbriel/blob/14b09b8e8231be075804a789e670290c999ccb80/meson.build#L1226-L1230) добавлена ссылка `start-umbriel-desktop`, которой нет в проверенном пакете. [В примере main](https://github.com/noctalia-dev/umbriel/blob/14b09b8e8231be075804a789e670290c999ccb80/examples/config.toml#L301-L317) также появились сочетания для снимков экрана. Для первого запуска ориентируйся на установленный файл и [документацию своей версии](https://github.com/noctalia-dev/umbriel/blob/v1.1.0/docs/user/installation.md#arch-linux).

Локально проверены файлы сеансов, тема и настройки SDDM, автозапуск Hoshira, наличие терминала, порталы и план зависимостей. Umbriel не устанавливался и не запускался. Реальный вход, работа клавиш и двух экранов на NVIDIA, демонстрация экрана, возврат через SDDM и восстановление через TTY требуют проверки на машине.
