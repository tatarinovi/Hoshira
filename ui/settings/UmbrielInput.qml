pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: page
    required property var source
    required property var link
    property int tab: 0
    Layout.fillWidth: true
    spacing: 16
    enabled: source.ready && !source.busy

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: ["Клавиатура", "Мышь", "Тачпад", "Жесты"]
            ActionButton {
                required property string modelData
                required property int index
                Layout.fillWidth: true
                text: modelData
                Layout.preferredWidth: 1
                selected: page.tab === index
                onClicked: page.tab = index
            }
        }
    }

    component Note: PageText { Layout.fillWidth: true; wrapMode: Text.Wrap }
    component Section: ColumnLayout { Layout.fillWidth: true; spacing: Tokens.gap }

    // Для устройства редактируется только выбранная локальная таблица.
    // Отсутствующее значение сохраняет настройки соответствующего класса устройств.
    component Option: RowLayout {
        id: row
        required property string path
        required property string title
        property var fallback: null
        readonly property bool individual: path.startsWith("device.")
        readonly property string key: path.slice(7)
        readonly property var current: individual ? (devices.rule[key] ?? null) : page.source.get(path, fallback)
        readonly property bool local: individual ? current !== null : page.source.has(path)
        property string resetTitle: title
        default property alias fields: slot.data
        Layout.fillWidth: true
        spacing: Tokens.gap
        objectName: path
        function edit(value: var): void {
            if (!page.enabled) return;
            if (individual) devices.change(key, value);
            else if (value === null) page.source.reset(path);
            else page.source.set(path, value);
        }
        Note {
            Layout.fillWidth: false
            Layout.preferredWidth: 152
            Layout.minimumWidth: 104
            text: row.title
            color: Tokens.text
            font.pixelSize: Tokens.body
        }
        RowLayout {
            id: slot
            Layout.fillWidth: true
            spacing: 8
        }
        ResetButton {
            field: row.resetTitle
            enabled: row.local
            hint: row.individual ? "Использовать общую настройку" : "Снять локальную настройку"
            onClicked: row.edit(null)
        }
    }

    component Choice: Option {
        id: choice
        property var options: [[true, "Вкл."], [false, "Выкл."]]
        property string automatic: individual ? "Общие" : "Авто"
        property bool custom: false
        Flow {
            id: choices
            Layout.fillWidth: true
            spacing: 8
            PageText {
                visible: choice.current === null
                text: choice.automatic
                height: Tokens.itemHeight + 4
            }
            Repeater {
                model: choice.options
                ActionButton {
                    required property var modelData
                    width: Math.min(implicitWidth, choices.width)
                    text: modelData[1]
                    Accessible.name: choice.title + " · " + text
                    selected: modelData[0] === choice.current
                    onClicked: if (!selected) choice.edit(modelData[0])
                }
            }
            ActionButton {
                visible: choice.custom
                text: "Своя кривая"
                selected: String(choice.current).startsWith("custom")
                onClicked: if (!selected) choice.edit("custom 0.2 0.0 0.5 1.0 2.0")
            }
        }
    }

    component Entry: Option {
        id: entry
        property string hint: ""
        fallback: ""
        Field {
            Layout.fillWidth: true
            Accessible.name: entry.title
            placeholderText: entry.individual && entry.current === null ? "Общая настройка" : entry.hint
            text: entry.current ?? ""
            onTextEdited: entry.edit(text)
        }
    }

    component NumberField: Field {
        id: number
        required property var value
        signal submitted(real value)
        Layout.preferredWidth: 90
        font.family: Tokens.numberFont
        horizontalAlignment: TextInput.AlignRight
        selectByMouse: true
        text: value === null ? "" : String(value)
        color: acceptableInput || !text ? Tokens.text : Tokens.warning
        function restore(): void {
            text = Qt.binding(() => number.value === null ? "" : String(number.value));
        }
        onEditingFinished: {
            const parsed = Number(text.replace(",", "."));
            if (text.trim() && acceptableInput && Number.isFinite(parsed) && parsed !== value) submitted(parsed);
            restore();
        }
        onActiveFocusChanged: if (!activeFocus && !acceptableInput) restore()
        Keys.onEscapePressed: restore()
    }

    component Level: Option {
        id: level
        property real minimum: 0
        required property real maximum
        property int decimals: 0
        property string suffix: ""
        property string hint: individual ? "Общие" : "Авто"
        property string axis: ""
        readonly property var amount: axis ? (current?.[axis] ?? 1) : typeof current === "number" ? current : null
        resetTitle: axis ? "Скорость прокрутки по обеим осям" : title
        function update(amount: real): void {
            if (!axis) edit(amount);
            else edit(Object.assign({}, page.source.local(path, {}), {[axis]: amount}));
        }
        LevelSlider {
            Layout.fillWidth: true
            Layout.minimumWidth: 45
            Accessible.name: level.title
            from: level.minimum
            to: level.maximum
            stepSize: level.decimals ? 0.01 : 1
            snapMode: LevelSlider.SnapAlways
            value: level.amount ?? Math.max(0, level.minimum)
            onMoved: if (!pressed) level.update(Number(value.toFixed(level.decimals)))
            onPressedChanged: if (!pressed && value !== level.amount) level.update(Number(value.toFixed(level.decimals)))
        }
        NumberField {
            Accessible.name: level.title + " " + level.suffix
            value: level.amount
            placeholderText: level.hint
            validator: DoubleValidator {
                bottom: level.minimum
                top: level.maximum
                decimals: level.decimals
                locale: "C"
                notation: DoubleValidator.StandardNotation
            }
            onSubmitted: amount => level.update(amount)
        }
        PageText { text: level.suffix; visible: !!text }
    }

    component KeyboardCodes: Section {
        property string prefix: "input.keyboard."
        id: codes
        Entry { path: codes.prefix + "layout"; title: "Раскладки"; hint: "us,ru" }
        Entry { path: codes.prefix + "variant"; title: "Варианты"; hint: "intl," }
        Entry { path: codes.prefix + "model"; title: "Модель клавиатуры"; hint: "pc105" }
        Note { text: "Укажите коды через запятую. Оставьте пустое место для раскладки без варианта." }
    }
    component RepeatKeys: Section {
        id: repeatKeys
        property string prefix: "input.keyboard."
        Level { path: repeatKeys.prefix + "repeat_delay"; title: "Задержка"; maximum: 10000; fallback: 600; suffix: "мс" }
        Level { path: repeatKeys.prefix + "repeat_rate"; title: "Повторов в секунду"; maximum: 1000; fallback: 25 }
    }

    Section {
        spacing: 16
        visible: page.tab === 0
        SettingsGroup {
            heading: "Раскладки XKB"
            icon: "keyboard"
            UmbrielInputLayouts { source: page.source; link: page.link }
            ActionButton {
                id: advanced
                text: "Коды XKB"
                trailingGlyph: selected ? "up" : "down"
                onClicked: selected = !selected
            }
            KeyboardCodes { visible: advanced.selected }
            Choice {
                path: "input.keyboard.track_layout"
                title: "Запоминать раскладку"
                fallback: "global"
                options: [["global", "Для всех окон"], ["window", "Для каждого окна"]]
            }
        }
        SettingsGroup {
            heading: "Переключение раскладок"
            icon: "keyboard"
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [["win_space_toggle", "Super + Space"], ["alt_shift_toggle", "Alt + Shift"],
                        ["ctrl_shift_toggle", "Ctrl + Shift"], ["caps_toggle", "Caps Lock"], ["shifts_toggle", "Оба Shift"]]
                    ActionButton {
                        required property var modelData
                        readonly property string shortcut: "grp:" + modelData[0]
                        readonly property var values: xkb.current.split(",").map(s => s.trim()).filter(Boolean)
                        text: modelData[1]
                        selected: values.includes(shortcut)
                        onClicked: {
                            const keep = values.filter(s => selected ? s !== shortcut : !s.startsWith("grp:"));
                            if (!selected) keep.push(shortcut);
                            xkb.edit(keep.join(","));
                        }
                    }
                }
            }
            Entry { id: xkb; path: "input.keyboard.options"; title: "Опции XKB"; hint: "grp:win_space_toggle,compose:ralt" }
            Note { text: "Нажмите снова, чтобы снять сочетание. Другие опции XKB укажите через запятую." }
        }
        SettingsGroup {
            heading: "Повтор при удержании"
            icon: "history"
            description: "Чтобы отключить повтор, укажите 0"
            RepeatKeys {}
        }
        SettingsGroup {
            heading: "При запуске"
            icon: "keyboard"
            Choice { path: "input.keyboard.numlock_toggle"; title: "Включать NumLock при запуске"; fallback: false }
        }
        SettingsGroup {
            heading: "Доступ приложений X11"
            icon: "shield"
            Choice { id: x11; path: "input.x11_input_allow"; title: "Разрешить ввод без запроса"; fallback: false }
            Note {
                text: "Любое приложение X11 сможет управлять клавиатурой и указателем без подтверждения."
                color: x11.current ? Tokens.warning : Tokens.muted
            }
        }
    }

    component Pointer: Section {
        id: pointer
        required property string prefix
        Level {
            path: pointer.prefix + "sensitivity"
            title: "Чувствительность"
            minimum: -1
            maximum: 1
            decimals: 4
            fallback: pointer.prefix === "input.mouse." ? 0 : null
        }
        Choice {
            id: accel
            path: pointer.prefix + "accel_profile"
            title: "Ускорение"
            options: [["flat", "Без ускорения"], ["adaptive", "Адаптивное"]]
            custom: true
        }
        Entry {
            visible: activeFocus || (!!accel.current && !["flat", "adaptive"].includes(accel.current))
            path: accel.path
            title: "Кривая libinput"
            hint: "custom 0.2 0.0 0.5 1.0 2.0"
        }
        Choice { path: pointer.prefix + "left_handed"; title: "Для левшей" }
        Choice { path: pointer.prefix + "natural_scroll"; title: "Естественная прокрутка" }
    }

    component Scrolling: Section {
        id: scroll
        required property string prefix
        readonly property string path: prefix + "scroll_factor"
        readonly property var factor: page.source.get(path, 1)
        readonly property bool separate: typeof factor === "object"
        RowLayout {
            Layout.fillWidth: true
            PageText { Layout.fillWidth: true; text: "Скорость прокрутки"; font.pixelSize: Tokens.body; color: Tokens.text }
            ActionButton {
                text: "Общая"
                selected: !scroll.separate
                onClicked: if (!selected) page.source.set(scroll.path, scroll.factor.vertical ?? scroll.factor.horizontal ?? 1)
            }
            ActionButton {
                text: "По осям"
                selected: scroll.separate
                onClicked: if (!selected) page.source.set(scroll.path, {horizontal: scroll.factor, vertical: scroll.factor})
            }
        }
        Level {
            visible: !scroll.separate
            path: scroll.path
            title: "Множитель"
            minimum: 0.1
            maximum: 10
            decimals: 4
            fallback: 1
        }
        Repeater {
            model: scroll.separate ? [["vertical", "По вертикали"], ["horizontal", "По горизонтали"]] : []
            Level {
                required property var modelData
                path: scroll.path
                axis: modelData[0]
                title: modelData[1]
                minimum: 0.1
                maximum: 10
                decimals: 4
            }
        }
    }

    component ScrollButton: Section {
        id: buttons
        required property string prefix
        Choice {
            path: buttons.prefix + "scroll_button"
            title: "Прокрутка при движении мыши"
            automatic: individual ? "Общие" : "Без кнопки"
            options: [["MouseMiddle", "Средняя"], ["MouseLeft", "Левая"], ["MouseRight", "Правая"],
                      ["MouseBack", "Назад"], ["MouseForward", "Вперёд"]]
        }
        Choice {
            path: buttons.prefix + "scroll_button_lock"
            title: "Включать нажатием без удержания"
            fallback: false
        }
    }

    Section {
        spacing: 16
        visible: page.tab === 1
        SettingsGroup {
            heading: "Указатель"
            icon: "mouse"
            Pointer { prefix: "input.mouse." }
            Choice { path: "input.middle_click_paste"; title: "Вставка выделения средней кнопкой и Shift + Insert"; fallback: true }
        }
        SettingsGroup {
            heading: "Прокрутка мышью"
            icon: "mouse"
            Scrolling { prefix: "input.mouse." }
            ScrollButton { prefix: "input.mouse." }
        }
        SettingsGroup {
            heading: "Фокус окон"
            icon: "window"
            Choice {
                path: "input.focus.follows_mouse"
                title: "Фокус следует за указателем"
                fallback: "off"
                options: [["off", "Нет"], ["sloppy", "При наведении"], ["always", "Всегда"]]
            }
            Level {
                path: "input.focus.follows_mouse_max_scroll"
                title: "Предел прокрутки в ширинах экрана"
                maximum: 100
                decimals: 4
                hint: "Без лимита"
            }
            Choice { path: "input.focus.hover_raises"; title: "Поднимать при наведении"; fallback: true }
            Level { path: "input.focus.hover_raise_delay_ms"; title: "Задержка подъёма"; maximum: 10000; fallback: 0; suffix: "мс" }
            Choice { path: "input.focus.refocus_raises"; title: "Поднимать при возврате фокуса"; fallback: true }
        }
        SettingsGroup {
            heading: "Курсор Umbriel"
            icon: "input"
            Entry { path: "input.cursor.theme"; title: "Тема Xcursor"; hint: "Системная" }
            Level { path: "input.cursor.size"; title: "Размер"; minimum: 1; maximum: 512; fallback: 24; suffix: "px" }
            Choice { path: "input.cursor.hardware_cursor"; title: "Аппаратный курсор"; fallback: true }
            Choice { path: "input.cursor.follows_focus"; title: "Перемещать при смене фокуса с клавиатуры"; fallback: false }
            Choice { path: "input.cursor.warp_on_open"; title: "Перемещать в новое активное окно"; fallback: false }
            Choice { path: "input.cursor.hide_on_touch"; title: "Скрывать при касании экрана"; fallback: true }
            Choice { path: "input.cursor.hide_when_typing"; title: "Скрывать при наборе текста"; fallback: false }
            Level { path: "input.cursor.hide_timeout_ms"; title: "Скрывать при простое (0 — никогда)"; maximum: 3600000; fallback: 0; suffix: "мс" }
        }
        SettingsGroup {
            heading: "Управление окнами"
            icon: "window"
            Choice { path: "input.client_window_drag"; title: "Разрешить приложениям перемещать свои окна"; fallback: true }
            Choice { path: "input.tiled_edge_resize"; title: "Менять размер плиток за края"; fallback: false }
            Choice {
                path: "input.window_drag_toggle"
                title: "Вторая кнопка при перетаскивании"
                fallback: "none"
                options: [["none", "Ничего"], ["floating", "Плавающий режим"], ["pinned", "Закрепление"]]
            }
            Choice {
                path: "input.mod_right_double_click"
                title: "Mod + двойной щелчок правой кнопкой"
                fallback: "none"
                options: [["none", "Ничего"], ["maximize", "Развернуть"]]
            }
        }
    }

    component Taps: Section {
        id: taps
        required property string prefix
        Choice { path: taps.prefix + "tap"; title: "Касание для нажатия"; fallback: true }
        Choice { path: taps.prefix + "tap_and_drag"; title: "Перетаскивание после касания" }
        Choice {
            path: taps.prefix + "drag_lock"
            title: "Фиксация перетаскивания"
            options: [["off", "Нет"], ["timeout", "На время"], ["sticky", "До касания"]]
        }
        Choice {
            path: taps.prefix + "tap_button_map"
            title: "Касание 1, 2 и 3 пальцами"
            options: [["left_right_middle", "Левая, правая, средняя"], ["left_middle_right", "Левая, средняя, правая"]]
        }
        Choice {
            path: taps.prefix + "click_method"
            title: "Нажатие"
            options: [["button_areas", "По зонам"], ["clickfinger", "По числу пальцев"]]
        }
        Choice { path: taps.prefix + "disable_while_typing"; title: "Отключать при наборе текста" }
        Choice {
            path: taps.prefix + "scroll_method"
            title: "Способ прокрутки"
            options: [["two_finger", "Два пальца"], ["edge", "У края"], ["none", "Выкл."]]
        }
    }
    Section {
        spacing: 16
        visible: page.tab === 2
        SettingsGroup {
            heading: "Сенсорная панель"
            icon: "touchpad"
            Choice { path: "input.touchpad.enabled"; title: "Включить тачпад"; fallback: true }
            Choice { path: "input.touchpad.disable_on_external_mouse"; title: "Отключать при подключении мыши" }
            Pointer { prefix: "input.touchpad." }
        }
        SettingsGroup {
            heading: "Касания и прокрутка"
            icon: "touchpad"
            Taps { prefix: "input.touchpad." }
            Scrolling { prefix: "input.touchpad." }
        }
        SettingsGroup {
            heading: "Сенсорный экран"
            icon: "monitor"
            Choice { path: "input.touch.enabled"; title: "Распознавать касания экрана"; fallback: true }
            Entry { path: "input.touch.map_to_output"; title: "Монитор"; hint: "Например, eDP-1" }
        }
        SettingsGroup {
            heading: "Графический планшет"
            icon: "touchpad"
            Choice { path: "input.tablet.enabled"; title: "Включить планшет"; fallback: true }
            Choice { path: "input.tablet.left_handed"; title: "Для левшей"; fallback: false }
            Choice { path: "input.tablet.map_to_focused_window"; title: "Область активного окна"; fallback: false }
            Choice { path: "input.tablet.map_to_focused_output"; title: "Область активного монитора"; fallback: false }
            Entry { path: "input.tablet.map_to_output"; title: "Монитор"; hint: "Например, DP-1" }
            Note { text: "Активное окно имеет приоритет над активным монитором, а он — над указанным вручную." }
            Option {
                id: matrix
                path: "input.tablet.calibration_matrix"
                title: "Матрица калибровки"
                fallback: [1, 0, 0, 0, 1, 0]
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    Repeater {
                        model: 6
                        NumberField {
                            required property int index
                            Layout.fillWidth: true
                            Accessible.name: matrix.title + " · " + (index + 1)
                            value: matrix.current[index]
                            validator: DoubleValidator { locale: "C" }
                            onSubmitted: amount => {
                                const values = matrix.current.slice();
                                values[index] = amount;
                                matrix.edit(values);
                            }
                        }
                    }
                }
            }
        }
    }

    Section {
        spacing: 16
        visible: page.tab === 3
        Note { text: "Если все четыре действия выключены, жесты получит активное приложение" }
        Repeater {
            model: [["three_finger", "Три пальца", ["workspaces", "workspaces", "workspaces", "workspaces"]],
                    ["four_finger", "Четыре пальца", ["overview", "overview_spread", "none", "none"]]]
            SettingsGroup {
                id: gesture
                required property var modelData
                heading: modelData[1]
                icon: "touchpad"
                Repeater {
                    model: [["up", "Вверх"], ["down", "Вниз"], ["left", "Влево"], ["right", "Вправо"]]
                    Choice {
                        required property var modelData
                        required property int index
                        path: "input.touchpad.gestures." + gesture.modelData[0] + "." + modelData[0]
                        title: modelData[1]
                        fallback: gesture.modelData[2][index]
                        options: [["none", "Выкл."], ["workspaces", "Смена столов"], ["overview", "Обзор столов"], ["overview_spread", "Обзор окон"]]
                    }
                }
            }
        }
        SettingsGroup {
            heading: "Перетаскивание у края экрана"
            icon: "workspace"
            Choice { path: "input.drag_edge_scroll.enabled"; title: "Прокручивать у края"; fallback: true }
            Level { path: "input.drag_edge_scroll.trigger_zone"; title: "Ширина зоны"; minimum: 1; maximum: 1000; fallback: 30; suffix: "px" }
            Level { path: "input.drag_edge_scroll.delay_ms"; title: "Задержка"; maximum: 10000; fallback: 100; suffix: "мс" }
            Level { path: "input.drag_edge_scroll.max_speed"; title: "Максимальная скорость"; minimum: 1; maximum: 100000; fallback: 1500; decimals: 4; suffix: "px/с" }
        }
    }

    SettingsGroup {
        id: devices
        visible: page.tab !== 3
        heading: "Отдельные устройства"
        icon: "input"
        readonly property var local: page.source.local("input.device", [])
        readonly property var included: page.source.inherited("input.device", [])
        property string selected: ""
        readonly property int index: local.findIndex(item => item.name === selected)
        readonly property var rule: local[index] ?? ({})
        readonly property string candidate: nameField.text.trim()
        readonly property bool duplicate: local.concat(included).some(item => item.name === candidate)

        function change(key: string, value: var): void {
            if (index < 0) return;
            const copy = Object.assign({}, rule);
            if (value === null) delete copy[key];
            else copy[key] = value;
            if (key === "scroll_button" && value !== null) delete copy.scroll_method;
            if (key === "scroll_method" && value !== null) delete copy.scroll_button;
            const rows = local.slice();
            rows[index] = copy;
            page.source.set("input.device", rows);
        }
        description: "Введите имя из libinput list-devices. Здесь действуют параметры текущей вкладки."
        Note {
            visible: devices.included.length > 0
            text: "Правила из подключённых файлов доступны только для чтения. " + devices.included.map(item => item.name).join(", ")
        }
        Flow {
            id: rules
            Layout.fillWidth: true
            visible: devices.local.length > 0
            spacing: 6
            Repeater {
                model: devices.local.length
                ActionButton {
                    required property int index
                    width: Math.min(implicitWidth, rules.width)
                    text: devices.local[index]?.name ?? ""
                    selected: devices.index === index
                    onClicked: devices.selected = selected ? "" : text
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: nameField
                Layout.fillWidth: true
                placeholderText: "Имя устройства"
                Accessible.name: placeholderText
                onAccepted: if (add.enabled) add.click()
            }
            ActionButton {
                id: add
                text: "Добавить"
                leadingGlyph: "plus"
                enabled: !!devices.candidate && !devices.duplicate
                onClicked: {
                    devices.selected = devices.candidate;
                    page.source.set("input.device", devices.local.concat([{name: devices.selected}]));
                    nameField.clear();
                }
            }
        }
        Note { visible: !!devices.candidate && devices.duplicate; text: "Устройство с таким именем уже настроено."; color: Tokens.warning }
        Loader {
            active: devices.index >= 0 && devices.visible
            Layout.fillWidth: true
            sourceComponent: Section {
                RowLayout {
                    Layout.fillWidth: true
                    Note { text: devices.selected; color: Tokens.accent }
                    ActionButton {
                        text: "Удалить правило"
                        leadingGlyph: "trash"
                        onClicked: {
                            const rows = devices.local.slice();
                            rows.splice(devices.index, 1);
                            if (rows.length) page.source.set("input.device", rows);
                            else page.source.reset("input.device");
                            devices.selected = "";
                        }
                    }
                }
                Choice { path: "device.enabled"; title: "Устройство включено" }
                KeyboardCodes { visible: page.tab === 0; prefix: "device." }
                Entry { visible: page.tab === 0; path: "device.options"; title: "Опции XKB" }
                RepeatKeys { visible: page.tab === 0; prefix: "device." }
                Pointer { visible: page.tab !== 0; prefix: "device." }
                ScrollButton { visible: page.tab === 1; prefix: "device." }
                Taps { visible: page.tab === 2; prefix: "device." }
            }
        }
    }
}
