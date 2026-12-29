# Правила окон Niri и Biri для Hoshira

28 декабря 2026 года в пользовательском профиле применены правила Steam, Bitwarden, Sakura и NGate. Это локальные настройки, установщик их не добавляет. Следующими кандидатами будут видео поверх окон и небольшие системные утилиты. Правила приватности стоит включать по выбору пользователя.

## 1. Уведомления Steam

Добавить в конец `cfg/window-rules.kdl` после общих правил. Отступ 12 логических пикселей отсчитывается от правого нижнего угла рабочей области с учётом зарезервированного места панелей. При другом расположении баннеров можно поменять угол. Жёсткой привязки к конкретному монитору нет. [Документация Niri о позиционировании](https://niri-wm.github.io/niri/Configuration:-Window-Rules.html#default-floating-position).

```kdl
window-rule {
    match app-id="^steam$" title="^notificationtoasts_"
    open-floating true
    open-focused false
    default-floating-position x=12 y=12 relative-to="bottom-right"
    focus-ring { off; }
    border { off; }
}
```

Оба условия в одной строке обязательны. Всплывающее окно должно принадлежать Steam и иметь служебный префикс заголовка. Библиотека, чат, друзья и игры сохранят обычное размещение, если их заголовки не используют этот префикс. Вариант отключает автоматический фокус при открытии. Если приложение отдельно запрашивает активацию, дополнительный вариант для проверки в этом же блоке — `on-xdg-activate "ignore"`. [Фокус и запросы активации](https://niri-wm.github.io/niri/Configuration:-Window-Rules.html#on-xdg-activate).

Steam показывает собственные уведомления отдельными окнами. Эту схему описывает [Niri](https://niri-wm.github.io/niri/Application-Issues.html#steam). Похожее размещение используют [iNiR](https://github.com/snowarch/iNiR/blob/bf81547cc7a32647b3c70413cd02b5e53b5e751b/defaults/niri/config.d/30-window-rules.kdl#L62-L67) и [Dux Shell](https://github.com/duxlabs-dev/dux-shell/blob/76e9e2cadc281058c001078680dc89eb7e633ccb/core/internal/config/embedded/niri.kdl#L178-L182). Их более строгий шаблон можно записать как `^notificationtoasts_[0-9]+_desktop$`. Для действующей автоширины Hoshira лучше простой префикс, причину см. ниже.

Правило работает с управляемым окном, в том числе переданным через [xwayland-satellite](https://niri-wm.github.io/niri/Xwayland.html). Оно не перемещает внутриигровой оверлей, содержимое другого окна или уведомление, доставленное через системную службу. Выбранный угол статичен. Синхронизация с перестановкой значка уведомлений Hoshira и общая очередь баннеров потребуют отдельной интеграции. Если Steam присваивает заголовок слишком поздно, начальные параметры могут не примениться. Проверять на новой плашке с открытым чатом и активным редактором на втором мониторе.

## 2. Bitwarden и автоширина

Плавающие окна не участвуют в расчёте колонок. Для остальных окон [планировщик Hoshira](../src/niri/auto_width.rs#L180-L298) понимает точные строки, префиксы, суффиксы и простые подстроки. При сложном регулярном выражении он осторожно исключает из перерасчёта все колонки с возможным совпадением. Это относится даже к правилам оформления с `match`.

В исходном профиле условие `(?i)^bitwarden$` при включённой автоширине может помешать перерасчёту **всех** колонок. Строгий цифровой шаблон Steam ограничивает перерасчёт всех окон Steam, хотя сам композитор правильно отличает уведомления. Для Bitwarden предлагается **заменить** имеющееся правило. Добавление второго правила при сохранении старого оставит проблему.

```kdl
window-rule {
    match app-id="^bitwarden$"
    match app-id="^Bitwarden$"
    open-floating true
}
```

Две строки `match` означают альтернативы. Охвачены две формы регистра. На перспективу стоит научить автоширину сопоставлять простые регистронезависимые литералы и исключать несовпадение по фиксированному началу более сложных выражений.

### Sakura и NGate

Для этих приложений подтверждены точные идентификаторы. У Sakura проверен app-id открытого окна в Biri, у графического клиента NGate — WM_CLASS в X11. Проверка не затрагивала подключение.

```kdl
window-rule {
    match app-id="^NGateClient$"
    open-floating true
}

window-rule {
    match app-id="^Агент САКУРА$"
    open-floating true
}
```

## 3. Видео и утилиты

Для Zen и Firefox предлагаю окно 480 × 270 слева снизу, чтобы оно не перекрывало Steam. Оставить пользовательскую возможность двигать и менять размер окна. У браузеров заголовки зависят от локализации. Английский пример приведён в [справке Niri](https://niri-wm.github.io/niri/Configuration:-Window-Rules.html#default-floating-position), русский заголовок взят из [локализации Mozilla](https://github.com/mozilla-l10n/firefox-l10n/blob/dafde0c0e5afc52536ed92a1c539283d9a4a5964/ru/toolkit/toolkit/pictureinpicture/pictureinpicture.ftl#L5). Совпадение в конкретной сборке Zen нужно проверить.

```kdl
window-rule {
    match app-id="^zen$" title="^Picture-in-Picture$"
    match app-id="^zen$" title="^Картинка в картинке$"
    match app-id="^firefox$" title="^Picture-in-Picture$"
    match app-id="^firefox$" title="^Картинка в картинке$"
    open-floating true
    open-focused false
    default-column-width { fixed 480; }
    default-window-height { fixed 270; }
    default-floating-position x=12 y=12 relative-to="bottom-left"
}
```

Для калькулятора, микшера и настройки подключений полезно открытие поверх колонок без изменения ширины остальных окон. Подобные исключения есть в [Dux](https://github.com/duxlabs-dev/dux-shell/blob/76e9e2cadc281058c001078680dc89eb7e633ccb/core/internal/config/embedded/niri.kdl#L163-L177) и в [примерах iNiR](https://github.com/snowarch/iNiR/blob/bf81547cc7a32647b3c70413cd02b5e53b5e751b/defaults/niri/config.d/30-window-rules.kdl#L90-L102). Для начала достаточно KCalc и Pavucontrol. Приведённые идентификаторы — кандидаты, их нужно сверить с приложениями конкретной сборки.

```kdl
window-rule {
    match app-id="^org\\.kde\\.kcalc$"
    match app-id="^org\\.pulseaudio\\.pavucontrol$"
    match app-id="^pavucontrol$"
    match app-id="^nm-connection-editor$"
    match app-id="^blueman-manager$"
    open-floating true
}
```

## 4. Приватность по выбору пользователя

- **Баннеры Hoshira.** В `cfg/layout.kdl` можно добавить правило для [слоя всплывающих уведомлений](../ui/layout/NotificationOverlay.qml#L55). Убирает его из портальной трансляции. Меню истории и собственные окна Steam остаются видимыми. Проверить конкретное приложение для демонстрации и отдельную запись Hoshira. Поддержка `kind="hide"` зависит от версии композитора. [Правила слоёв Niri](https://niri-wm.github.io/niri/Configuration:-Layer-Rules.html#block-out-from).

```kdl
layer-rule {
    match namespace="^hoshira-notifications$"
    block-out-from "screencast" kind="hide"
}
```

- **Менеджер паролей.** Можно добавить строку `block-out-from "screen-capture"` в блок Bitwarden выше. Она затрагивает также снимки экрана, в том числе сделанные самим пользователем. До проверки всех способов захвата нельзя полагаться на это как на гарантию защиты. [Различия режимов захвата Niri](https://niri-wm.github.io/niri/Configuration:-Window-Rules.html#block-out-from).

## Проверки и ограничения

- Установленный Biri сообщает версию `niri 26.04 (v26.04-864-g64218b5c)`. В отдельном каталоге проверены исходная копия конфигурации, добавление Steam, полный набор и строгий вариант Steam. Команда `niri validate -c <копия>/config.kdl` приняла примеры. Стоковый Niri отдельно не запускался.
- `hoshira preset rules` прочитал копию. Блоки с несколькими условиями `match` доступны в [редакторе](preset.md#рабочие-столы-правила-и-автозапуск) только для просмотра. Положение и фокус пока редактируются через KDL. Примеры используют обычные строки, совместимые с текущим разбором конфигурации Hoshira.
- На временной копии Rust-кода синтетический тест проверил исключение Kitty правилом Bitwarden, разницу между строгим и коротким фильтрами Steam и отсутствие плавающей плашки в списке колонок. После установки правил команда niri validate приняла рабочую конфигурацию. Открытое окно Sakura переведено в плавающее по ID, основное окно Steam осталось плиточным. Автоматическое применение при новом открытии, фактическое положение уведомлений Steam и фокус ещё требуют проверки.
