pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
    readonly property var positions: [Tr.t("common.leftTop"), Tr.t("common.top"), Tr.t("common.rightTop"),
        Tr.t("common.onLeft"), Tr.t("common.center"), Tr.t("common.onRight"), Tr.t("common.leftBottom"), Tr.t("common.bottom"), Tr.t("common.rightBottom")]
    heading: Tr.t("common.osd")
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
            spacing: 4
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
                PageText { Layout.fillWidth: true; text: Tr.t("osdSettings.position") + group.positions[group.position] }
                ResetButton {
                    field: Tr.t("common.position")
                    hint: Tr.t("common.center")
                    enabled: group.position !== 4
                    onClicked: group.set("position", 4)
                }
            }
            SettingChoices {
                title: Tr.t("common.monitor")
                current: group.prefs.output ?? ""
                options: [["", Tr.t("common.automatic")]].concat(Quickshell.screens.map(s => [s.name, s.name]))
                onChosen: value => group.set("output", value)
            }
        }
    }
    SettingRange {
        title: Tr.t("common.duration")
        minimum: 300
        maximum: 3000
        step: 50
        current: group.prefs.duration_ms ?? 950
        resetValue: 950
        suffix: Tr.t("common.millisecondsSuffix")
        onEdited: number => group.set("duration_ms", number)
    }
    Repeater {
        model: [["sound", Tr.t("common.volume")], ["mic",Tr.t("common.microphone")], ["brightness",Tr.t("common.brightness")], ["keyboard",Tr.t("common.layout")]]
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
                text: Tr.t("common.preview")
                Accessible.name: text + " · " + row.modelData[1]
                onClicked: group.link.previewOsd(row.modelData[0])
            }
        }
    }
}
