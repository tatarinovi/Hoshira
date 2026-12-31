pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: group
    required property CoreLink link
    readonly property NaomiChat chat: link.naomiChat
    readonly property var prefs: chat.persona
    property bool confirming: false
    readonly property string confirmedPrompt: prefs.prompt ?? ""
    readonly property bool promptChanged: prompt.text.trim() !== confirmedPrompt
    readonly property bool hasChanges: promptChanged || personaName.dirty || userName.dirty
    Layout.fillWidth: true
    spacing: 16
    function change(patch: var): void { link.setOption("naomi_chat", patch); }
    Binding { target: group.chat; property: "inSettings"; value: group.visible }
    Component.onCompleted: chat.ensure()
    onVisibleChanged: if (visible) chat.ensure()
    Connections {
        target: group.chat
        function onCleared() { group.confirming = false; }
    }
    SettingsGroup {
        heading: "Общение с ИИ"
        icon: "chat"
        description: "Модель · " + (group.link.ai.options.model || "не выбрана") + " · "
            + (group.chat.problem || group.link.ai.status || "Подключение не проверено")
        SettingToggle {
            text: "Включить диалоги с ИИ"
            current: !!group.prefs.enabled
            onEdited: value => group.change({enabled:value})
        }
        SettingChoices {
            title: "Интеграция"
            current: group.prefs.integration ?? "system"
            options: [["system","Системная"],["none","Не подключать"]]
            onChosen: value => group.change({integration:value})
        }
        ActionButton {
            text: "Настроить интеграцию"
            leadingGlyph: "settings"
            onClicked: group.chat.settings(true)
        }
    }
    SettingsGroup {
        heading: "Персонаж и диалог"
        icon: "account"
        AiField {
            id: personaName
            title: "Имя персонажа"
            current: group.prefs.name ?? "Наоми"
            onEdited: value => group.change({name:value})
        }
        AiField {
            id: userName
            title: "Ваше имя"
            current: group.prefs.user ?? "Вы"
            onEdited: value => group.change({user:value})
        }
        PageText { visible: !group.chat.masked; text: "Системный промпт"; color: Tokens.text }
        TextArea {
            id: prompt
            objectName: "naomiSystemPrompt"
            Layout.fillWidth: true
            visible: !group.chat.masked
            color: Tokens.text
            font.family: Tokens.uiFont
            font.pixelSize: Tokens.body
            padding: Tokens.gap
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.Wrap
            text: group.confirmedPrompt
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
            visible: !group.chat.masked
            spacing: 8
            ActionButton {
                text: "Применить"
                enabled: group.promptChanged
                onClicked: group.change({prompt:prompt.text.trim()})
            }
            ActionButton {
                text: "По умолчанию"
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
    }
    SettingsGroup {
        heading: "История диалогов"
        icon: "history"
        SettingToggle {
            text: group.link.umbriel ? "Скрывать историю при включённой защите" : "Скрывать историю при демонстрации экрана"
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
            text: group.chat.save ? "Отключение сохранения откроет временный диалог. История останется на диске."
                : "Временный диалог исчезнет при перезапуске или включении сохранения."
        }
        RowLayout {
            spacing: 8
            ActionButton {
                text: "Вся история"
                leadingGlyph: "history"
                visible: !group.confirming
                enabled: !group.chat.masked
                onClicked: group.chat.show("history")
            }
            ActionButton {
                text: group.confirming ? "Удалить безвозвратно" : "Очистить историю"
                enabled: group.chat.loaded && !group.chat.busy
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
            text: group.chat.error || (group.confirming ? "Удалить временные и сохранённые диалоги вместе с черновиком?" : "")
            color: Tokens.warning
        }
    }
}
