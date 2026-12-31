pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    required property AssistantService assistant
    readonly property string preferred: link.preferences.opencode_model ?? ""
    readonly property var models: assistant?.connected ? assistant.models : []
    readonly property var choice: models.find(row => row.id === preferred)
    property bool choosing: false
    spacing: 16

    SettingsGroup {
        heading: Tr.t("common.opencodeIsland")
        icon: "code"
        SettingToggle {
            text: Tr.t("openCodeSettings.show")
            current: page.link.preferences.opencode_activity ?? true
            resetValue: true
            onEdited: state => page.link.setOption("opencode_activity", state)
        }
        PageText {
            text: Tr.t("openCodeSettings.confirmationAlways")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
    }
    SettingsGroup {
        heading: Tr.t("common.modelOpencode")
        icon: "chat"
        description: Tr.t("openCodeSettings.default")
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                PageText {
                    Layout.fillWidth: true
                    color: Tokens.text
                    font.pixelSize: Tokens.body
                    text: page.choice?.name || page.preferred || Tr.t("openCodeSettings.automatic")
                }
                PageText {
                    Layout.fillWidth: true
                    visible: !!page.choice && page.preferred !== page.choice.name
                    text: page.preferred
                }
            }
            ResetButton {
                objectName: "resetDefaultModel"
                field: Tr.t("openCodeSettings.modelDefault")
                visible: !!page.preferred
                onClicked: page.link.setOption("opencode_model", "")
            }
            ActionButton {
                objectName: "selectDefaultModel"
                text: page.choosing ? Tr.t("common.hide") : Tr.t("common.choose")
                trailingGlyph: page.choosing ? "up" : "down"
                onClicked: {
                    page.choosing = !page.choosing;
                    if (page.choosing) search.forceActiveFocus();
                }
            }
        }
        PageText {
            visible: !!page.preferred && !!page.assistant?.connected && !page.choice
            text: Tr.t("openCodeSettings.modelUnavailableOpencode")
            color: Tokens.warning
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        RowLayout {
            visible: page.choosing && !page.assistant?.connected
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: page.assistant?.running ? Tr.t("openCodeSettings.connecting")
                    : page.assistant?.error || Tr.t("openCodeSettings.opencodeGetList")
            }
            ActionButton {
                text: Tr.t("openCodeSettings.startOpencode")
                enabled: !!page.assistant && !page.assistant.running
                onClicked: page.assistant.start()
            }
        }
        Field {
            id: search
            objectName: "defaultModelFilter"
            Layout.fillWidth: true
            visible: page.choosing && !!page.assistant?.connected
            placeholderText: Tr.t("common.modelOrProvider")
            Accessible.name: placeholderText
            onTextChanged: list.positionViewAtBeginning()
        }
        ListView {
            id: list
            objectName: "defaultModelOptions"
            visible: search.visible && count > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(count, 5) * 52
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            model: {
                if (!search.visible) return [];
                const filter = search.text.trim().toLowerCase();
                const available = new Map();
                for (const row of page.models)
                    if (!available.has(row.id)) available.set(row.id, row);
                const ordered = new Set([page.preferred, ...page.assistant.pinnedModels,
                    ...page.assistant.recentModels, ...available.keys()]);
                return Array.from(ordered).map(id => available.get(id)).filter(row =>
                    row && (row.name + " " + row.id).toLowerCase().includes(filter));
            }
            delegate: AbstractButton {
                id: option
                required property var modelData
                width: list.width - 12
                height: 52
                hoverEnabled: true
                Accessible.name: modelData.name + " " + modelData.id
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                background: HoverFill {
                    radius: Tokens.radius
                    border.width: option.visualFocus ? 1 : 0
                    border.color: Tokens.accent
                    targetColor: option.modelData.id === page.preferred ? Tokens.panelSelection
                        : option.hovered || option.visualFocus ? Tokens.hover : "transparent"
                }
                contentItem: RowLayout {
                    ColumnLayout {
                        Layout.leftMargin: 12
                        Layout.fillWidth: true
                        spacing: 2
                        PageText {
                            Layout.fillWidth: true
                            color: Tokens.text
                            text: option.modelData.name || option.modelData.id
                        }
                        PageText {
                            Layout.fillWidth: true
                            text: option.modelData.id
                            visible: text !== option.modelData.name
                            font.pixelSize: Tokens.caption
                        }
                    }
                    Glyph {
                        Layout.rightMargin: 12
                        visible: page.preferred === option.modelData.id
                        kind: "check"
                        ink: Tokens.accent
                    }
                }
                onClicked: {
                    page.link.setOption("opencode_model", modelData.id);
                    page.choosing = false;
                    search.clear();
                }
            }
        }
        PageText {
            visible: search.visible && list.count === 0
            text: page.models.length ? Tr.t("common.matchesNo") : Tr.t("openCodeSettings.opencodeList")
        }
    }
}
