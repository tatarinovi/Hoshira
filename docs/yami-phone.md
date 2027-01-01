# Телефон · hoshira-connect на основе Yami 4.0.1

База Hoshira 736822f, исходники [Yami ee5955d](https://github.com/Trendorin/yami/tree/ee5955dbb50a4efaf84c0ad3842e7c9859e7d337/shell/src).
В `modules.lock` указан [yami-connect v4.0.1, 4e5a536](https://github.com/Trendorin/yami-connect/tree/4e5a536a35da1d74b9ae105c8623d327eb96265a/src).
Оба проекта и зафиксированный в Cargo.lock yami-px 3.0.3 (5560b65) используют MIT.
Уведомление для адаптированного кода и патча — [MIT](../LICENSES/Yami-Connect-MIT.txt).
Новые зависимости в Cargo Hoshira не добавляются.

## Сопоставление

| Узел | Реализация в исходниках | Решение |
|---|---|---|
| Обнаружение | `lan.rs Lan::start/announce/connect`, `udp_loop`, `tcp_loop`, `netlink_loop`, `proto.rs Peer::from` | Оставить демону. UDP 1716 по IPv4, TCP 1716–1764, повторный анонс при смене сети. Ручной адрес в Hoshira ограничен частным либо link-local IPv4. |
| Защита | `ssl.rs Ctx::new/Tls::handshake`, `lan.rs outgoing/incoming/finish`, `hub.rs Hub::linked/packet`, `trust.rs same_cert` | Не менять. TLS с обязательным сертификатом, без публичного центра сертификации. Обе стороны повторяют identity внутри TLS, сверяются ID с CN, версия и сохранённый DER. До доверия разрешён только pair. |
| Сопряжение | `hub.rs pair_packet/code/pair_accept/pair_done/forget`, `proto.rs verification`, `trust.rs me/save` | Доверяет только демон. В профиле Hoshira инициатором служит телефон. Сравнить восьмизначный код на двух экранах, затем нажать «Код совпадает». Повторная проверка кода и ID в самом демоне. Оригинал хранит ключи в XDG_DATA_HOME/yami/connect, патч использует изолированный XDG_DATA_HOME/hoshira/connect (каталог 0700, запись 0600), не в настройках оболочки. |
| Транспорт | `link.rs spawn/run/send_file/recv_into`, `ipc.rs serve/client/same_user`, `hub.rs state/command` | Событийный TLS и отдельный TLS для файлов (проверка сертификата). Клиент IPC JSON Lines в XDG_RUNTIME_DIR/hoshira-connect.sock, права 0600, демон проверяет SO_PEERCRED. Клиент проверяет владельца, тип и права сокета и каталога, ограничивает кадр. |
| Плагины | `cfg.rs Cfg::default/load`, `plug.rs on_clip/on_command/on_volume_request/browse`, `notes.rs on_note`, `media.rs`, `share.rs on_share` | В оригинале активны уведомления и входящий буфер. openReceived выключает автооткрытие, но не приём файлов. Патч блокирует эти каналы в обе стороны, включая альтернативные команды. Возможности телефона в UI информационные. |
| Оболочка | `shell/src/phone.rs PState/PDev/PCan/spawn/call/phone_do`, `phonetab.rs tab/phone_click/phone_field_apply` | Вместо запуска службы и записи connect.json — страница «Устройства → Телефон» с фильтрованной подпиской. Hoshira не запускает внешнюю CLI с ensure_running. Нет отдельного хранилища, автозапуска и фонового таймера. |

## Этапы

1. Реализовано. `src/phone.rs` читает состояние внешнего демона, передаёт QML только ID, имя, статусы, код входящего запроса, заряд и возможности. К сокету обычного yami-connect клиент не обращается. Без подтверждения ограниченного режима разрешён только просмотр. Даже при открытии страницы Hoshira не начинает синхронизацию. Уже активная внешняя служба продолжает работать по своим правилам.
2. Реализовано для отдельно собранного демона с [патчем](../integrations/hoshira-connect/restricted.patch). Поиск, соединение по адресу, входящее сопряжение, отклонение, сигнал, звонок для поиска устройства и отвязка. Внутренний интерфейс `__phone watch` и `__phone action` (запрос в stdin) не меняет API Core. Подписка живёт только вместе со страницей. После перезапуска демона нажмите «Обновить». При пропадании соединения список очищается. Пользователь управляет службой через `hoshira-connect run`, `hoshira-connect status` и `hoshira-connect quit`. Настройки службы в `$XDG_CONFIG_HOME/hoshira/connect.json` перечитываются через `hoshira-connect reload`. Ключи и настройки Yami не импортируются. Установщик Yami отключён.
3. Отложено. Выдача отдельных разрешений с отзывом для каждого устройства, приём файлов с подтверждением и интеграция уведомлений в центр. Сейчас обмен закрыт даже при старом разрешающем connect.json. Попытка просто вызвать pair в исходной версии может принять встречный запрос без ручной сверки. Поэтому патч отключает pair, accept, автоматическое доверие и принятие из системного уведомления. Базы доверия разделены, запускать оба варианта одновременно нельзя из-за общего сокета.

## Проверка отдельной сборки

Для воспроизводимости использовать две чистые временные копии yami-connect указанного хеша. В первой собрать оригинал через `cargo build --locked`. Во второй применить `git apply /путь/к/integrations/hoshira-connect/restricted.patch`, затем `cargo build --locked` и `cargo test --locked hoshira_restricts_commands`. Никакой установки или запуска на рабочей сети не требуется. Из Hoshira после `cargo build --locked` и `cargo test --locked --bin hoshira phone::`:

```sh
export HOST_NET_NS=$(readlink /proc/self/ns/net)
timeout 24 unshare --user --map-root-user --net sh -ec '
    ip link set lo up
    python3 -IB tests/phone-loopback.py target/debug/hoshira "$1" "$2"
' test /путь/к/патчу/target/debug/hoshira-connect /путь/к/оригиналу/target/debug/yami-connect
```

Проверено на двух реальных сборках в отдельной сети только с loopback. Пройдены обнаружение, TLS, совпадение кодов, отклонение неверного кода и запрещённых команд, сопряжение, ping, снятие доверия. Один замер debug-процесса подписки без событий за 2 с дал 0 тиков CPU и PSS 5452 КиБ. Это не оценка демона или полной оболочки. Страница проверена вне экрана с тестовым сокетом, маршруты Niri/Biri и Umbriel проверены через tests/umbriel-navigation.cjs. У клиента нет зависимости от IPC конкретного композитора.

На Android проверено **только по коду** [KDE Connect cbdf2f6](https://github.com/KDE/kdeconnect-android/tree/cbdf2f6fe33375d898dbda01119783a72b5a88cf/src/main/java/org/kde/kdeconnect): `helpers/DeviceHelper.kt PROTOCOL_VERSION = 8`, `backends/lan/LanLinkProvider.kt UDP_PORT = 1716`, `PairingHandler.kt verificationKey/getVerificationKey`, `plugins/findmyphone/FindMyPhonePlugin.kt`. Старый протокол v7 демон не принимает. Физическое устройство, настоящая Wi-Fi сеть, переподключение после сна Android, длительный idle и особенности прошивок не проверялись. Код KDE не переносился.

В разделе «Сеть и VPN» переключатель Hoshira Connect запускает или останавливает пользовательскую hoshira-connect.service. Статическая служба без секции Install требует установленного ~/.local/bin/hoshira-connect и отдельного файла integrations/systemd/hoshira-connect.service в каталоге пользовательских служб. Открытие страницы само по себе только запрашивает состояние. «Устройства и сопряжение» ведёт на страницу телефона.

## Карточка в центре управления

На главной странице открытого центра управления PhoneCards подписывается через PhoneLink на уже запущенную службу. Для каждого сопряжённого устройства видны состояние и доступный заряд. При активной защите экрана имя заменяется на «Телефон». Клик открывает «Устройства → Телефон». Кнопка отправки сигнала и поддерживаемый телефоном звонок доступны только в защищённом режиме службы и при наличии связи. При отключённой службе или отсутствии пар карточек нет. Центр управления, страница телефона и виджеты используют общий PhoneLink. Подписка закрывается после ухода последнего потребителя. Проверка с имитацией IPC — bash tests/phone-card.sh.
