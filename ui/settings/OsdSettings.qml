pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "../services"

SettingsGroup {
    id: group
    required property CoreLink link
    readonly property var prefs: link.preferences.osd ?? ({})
    readonly property int position: prefs.position ?? 4
    readonly property var positions: ["Слева вверху", "Сверху", "Справа вверху",
        "Слева", "По центру", "Справа", "Слева внизу", "Снизу", "Справа внизу"]
    heading: "Экранные индикаторы"
    icon: "sound"
    function set(field: string, value: var): void {
        const patch = {};
        patch[field] = value;
        link.setOption("osd", patch);
    }
    RowLayout {
        spacing: 16
        Grid {
            columns: 3
            spacing: 3
            Repeater {
                model: 9
                ActionButton {
                    required property int index
                    implicitWidth: 48
                    implicitHeight: 28
                    selected: group.position === index
                    text: selected ? "●" : "·"
                    Accessible.name: group.positions[index]
                    onClicked: group.set("position", index)
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            RowLayout {
                PageText { Layout.fillWidth: true; text: "Положение · " + group.positions[group.position] }
                ResetButton {
                    field: "Положение"
                    hint: "По центру"
                    enabled: group.position !== 4
                    onClicked: group.set("position", 4)
                }
            }
            SettingChoices {
                title: "Монитор"
                current: group.prefs.output ?? ""
                options: [["", "Автоматически"]].concat(Quickshell.screens.map(s => [s.name, s.name]))
                onChosen: value => group.set("output", value)
            }
        }
    }
    SettingRange {
        title: "Длительность"
        minimum: 300
        maximum: 3000
        step: 50
        current: group.prefs.duration_ms ?? 950
        resetValue: 950
        suffix: " мс"
        onEdited: number => group.set("duration_ms", number)
    }
    Repeater {
        model: [["sound", "Громкость"], ["mic","Микрофон"], ["brightness","Яркость"], ["keyboard","Раскладка"]]
        RowLayout {
            id: row
            required property var modelData
            SettingToggle {
                text: row.modelData[1]
                resetValue: true
                current: group.prefs[row.modelData[0]] ?? true
                onEdited: state => group.set(row.modelData[0], state)
            }
            ActionButton {
                text: "Предпросмотр"
                Accessible.name: text + " · " + row.modelData[1]
                onClicked: group.link.previewOsd(row.modelData[0])
            }
        }
    }
}
