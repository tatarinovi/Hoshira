pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"

PresetList {
    id: page
    section: "workspaces"
    description: "Именованные столы сохраняются даже без окон. При переименовании проверьте ссылки в сочетаниях клавиш и правилах."
    emptyText: "Сейчас используются только динамические рабочие столы."
    defaults: ({name:"",output:""})
    valid: !!values.name.trim()
    labelFor: entry => entry.name
    detailFor: entry => entry.output || "Автоматический выбор экрана"
    form: ColumnLayout {
        spacing: 10
        PresetText {
            title: "Имя стола"
            hint: "Работа"
            current: page.values.name
            original: page.original.name
            onEdited: value => page.setValue("name",value)
        }
        PresetText {
            title: "Монитор"
            hint: "Автоматически"
            current: page.values.output
            original: page.original.output
            onEdited: value => page.setValue("output",value)
        }
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.gap
            Repeater {
                model: ["",...Quickshell.screens.map(s => s.name)]
                ActionButton {
                    required property string modelData
                    text: modelData || "Автоматически"
                    selected: page.values.output === modelData
                    onClicked: page.setValue("output",modelData)
                }
            }
        }
    }
}
