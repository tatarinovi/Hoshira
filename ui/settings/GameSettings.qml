pragma ComponentBehavior: Bound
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
        heading: "Игровой режим"
        icon: "game"
        description: "В режиме «Авто» достаточно игры на одном мониторе. При переключении окна режим сохраняется на 10 секунд. " +
            "Закрытие игры отключает его сразу. Ручной выбор действует на всех экранах до следующего изменения."
        SettingChoices {
            title: "Режим"
            current: page.mode
            options: [["off", "Выключен"], ["auto", "Авто"], ["on", "Всегда включён"]]
            onChosen: value => page.link.setOption("game_mode", value)
        }
        SettingChoices {
            title: "Экраны в режиме «Авто»"
            current: page.link.preferences.game_scope ?? "all"
            options: [["all", "Все"], ["game", "Только экран игры"]]
            onChosen: value => page.link.setOption("game_scope", value)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: page.link.gameActive ? Tokens.accent : Tokens.muted
            text: page.link.gameStatus + (page.link.gameLocal ? " · " + page.link.gameOutputs.join(", ") : "")
        }
        SettingToggle {
            text: "Скрывать баннеры обычных уведомлений"
            resetValue: true
            current: page.link.preferences.game_pause_notifications ?? true
            onEdited: state => page.link.setOption("game_pause_notifications", state)
        }
        SettingToggle {
            text: "Отключать звук обычных уведомлений на всех экранах"
            resetValue: true
            current: page.link.preferences.game_pause_sound ?? true
            onEdited: state => page.link.setOption("game_pause_sound", state)
        }
        SettingToggle {
            text: "Отключать анимации, лису в движении и шлейф курсора"
            resetValue: true
            current: page.link.preferences.game_pause_motion ?? true
            onEdited: state => page.link.setOption("game_pause_motion", state)
        }
        SettingToggle {
            text: "Приостанавливать визуализаторы рабочего стола"
            resetValue: true
            current: page.link.preferences.game_pause_visualizers ?? true
            onEdited: state => page.link.setOption("game_pause_visualizers", state)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "История и критические уведомления следуют обычным правилам, включая «Не беспокоить»."
        }
    }
    SettingsGroup {
        heading: "Игры · " + page.ids.length + " / 64"
        icon: "window"
        description: "В режиме «Авто» Hoshira запоминает игры с app_id steam_app_ и номером. " +
            "Для остальных игр выберите «Всегда включать». «Никогда» исключает игру из определения. " +
            "«Забыть» удаляет запись до следующего обнаружения."
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: field
                Layout.fillWidth: true
                placeholderText: "app_id игры"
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
                text: "Добавить"
                enabled: !page.full && !!field.text.trim() && !page.ids.includes(page.normalize(field.text))
                onClicked: page.link.gameRule(field.text, "always")
            }
            ActionButton {
                text: "Из открытых окон"
                selected: page.choosing
                enabled: !page.full || selected
                onClicked: page.choosing = !page.choosing
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            visible: page.full || (page.choosing && !page.candidates.length)
            text: page.full ? "Список заполнен. Чтобы добавить игру, удалите одну запись." : "Нет новых окон с app_id."
        }
        Flow {
            id: choices
            Layout.fillWidth: true
            visible: page.choosing && !page.full && page.candidates.length > 0
            spacing: 6
            Repeater {
                model: page.candidates
                ActionButton {
                    required property string modelData
                    width: Math.min(implicitWidth, choices.width)
                    text: modelData
                    leadingGlyph: "plus"
                    Accessible.name: "Добавить окно · " + modelData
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
                spacing: 6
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
                        text: "Забыть"
                        Accessible.name: "Забыть · " + row.modelData
                        onClicked: page.link.gameRule(row.modelData, "forget")
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [["auto","Авто"],["always","Всегда включать"],["never","Никогда"]]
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
