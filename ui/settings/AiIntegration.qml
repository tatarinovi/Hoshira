pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        heading: Tr.t("common.artificialIntelligence")
        icon: "chat"
        description: Tr.t("aiIntegration.needApiOpenaiServer")
        SettingToggle {
            text: Tr.t("aiIntegration.enable")
            current: group.service.active
            onEdited: value => group.change({enabled:value})
        }
        AiField {
            id: url
            title: Tr.t("aiIntegration.addressApi")
            hint: Tr.t("display.baseUrl")
            current: group.service.endpoint
            onEdited: value => group.change({base_url:value, use_key:false})
        }
        PageText {
            visible: url.dirty
            text: Tr.t("aiIntegration.addressUseHttps")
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
                placeholderText: Tr.t("aiIntegration.optionalApiKey")
                Accessible.name: Tr.t("aiIntegration.apiKey")
                onVisibleChanged: if (!visible) clear()
                Connections {
                    target: group.service
                    function onEndpointChanged() { secret.clear(); }
                }
            }
            ActionButton {
                text: Tr.t("common.saveKey")
                enabled: !!secret.text.trim()
                onClicked: {
                    group.service.run("store", secret.text.trim());
                    secret.clear();
                }
            }
            ActionButton { text: Tr.t("common.delete"); onClicked: group.service.run("clear") }
        }
        SettingToggle {
            text: Tr.t("aiIntegration.key")
            current: !!group.options.use_key
            onEdited: value => group.change({use_key:value})
        }
        AiField {
            id: model
            title: Tr.t("common.model")
            current: group.options.model ?? ""
            hint: Tr.t("aiIntegration.idModels")
            onEdited: value => group.change({model:value})
        }
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.gap
            enabled: !url.dirty && !model.dirty && !group.service.busy && group.service.active
            ActionButton { text: Tr.t("common.refreshList"); leadingGlyph: "reset"; onClicked: group.service.run("models") }
            ActionButton { text: Tr.t("aiIntegration.checkConnection"); onClicked: group.service.run("check") }
        }
        PageText {
            Layout.fillWidth: true
            text: group.service.status || group.service.problem || Tr.t("common.connectionUnchecked")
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
        heading: Tr.t("common.parameters")
        icon: "rules"
        SettingChoices {
            visible: !!group.extension || current !== "auto"
            title: Tr.t("aiIntegration.mode")
            current: group.options.thinking ?? "auto"
            options: [["auto",Tr.t("aiIntegration.auto")]].concat(group.extension === "toggle" || ["on","off"].includes(current)
                ? [["on",Tr.t("common.enabledMasculine")],["off",Tr.t("common.offMasculine")]] : [["low",Tr.t("aiIntegration.low")],["medium",Tr.t("aiIntegration.medium")],["high",Tr.t("aiIntegration.high")]])
            onChosen: value => group.change({thinking:value})
        }
        AiField {
            title: Tr.t("aiIntegration.timeoutSeconds")
            current: String(group.options.timeout ?? 120)
            numeric: true
            onEdited: value => group.change({timeout:Number(value)})
        }
        AiField {
            title: Tr.t("aiIntegration.contextTokens")
            numeric: true
            current: String(group.options.context ?? 8192)
            onEdited: value => group.change({context:Number(value)})
        }
        AiField {
            title: Tr.t("aiIntegration.reply")
            numeric: true
            current: String(group.options.max_tokens ?? 1024)
            onEdited: value => group.change({max_tokens:Number(value)})
        }
        SettingRange {
            title: Tr.t("aiIntegration.temperature")
            minimum: 0; maximum: 2; step: 0.1
            current: group.options.temperature ?? 0.7
            resetValue: 0.7
            onEdited: value => group.change({temperature:Number(value.toFixed(1))})
        }
        SettingRange {
            title: Tr.t("aiIntegration.topP")
            minimum: 0.01; maximum: 1; step: 0.01
            current: group.options.top_p ?? 0.95
            resetValue: 0.95
            onEdited: value => group.change({top_p:Number(value.toFixed(2))})
        }
        SettingToggle {
            text: Tr.t("aiIntegration.replySse")
            current: group.options.stream ?? true
            resetValue: true
            onEdited: value => group.change({stream:value})
        }
    }
}
