pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

PresetList {
    id: page
    section: "autostart"
    description: "Команды выполнятся при следующем запуске Niri. Сохранение не запускает программы. Добавляйте только доверенные команды."
    emptyText: "В cfg/autostart.kdl пока нет команд."
    defaults: ({command:"",shell:true,enabled:true})
    valid: !!values.command.trim()
    labelFor: entry => entry.shell ? entry.command : JSON.parse(entry.command).join(" ")
    detailFor: entry => (entry.enabled ? "Включено" : "Отключено") + (entry.shell ? "  ·  Через оболочку" : "  ·  Прямой запуск")
    form: ColumnLayout {
        spacing: 12
        SettingToggle {
            text: "Запускать при входе"
            current: page.values.enabled
            resetValue: page.original.enabled
            resetHint: "Как в файле"
            onEdited: value => page.setValue("enabled",value)
        }
        PresetChoice {
            title: "Запуск"
            choices: [[true,"Через оболочку"],[false,"Напрямую"]]
            current: page.values.shell
            original: page.original.shell
            onEdited: value => page.setValue("shell",value)
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.values.shell ? "Введите команду, как в терминале. Niri передаст её командной оболочке." : "Укажите программу и её аргументы в массиве JSON. Подстановка переменных не выполняется."
        }
        PresetText {
            title: page.values.shell ? "Команда" : "Аргументы JSON"
            current: page.values.command
            original: page.original.command
            hint: page.values.shell ? "firefox --private-window" : '["kitty", "-e", "fish"]'
            onEdited: value => page.setValue("command",value)
        }
    }
}
