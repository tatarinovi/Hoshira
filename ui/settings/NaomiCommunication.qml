pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        heading: Tr.t("common.aiChat")
        icon: "chat"
        description: Tr.t("naomiCommunication.model") + (group.link.ai.options.model || Tr.t("naomiCommunication.notSelected")) + " · "
            + (group.chat.problem || group.link.ai.status || Tr.t("common.connectionUnchecked"))
        SettingToggle {
            text: Tr.t("naomiCommunication.enableChats")
            current: !!group.prefs.enabled
            onEdited: value => group.change({enabled:value})
        }
        SettingChoices {
            title: Tr.t("naomiCommunication.integration")
            current: group.prefs.integration ?? "system"
            options: [["system",Tr.t("common.systemFeminine")],["none",Tr.t("naomiCommunication.none")]]
            onChosen: value => group.change({integration:value})
        }
        ActionButton {
            text: Tr.t("naomiCommunication.configure")
            leadingGlyph: "settings"
            onClicked: group.chat.settings(true)
        }
    }
    SettingsGroup {
        heading: Tr.t("common.characterAndChat")
        icon: "account"
        AiField {
            id: personaName
            title: Tr.t("naomiCommunication.characterName")
            current: group.prefs.name ?? Tr.t("common.naomi")
            onEdited: value => group.change({name:value})
        }
        AiField {
            id: userName
            title: Tr.t("naomiCommunication.userName")
            current: group.prefs.user ?? Tr.t("naomiCommunication.you")
            onEdited: value => group.change({user:value})
        }
        PageText { visible: !group.chat.masked; text: Tr.t("common.systemPrompt"); color: Tokens.text }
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
            Accessible.name: Tr.t("common.systemPrompt")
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
                text: Tr.t("common.apply")
                enabled: group.promptChanged
                onClicked: group.change({prompt:prompt.text.trim()})
            }
            ActionButton {
                text: Tr.t("common.defaultValue")
                leadingGlyph: "reset"
                onClicked: {
                    prompt.clear();
                    group.change({prompt:""});
                }
            }
        }
        SettingRange {
            title: Tr.t("naomiCommunication.naomi")
            current: group.prefs.count ?? 5
            minimum: 1; maximum: 10; resetValue: 5
            onEdited: value => group.change({count:Math.round(value)})
        }
        SettingToggle {
            text: Tr.t("naomiCommunication.chat")
            current: group.prefs.reactions ?? true
            resetValue: true
            onEdited: value => group.change({reactions:value})
        }
    }
    SettingsGroup {
        heading: Tr.t("common.chatHistory")
        icon: "history"
        SettingToggle {
            text: group.link.umbriel ? Tr.t("naomiCommunication.hideHistory") : Tr.t("naomiCommunication.hideHistoryScreen")
            current: group.prefs.private ?? true
            resetValue: true
            onEdited: value => group.change({private:value})
        }
        SettingToggle {
            text: Tr.t("naomiCommunication.history")
            enabled: !group.chat.busy
            current: group.chat.save
            resetValue: true
            onEdited: value => group.change({save:value})
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: group.chat.save ? Tr.t("naomiCommunication.disableChatHistory")
                : Tr.t("naomiCommunication.chatEnabled")
        }
        RowLayout {
            spacing: 8
            ActionButton {
                text: Tr.t("common.allHistory")
                leadingGlyph: "history"
                visible: !group.confirming
                enabled: !group.chat.masked
                onClicked: group.chat.show("history")
            }
            ActionButton {
                text: group.confirming ? Tr.t("naomiCommunication.delete") : Tr.t("common.clearHistory")
                enabled: group.chat.loaded && !group.chat.busy
                leadingGlyph: "trash"
                onClicked: {
                    if (group.confirming) group.chat.clear();
                    else group.confirming = true;
                }
            }
            ActionButton { visible: group.confirming; text: Tr.t("common.cancel"); onClicked: group.confirming = false }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: !!text
            text: group.chat.error || (group.confirming ? Tr.t("naomiCommunication.deleteChats") : "")
            color: Tokens.warning
        }
    }
}
