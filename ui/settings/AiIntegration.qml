pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: group
    required property CoreLink link
    readonly property AiService service: link.ai
    readonly property var options: service.options
    readonly property string extension: service.thinking[options.model] ?? ""
    Layout.fillWidth: true
    spacing: 16
    enabled: link.ready && !link.needsUpdate
    function change(patch: var): void { link.setOption("ai", patch); }

    SettingsGroup {
        heading: "Искусственный интеллект"
        icon: "chat"
        description: "Нужен API, совместимый с OpenAI. При отправке сервер получит промпт, сообщение и часть переписки."
        SettingToggle {
            text: "Включить интеграцию"
            current: group.service.active
            onEdited: value => group.change({enabled:value})
        }
        AiField {
            id: url
            title: "Адрес API"
            hint: "Base URL"
            current: group.service.endpoint
            onEdited: value => group.change({base_url:value, use_key:false})
        }
        PageText {
            visible: url.dirty
            text: "Примените адрес перед проверкой. Для удалённого сервера используйте HTTPS."
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        RowLayout {
            enabled: !url.dirty && !group.service.busy
            Layout.fillWidth: true
            Field {
                id: secret
                Layout.fillWidth: true
                Layout.minimumWidth: 90
                echoMode: TextInput.Password
                passwordMaskDelay: 0
                placeholderText: "Ключ API (необязательно)"
                Accessible.name: "Ключ API"
                onVisibleChanged: if (!visible) clear()
                Connections {
                    target: group.service
                    function onEndpointChanged() { secret.clear(); }
                }
            }
            ActionButton {
                text: "Сохранить ключ"
                enabled: !!secret.text.trim()
                onClicked: {
                    group.service.run("store", secret.text.trim());
                    secret.clear();
                }
            }
            ActionButton { text: "Удалить"; onClicked: group.service.run("clear") }
        }
        SettingToggle {
            text: "Использовать ключ из системного хранилища"
            current: !!group.options.use_key
            onEdited: value => group.change({use_key:value})
        }
        AiField {
            id: model
            title: "Модель"
            current: group.options.model ?? ""
            hint: "ID модели"
            onEdited: value => group.change({model:value})
        }
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.gap
            enabled: !url.dirty && !model.dirty && !group.service.busy && group.service.active
            ActionButton { text: "Обновить список"; leadingGlyph: "reset"; onClicked: group.service.run("models") }
            ActionButton { text: "Проверить подключение"; onClicked: group.service.run("check") }
        }
        PageText {
            Layout.fillWidth: true
            text: group.service.status || group.service.problem || "Подключение не проверено"
            wrapMode: Text.Wrap
            color: Tokens.muted
        }
        ListView {
            id: models
            visible: count > 0
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, (Tokens.itemHeight + 6) * 4)
            clip: true
            spacing: 2
            model: group.service.models
            delegate: ActionButton {
                required property string modelData
                width: models.width
                selected: group.options.model === modelData
                text: modelData
                onClicked: group.change({model:modelData})
            }
        }
    }
    SettingsGroup {
        heading: "Параметры ответа"
        icon: "rules"
        SettingChoices {
            visible: !!group.extension || current !== "auto"
            title: "Режим рассуждения"
            current: group.options.thinking ?? "auto"
            options: [["auto","Как на сервере"]].concat(group.extension === "toggle" || ["on","off"].includes(current)
                ? [["on","Включён"],["off","Выключен"]] : [["low","Низкий"],["medium","Средний"],["high","Высокий"]])
            onChosen: value => group.change({thinking:value})
        }
        AiField {
            title: "Таймаут, с"
            current: String(group.options.timeout ?? 120)
            numeric: true
            onEdited: value => group.change({timeout:Number(value)})
        }
        AiField {
            title: "Контекст, токены"
            numeric: true
            current: String(group.options.context ?? 8192)
            onEdited: value => group.change({context:Number(value)})
        }
        AiField {
            title: "Макс. ответ, токены"
            numeric: true
            current: String(group.options.max_tokens ?? 1024)
            onEdited: value => group.change({max_tokens:Number(value)})
        }
        SettingRange {
            title: "Температура"
            minimum: 0; maximum: 2; step: 0.1
            current: group.options.temperature ?? 0.7
            resetValue: 0.7
            onEdited: value => group.change({temperature:Number(value.toFixed(1))})
        }
        SettingRange {
            title: "Порог выборки (Top P)"
            minimum: 0.01; maximum: 1; step: 0.01
            current: group.options.top_p ?? 0.95
            resetValue: 0.95
            onEdited: value => group.change({top_p:Number(value.toFixed(2))})
        }
        SettingToggle {
            text: "Потоковый ответ (SSE)"
            current: group.options.stream ?? true
            resetValue: true
            onEdited: value => group.change({stream:value})
        }
    }
}
