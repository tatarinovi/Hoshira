pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"
import "../design"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property var apps: link.preferences.game_apps ?? ({})
    readonly property var ids: Object.keys(apps).sort()
    readonly property bool full: ids.length >= 64
    readonly property string mode: link.preferences.game_mode ?? "off"
    property bool choosing: false
    readonly property var candidates: choosing
        ? Array.from(new Set(link.windows.map(w => normalize(w.app_id ?? ""))))
            .filter(id => id && !ids.includes(id)).sort() : []
    function normalize(raw: string): string {
        return raw.trim().replace(/[A-Z]/g, c => c.toLowerCase());
    }
    Layout.fillWidth: true
    spacing: 16
    enabled: link.ready && !link.needsUpdate
    SettingsGroup {
        heading: Tr.t("common.gameMode")
        icon: "game"
        description: page.mode === "auto"
            ? Tr.t("gameSettings.windowsMode10CloseGames")
            : page.mode === "on" ? Tr.t("gameSettings.modeScreens") : ""
        SettingChoices {
            title: Tr.t("gameSettings.enabling")
            current: page.mode
            options: [["off", Tr.t("common.offMasculine")], ["auto", Tr.t("common.auto")], ["on", Tr.t("gameSettings.on")]]
            onChosen: value => page.link.setOption("game_mode", value)
        }
        SettingChoices {
            visible: page.mode === "auto"
            title: Tr.t("gameSettings.screensAuto")
            current: page.link.preferences.game_scope ?? "all"
            options: [["all", Tr.t("common.all")], ["game", Tr.t("gameSettings.game")]]
            onChosen: value => page.link.setOption("game_scope", value)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: page.mode === "auto"
            color: page.link.gameActive ? Tokens.accent : Tokens.muted
            text: page.link.gameStatus + (page.link.gameLocal ? " · " + page.link.gameOutputs.join(", ") : "")
        }
    }
    SettingsGroup {
        heading: Tr.t("gameSettings.timeGames")
        icon: "quiet"
        SettingToggle {
            text: Tr.t("gameSettings.hideBannersNotifications")
            resetValue: true
            current: page.link.preferences.game_pause_notifications ?? true
            onEdited: state => page.link.setOption("game_pause_notifications", state)
        }
        SettingToggle {
            text: Tr.t("gameSettings.disableSoundNotificationsScreens")
            resetValue: true
            current: page.link.preferences.game_pause_sound ?? true
            onEdited: state => page.link.setOption("game_pause_sound", state)
        }
        SettingToggle {
            text: Tr.t("gameSettings.disableAnimationsCursor")
            resetValue: true
            current: page.link.preferences.game_pause_motion ?? true
            onEdited: state => page.link.setOption("game_pause_motion", state)
        }
        SettingToggle {
            text: Tr.t("gameSettings.pauseVisualizers")
            resetValue: true
            current: page.link.preferences.game_pause_visualizers ?? true
            onEdited: state => page.link.setOption("game_pause_visualizers", state)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: Tr.t("gameSettings.notificationsGeneralRules")
        }
    }
    SettingsGroup {
        heading: Tr.t("gameSettings.games") + page.ids.length + " / 64"
        icon: "window"
        description: Tr.t("gameSettings.autoHoshiraGamesAppId") +
            Tr.t("gameSettings.launchSelect")
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: field
                Layout.fillWidth: true
                placeholderText: Tr.t("gameSettings.appIdGames")
                Accessible.name: placeholderText
                maximumLength: 256
                enabled: !page.full
                onAccepted: if (add.enabled) add.click()
                Connections {
                    target: page
                    function onIdsChanged(): void {
                        if (page.ids.includes(page.normalize(field.text))) field.clear();
                    }
                }
            }
            ActionButton {
                id: add
                text: Tr.t("common.add")
                enabled: !page.full && !!field.text.trim() && !page.ids.includes(page.normalize(field.text))
                onClicked: page.link.gameRule(field.text, "always")
            }
            ActionButton {
                text: Tr.t("gameSettings.windows")
                selected: page.choosing
                enabled: !page.full || selected
                onClicked: page.choosing = !page.choosing
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: page.full || (page.choosing && !page.candidates.length)
            text: page.full ? Tr.t("gameSettings.listAddRecording") : Tr.t("gameSettings.noWindowsAppId")
        }
        Flow {
            id: choices
            Layout.fillWidth: true
            visible: page.choosing && !page.full && page.candidates.length > 0
            spacing: 8
            Repeater {
                model: page.candidates
                ActionButton {
                    required property string modelData
                    width: Math.min(implicitWidth, choices.width)
                    text: modelData
                    leadingGlyph: "plus"
                    Accessible.name: Tr.t("gameSettings.addWindow") + modelData
                    onClicked: {
                        page.link.gameRule(modelData, "always");
                        page.choosing = false;
                    }
                }
            }
        }
        Repeater {
            model: page.ids
            ColumnLayout {
                id: row
                required property string modelData
                readonly property string name: DesktopEntries.heuristicLookup(modelData)?.name || ""
                Layout.fillWidth: true
                spacing: 8
                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Tokens.divider }
                RowLayout {
                    Layout.fillWidth: true
                    PageText {
                        Layout.fillWidth: true
                        color: page.link.gameSources.includes(row.modelData) ? Tokens.accent : Tokens.text
                        text: (row.name ? row.name + " · " : "") + row.modelData
                        wrapMode: Text.WrapAnywhere
                    }
                    ActionButton {
                        text: Tr.t("common.forget")
                        Accessible.name: Tr.t("gameSettings.accessibleName") + row.modelData
                        onClicked: page.link.gameRule(row.modelData, "forget")
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: [["auto",Tr.t("common.auto")],["always",Tr.t("gameSettings.always")],["never",Tr.t("common.never")]]
                        ActionButton {
                            required property var modelData
                            text: modelData[1]
                            selected: page.apps[row.modelData] === modelData[0]
                            Accessible.name: row.modelData + " · " + text
                            onClicked: page.link.gameRule(row.modelData, modelData[0])
                        }
                    }
                }
            }
        }
    }
}
