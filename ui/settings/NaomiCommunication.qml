pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "../services"

SettingsGroup {
    id: group
    required property CoreLink link
    readonly property NaomiChat chat: link.naomiChat
    readonly property var prefs: chat.persona
    property bool confirming: false
    heading: "AI и общение"
    icon: "chat"
    description: "Модель · " + (link.ai.options.model || "не выбрана") + "   ·   "
        + (chat.problem || link.ai.status || "Подключение не проверено")
    function change(patch: var): void { link.setOption("naomi_chat", patch); }
    Binding { target: group.chat; property: "inSettings"; value: group.visible }
    Component.onCompleted: chat.ensure()
    onVisibleChanged: if (visible) chat.ensure()
    Connections {
        target: group.chat
        function onCleared() { group.confirming = false; }
    }
    SettingToggle {
        text: "Включить AI-диалоги"
        current: !!group.prefs.enabled
        onEdited: value => group.change({enabled:value})
    }
    SettingChoices {
        title: "Интеграция"
        current: group.prefs.integration ?? "system"
        options: [["system","Системная · OpenAI-compatible"],["none","Не подключать"]]
        onChosen: value => group.change({integration:value})
    }
    Flow {
        Layout.fillWidth: true
        spacing: Tokens.gap
        ActionButton {
            text: "Настроить интеграцию"
            leadingGlyph: "settings"
            onClicked: group.chat.settings(true)
        }
        ActionButton {
            text: "Вся история"
            leadingGlyph: "history"
            enabled: !group.chat.masked
            onClicked: group.chat.show("history")
        }
    }
    AiField {
        title: "Имя персонажа"
        current: group.prefs.name ?? "Наоми"
        onEdited: value => group.change({name:value})
    }
    AiField {
        title: "Ваше имя"
        current: group.prefs.user ?? "Вы"
        onEdited: value => group.change({user:value})
    }
    PageText { text: "Системный промпт персонажа"; color: Tokens.text }
    TextArea {
        id: prompt
        Layout.fillWidth: true
        visible: !group.chat.masked
        color: Tokens.text
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        padding: Tokens.gap
        textFormat: TextEdit.PlainText
        wrapMode: TextEdit.Wrap
        text: group.prefs.prompt ?? ""
        placeholderText: group.chat.defaultPrompt
        placeholderTextColor: Tokens.muted
        Accessible.name: "Системный промпт"
        Layout.minimumHeight: 112
        background: Rectangle {
            color: Tokens.surface; radius: Tokens.radius
            border.color: prompt.activeFocus ? Tokens.accent : "transparent"
        }
    }
    RowLayout {
        ActionButton {
            text: "Применить"
            enabled: prompt.text.trim() !== (group.prefs.prompt ?? "")
            onClicked: group.change({prompt:prompt.text.trim()})
        }
        ActionButton {
            text: "Восстановить стандартный"
            leadingGlyph: "reset"
            onClicked: {
                prompt.clear();
                group.change({prompt:""});
            }
        }
    }
    SettingRange {
        title: "Сообщений рядом с Наоми"
        current: group.prefs.count ?? 5
        minimum: 1; maximum: 10; resetValue: 5
        onEdited: value => group.change({count:Math.round(value)})
    }
    SettingToggle {
        text: "Реакции на диалог"
        current: group.prefs.reactions ?? true
        resetValue: true
        onEdited: value => group.change({reactions:value})
    }
    SettingToggle {
        text: "Скрывать историю при демонстрации экрана"
        current: group.prefs.private ?? true
        resetValue: true
        onEdited: value => group.change({private:value})
    }
    SettingToggle {
        text: "Сохранять историю и черновик на этом устройстве"
        enabled: !group.chat.busy
        current: group.chat.save
        resetValue: true
        onEdited: value => group.change({save:value})
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: group.chat.save ? "При отключении откроется временный диалог. Прежняя история останется на диске."
            : "Временный диалог исчезнет при перезапуске или включении сохранения."
    }
    RowLayout {
        enabled: group.chat.loaded && !group.chat.busy
        ActionButton {
            text: group.confirming ? "Да, удалить историю и черновик" : "Очистить историю"
            leadingGlyph: "trash"
            onClicked: {
                if (group.confirming) group.chat.clear();
                else group.confirming = true;
            }
        }
        ActionButton { visible: group.confirming; text: "Отмена"; onClicked: group.confirming = false }
    }
    PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        visible: !!text
        text: group.chat.error || (group.confirming ? "Удалить и временную, и сохранённую переписку без возможности восстановления?" : "")
        color: Tokens.warning
    }
}
