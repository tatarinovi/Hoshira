pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    required property CoreLink link
    property int tab: 0
    property var draft: ({})
    readonly property bool dirty: Object.keys(draft).length > 0
    readonly property var values: Object.assign({}, source.value ?? {}, draft)
    readonly property var accel: [["","Авто"],["flat","Ровная"],["adaptive","С ускорением"]]
    readonly property bool writable: link.ready && !link.needsUpdate
    readonly property var magnifier: link.preferences.magnifier ?? ({zoom:200, size:280, shape:"circle", crisp:false})
    spacing: 12
    function setMagnifier(field: string, value: var): void {
        if (!writable || !link.biriDetected || magnifier[field] === value) return;
        link.setOption("magnifier", {[field]: value});
    }
    function setValue(field: string, value: var): void {
        const patch = Object.assign({}, draft);
        if (value === source.value[field]) delete patch[field];
        else patch[field] = value;
        draft = patch;
    }
    PresetFile {
        id: source
        section: "input"
        executable: page.link.umbriel ? "" : page.executable
        onAccepted: page.draft = ({})
    }
    SettingsGroup {
        visible: page.link.umbriel
        heading: "Настройки Umbriel"
        icon: "keyboard"
        description: "Раскладки, мышь, жесты, сочетания клавиш и правила окон задаются в config.toml Umbriel. Hoshira не редактирует этот файл. Настройки оболочки доступны ниже."
    }
    RowLayout {
        visible: !page.link.umbriel
        PageText {
            Layout.fillWidth: true
            text: page.dirty ? "Есть несохранённые изменения" : source.feedback || "cfg/input.kdl"
            color: page.dirty || source.feedback ? Tokens.accent : Tokens.muted
        }
        ActionButton { text: page.dirty ? "Сбросить" : "Обновить"; enabled: !source.busy; onClicked: source.refresh() }
        ActionButton { text: "Применить"; enabled: page.dirty && !source.busy; selected: true; onClicked: source.save(page.draft) }
    }
    PageText { visible: !page.link.umbriel && !!text; Layout.fillWidth: true; text: source.issue; color: Tokens.warning; wrapMode: Text.Wrap }
    RowLayout {
        visible: !page.link.umbriel
        Layout.fillWidth: true
        Repeater {
            model: ["Клавиатура","Мышь","Тачпад","Жесты"]
            ActionButton {
                required property string modelData
                required property int index
                text: modelData
                selected: page.tab === index
                Layout.fillWidth: true
                onClicked: page.tab = index
            }
        }
    }
    SettingsGroup {
        objectName: "switcherSettings"
        visible: page.link.umbriel || page.tab === 0
        heading: "Переключатель окон Alt+Tab"
        icon: "keyboard"
        enabled: page.writable
        description: page.link.umbriel ? "Переключатель Hoshira в Umbriel работает без миниатюр."
            : "Для переключателя Hoshira. Изменения применяются сразу."
        SettingChoices {
            visible: !page.link.umbriel
            title: "Размер миниатюр"
            options: [[75, "Маленькие"], [100, "Обычные"], [125, "Крупные"]]
            current: page.link.preferences.switcher?.thumbnail_scale ?? 100
            initial: 100
            onChosen: value => page.link.setOption("switcher", {thumbnail_scale: value})
        }
        SettingToggle {
            text: "Только окна текущего рабочего стола"
            current: page.link.preferences.switcher?.current_workspace_only ?? false
            resetValue: false
            onEdited: state => page.link.setOption("switcher", {current_workspace_only: state})
        }
    }
    SettingsGroup {
        visible: page.link.umbriel || page.tab === 1
        heading: "Курсор Hoshira"
        icon: "mouse"
        SettingToggle {
            objectName: "cursorMotionBlur"
            text: "Шлейф курсора (Motion Blur)"
            current: page.link.preferences.cursor_motion_blur ?? true
            resetValue: true
            enabled: page.writable
            onEdited: state => page.link.setOption("cursor_motion_blur", state)
        }
        Note {
            visible: !page.link.umbriel
            text: "Применяется сразу. Захват только курсора не включает приватность."
            color: Tokens.muted
        }
    }
    Process {
        id: lensCheck
        property bool missing: false
        command: ["test", "-x", Quickshell.env("HOME") + "/.local/lib/hoshira/hoshira-magnifier"]
        onExited: code => missing = code !== 0
    }
    SettingsGroup {
        objectName: "magnifierSettings"
        visible: page.tab === 1 && page.link.biriDetected
        enabled: page.writable
        heading: "Лупа"
        icon: "search"
        description: "Двойной Alt включает и выключает лупу. Esc закрывает её."
        onVisibleChanged: if (visible && !lensCheck.running) lensCheck.running = true
        Note {
            objectName: "magnifierInstall"
            visible: lensCheck.missing
            text: "Чтобы подключить лупу, выполните tools/install-magnifier из каталога Hoshira."
            color: Tokens.warning
        }
        GridLayout {
            Layout.fillWidth: true
            columns: width >= 600 ? 2 : 1
            columnSpacing: 24
            rowSpacing: 8
            SettingChoices {
                Layout.preferredWidth: 380
                title: "Увеличение"
                options: [[150,"×1,5"],[200,"×2"],[300,"×3"],[400,"×4"],[600,"×6"],[800,"×8"],[1200,"×12"]]
                current: page.magnifier.zoom
                initial: 200
                onChosen: value => page.setMagnifier("zoom", value)
            }
            SettingChoices {
                Layout.preferredWidth: 200
                title: "Форма"
                options: [["circle","Круг"],["square","Квадрат"]]
                current: page.magnifier.shape
                onChosen: value => page.setMagnifier("shape", value)
            }
        }
        SettingRange {
            title: "Размер лупы"
            minimum: 120
            maximum: 900
            step: 20
            suffix: " px"
            current: page.magnifier.size
            resetValue: 280
            onEdited: value => page.setMagnifier("size", value)
        }
        SettingToggle {
            text: "Чёткие пиксели без сглаживания"
            current: page.magnifier.crisp
            onEdited: value => page.setMagnifier("crisp", value)
        }
        Note {
            text: "Колесо меняет увеличение, Shift + колесо — размер. При следующем открытии лупы вернутся выбранные здесь значения."
            color: Tokens.muted
        }
    }
    component Option: PresetText {
        required property string field
        current: page.values[field] ?? ""
        original: source.value?.[field] ?? ""
        onEdited: value => page.setValue(field,value)
    }
    component Toggle: SettingToggle {
        required property string field
        current: !!page.values[field]
        resetValue: !!source.value?.[field]
        resetHint: "Как в файле"
        onEdited: value => page.setValue(field,value)
    }
    component Level: SettingRange {
        required property string field
        current: page.values[field] ?? minimum
        resetValue: source.value?.[field] ?? minimum
        resetHint: "Как в файле"
        onEdited: value => page.setValue(field,Number(value.toFixed(2)))
    }
    component Modes: PresetChoice {
        required property string field
        current: page.values[field] ?? ""
        original: source.value?.[field] ?? ""
        onEdited: value => page.setValue(field,value)
    }
    component Note: PageText { Layout.fillWidth: true; wrapMode: Text.Wrap }
    ColumnLayout {
        visible: !page.link.umbriel && !!source.value
        enabled: !source.busy
        spacing: 10
        ColumnLayout {
            visible: page.tab === 0
            Layout.fillWidth: true
            spacing: 10
            SettingsGroup {
                heading: "Раскладки XKB"
                icon: "keyboard"
                Note { text: "До четырёх раскладок через запятую. Пустое поле оставляет выбор системе." }
                Option { field: "layouts"; title: "Раскладки"; hint: "us,ru" }
                Option { field: "variants"; title: "Варианты"; hint: "Например, intl," }
                Option { field: "options"; title: "Опции XKB"; hint: "grp:win_space_toggle" }
                RowLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: [["win_space_toggle","Super + Space"],["alt_shift_toggle","Alt + Shift"],["ctrl_shift_toggle","Ctrl + Shift"]]
                        ActionButton {
                            id: preset
                            required property var modelData
                            readonly property string option: "grp:" + modelData[0]
                            Layout.fillWidth: true
                            text: modelData[1]
                            selected: (page.values.options ?? "").split(",").includes(option)
                            onClicked: {
                                const rest = page.values.options.split(",").filter(v => !!v && !v.startsWith("grp:"));
                                if (!selected) rest.push(option);
                                page.setValue("options",rest.join(","));
                            }
                        }
                    }
                }
                Modes { field: "track"; title: "Раскладка"; choices: [["global","Общая"],["window","Для каждого окна"]] }
            }
            SettingsGroup {
                heading: "Повтор при удержании"
                icon: "history"
                Level { field: "repeat_delay"; title: "Задержка"; minimum: 100; maximum: 2000; step: 10; suffix: " мс" }
                Level { field: "repeat_rate"; title: "Скорость"; minimum: 0; maximum: 100; suffix: " / с" }
                Toggle { field: "workspace_back"; text: "Повторное нажатие возвращает на прежний стол" }
            }
        }
        ColumnLayout {
            visible: page.tab === 1
            Layout.fillWidth: true
            spacing: 10
            SettingsGroup {
                heading: "Указатель"
                icon: "mouse"
                Level { field: "mouse_speed"; title: "Скорость"; minimum: -1; maximum: 1; step: 0.1 }
                Modes { field: "mouse_accel"; title: "Движение"; choices: page.accel }
                Toggle { field: "pointer_focus"; text: "Фокус следует за указателем" }
                Toggle { field: "mouse_natural"; text: "Естественная прокрутка" }
                Toggle { field: "left_handed"; text: "Поменять местами левую и правую кнопки" }
            }
        }
        ColumnLayout {
            visible: page.tab === 2
            Layout.fillWidth: true
            spacing: 10
            SettingsGroup {
                heading: "Сенсорная панель"
                icon: "touchpad"
                Level { field: "pad_speed"; title: "Скорость"; minimum: -1; maximum: 1; step: 0.1 }
                Modes { field: "pad_accel"; title: "Движение"; choices: page.accel }
                Toggle { field: "tap"; text: "Касание для нажатия" }
                Toggle { field: "pad_lock"; text: "Фиксация перетаскивания"; enabled: !!page.values.tap }
                Toggle { field: "pad_natural"; text: "Естественная прокрутка" }
                Toggle { field: "pad_typing"; text: "Отключать при наборе текста" }
                Toggle { field: "pad_external"; text: "Отключать при подключении мыши" }
                Modes { field: "pad_click"; title: "Нажатие"; choices: [["","Авто"],["clickfinger","Пальцы"],["button-areas","Зоны"]] }
                Modes { field: "pad_scroll"; title: "Прокрутка"; choices: [["","Авто"],["two-finger","2 пальца"],["edge","Край"],["no-scroll","Выкл."]] }
            }
        }
        ColumnLayout {
            visible: page.tab === 3
            Layout.fillWidth: true
            spacing: 10
            SettingsGroup {
                heading: "Жесты приложений и обзор"
                icon: "input"
                Level { field: "pad_pinch"; title: "Чувствительность щипка"; minimum: 0.1; maximum: 3; step: 0.1 }
                Toggle { field: "corners_off"; text: "Отключить активные углы экрана" }
            }
            SettingsGroup {
                heading: "Перетаскивание у края экрана"
                icon: "workspace"
                Note { text: "Задержка до прокрутки колонок или перехода между рабочими столами в обзоре." }
                Level { field: "scroll_delay"; title: "Прокрутка"; minimum: 0; maximum: 1000; step: 10; suffix: " мс" }
                Level { field: "workspace_delay"; title: "Смена рабочего стола"; minimum: 0; maximum: 1000; step: 10; suffix: " мс" }
            }
        }
    }
}
