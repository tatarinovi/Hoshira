pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"

ColumnLayout {
    id: page
    required property var source
    required property var link
    Layout.fillWidth: true
    spacing: 16

    // Leave defaults in the included profile so future changes still propagate.
    function write(key: string, value: var, fallback: var): void {
        if (value === source.inherited(key, fallback)) source.reset(key);
        else source.set(key, value);
    }

    component Flag: SettingToggle {
        required property string configKey
        property bool fallback: true
        objectName: configKey
        current: page.source.get(configKey, fallback)
        resetValue: page.source.inherited(configKey, fallback)
        onEdited: state => page.write(configKey, state, fallback)
    }

    component Speed: SettingRange {
        required property string configKey
        objectName: configKey
        current: page.source.get(configKey, 1)
        resetValue: page.source.inherited(configKey, 1)
        minimum: 0.1
        maximum: 10
        step: 0.1
        suffix: "×"
        onEdited: value => page.write(configKey, Number(value.toFixed(1)), 1)
    }

    UmbrielOverviewCorners { source: page.source }

    SettingsGroup {
        heading: "Обзор рабочих столов"
        icon: "workspace"
        SettingRange {
            title: "Масштаб рабочих столов"
            objectName: "overview.zoom"
            current: page.source.get(objectName, 0.5) * 100
            resetValue: page.source.inherited(objectName, 0.5) * 100
            minimum: 10
            maximum: 75
            step: 1
            suffix: " %"
            onEdited: value => page.write(objectName, value / 100, 0.5)
        }
        Flag { text: "Размывать фон"; configKey: "overview.background_blur" }
        Flag { text: "Показывать обои на каждом столе"; configKey: "overview.workspace_wallpaper" }
        Flag { text: "Заголовки окон"; configKey: "overview.titles" }
        Flag { text: "Кнопки закрытия окон"; configKey: "overview.close_buttons" }
    }

    SettingsGroup {
        heading: "Навигация в обзоре"
        icon: "input"
        Flag { text: "Выбирать окна по меткам клавиш"; configKey: "overview.shortcuts"; id: badges }
        PresetText {
            id: keys
            visible: badges.current
            readonly property string key: "overview.shortcut_keys"
            readonly property string standard: "1234567890"
            readonly property string normalized: current.toLowerCase()
            objectName: key
            title: "Клавиши меток"
            current: page.source.get(key, standard)
            original: page.source.inherited(key, standard)
            hint: standard
            onEdited: value => page.write(key, value, standard)
        }
        PageText {
            visible: keys.visible && (!/^[!-~]{2,}$/.test(keys.current)
                || keys.normalized.split("").some((key, index) => keys.normalized.indexOf(key) !== index))
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Введите хотя бы два символа ASCII без пробелов и повторов. Регистр не учитывается."
            color: Tokens.warning
        }
        Flag { text: "Перемещать обзор правой кнопкой мыши"; configKey: "overview.right_button_pan"; fallback: false }
        Speed { title: "Прокрутка по горизонтали"; configKey: "overview.scroll_factor_horizontal" }
        Speed { title: "Прокрутка по вертикали"; configKey: "overview.scroll_factor_vertical" }
    }

    SettingsGroup {
        heading: "Обзор окон"
        icon: "window"
        description: "Spread раскладывает окна рядом. Его можно назначить на горячий угол."
        Flag { text: "Показывать окна со всех рабочих столов"; configKey: "overview.spread.all_workspaces" }
        Flag { text: "Собирать окна всех мониторов на одном экране"; configKey: "overview.spread.all_outputs" }
        Flag { text: "Показывать ленту рабочих столов"; configKey: "overview.spread.workspace_strip" }
    }

    SettingsGroup {
        heading: "Окна и запуск"
        icon: "home"
        Flag { text: "Показывать сочетания клавиш при входе"; configKey: "general.show_cheatsheet" }
        Flag { text: "Перемещать диалоги вместе с родительским окном"; configKey: "general.attach_modal_dialogs" }
        Flag { text: "Восстанавливать развёрнутые окна по запросу приложения"; configKey: "general.honor_restored_maximize"; fallback: false }
        Flag { text: "Разрешить приложениям перехватывать фокус без действия пользователя"; configKey: "general.focus_on_activate"; fallback: false }
    }

    SettingsGroup {
        heading: "Демонстрация экрана"
        icon: "shield"
        description: "Только при первой смене окна или монитора в трансляции"
        SettingToggle {
            objectName: "screencast.disable_dynamic_confirmation"
            text: "Подтверждать смену источника при демонстрации"
            current: !page.source.get(objectName, false)
            resetValue: !page.source.inherited(objectName, false)
            onEdited: state => page.write(objectName, !state, false)
        }
    }

    SettingsGroup {
        heading: "Приложения X11"
        icon: "monitor"
        description: "Монитор меняется сразу, остальные параметры XWayland — при следующем входе"
        Flag { id: x11; text: "Запускать XWayland для приложений X11"; configKey: "general.xwayland" }
        Flag {
            visible: x11.current
            text: "Использовать физическое разрешение при масштабировании"
            configKey: "general.xwayland_native_resolution"
            fallback: false
        }
        Flag {
            visible: x11.current
            text: "Передавать масштаб и тему через XSETTINGS"
            configKey: "general.xwayland_xsettings"
        }
        SettingChoices {
            visible: x11.current
            readonly property string key: "general.xwayland_primary_output"
            readonly property var names: Quickshell.screens.map(screen => screen.name).filter(name => !!name)
            title: "Основной монитор для X11"
            objectName: key
            options: [["", "Автоматически"]].concat(names.map(name => [name, name]),
                current && !names.includes(current) ? [[current, current]] : [])
            current: page.source.get(key, "")
            initial: page.source.inherited(key, "")
            onChosen: value => page.write(key, value, "")
        }
    }

    SettingsGroup {
        heading: "Синхронизация NVIDIA"
        icon: "monitor"
        Flag { text: "Дожидаться отрисовки на NVIDIA"; configKey: "general.nvidia_sync_workaround" }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Для мониторов без явной синхронизации. При рывках попробуйте отключить."
        }
    }
}
