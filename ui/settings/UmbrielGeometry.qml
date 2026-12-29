pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"

ColumnLayout {
    id: page
    required property var source
    required property var link
    Layout.fillWidth: true
    spacing: 12
    enabled: source.ready && !source.busy

    property int tab: 0
    readonly property var alignment: [["left", "Слева"], ["center", "По центру"], ["right", "Справа"]]
    readonly property string mode: source.get("layout.mode", "scrolling")
    readonly property real extent: source.get("layout.scrolling.default_extent_fraction", -1)
    readonly property var presets: source.get("layout.extent_presets", [1/3, 0.5, 2/3])
    readonly property int barHeight: source.get("appearance.title_bar.height", 28)
    readonly property int buttonSize: source.get("appearance.title_bar.button_size", -1)
    readonly property var buttonLabels: ({ minimize: "Свернуть", maximize: "Развернуть", close: "Закрыть" })
    readonly property var buttons: source.get("appearance.title_bar.buttons", ["minimize", "maximize", "close"])

    component Note: PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
    }
    component Caption: Note {
        color: Tokens.text
        font.pixelSize: Tokens.body
    }
    component Restore: ResetButton {
        required property string path
        objectName: path + ".reset"
        enabled: page.source.has(path)
        hint: page.source.inherited(path, null) === null ? "По умолчанию" : "Из подключённого файла"
        onClicked: page.source.reset(path)
    }
    component Heading: RowLayout {
        id: fieldHeading
        required property string title
        required property string path
        Layout.fillWidth: true
        Caption { text: fieldHeading.title }
        Restore { path: fieldHeading.path; field: fieldHeading.title }
    }
    component Toggle: RowLayout {
        id: toggle
        required property string title
        required property string path
        required property bool fallback
        Layout.fillWidth: true
        Caption { text: toggle.title }
        QuickSwitch {
            objectName: toggle.path
            Accessible.name: toggle.title
            checkedState: page.source.get(toggle.path, toggle.fallback)
            onClicked: page.source.set(toggle.path, !checkedState)
        }
        Restore { path: toggle.path; field: toggle.title }
    }
    component Choice: ColumnLayout {
        id: choice
        required property string title
        required property string path
        required property string fallback
        required property var options
        readonly property string current: page.source.get(path, fallback)
        Layout.fillWidth: true
        spacing: 2
        Heading { title: choice.title; path: choice.path }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: choice.options
                ActionButton {
                    required property var modelData
                    objectName: choice.path + "." + modelData[0]
                    text: modelData[1]
                    Accessible.name: choice.title + " · " + text
                    selected: choice.current === modelData[0]
                    onClicked: page.source.set(choice.path, modelData[0])
                }
            }
        }
    }
    component TextOption: RowLayout {
        id: option
        required property string title
        required property string path
        required property string fallback
        Layout.fillWidth: true
        Caption { text: option.title; Layout.preferredWidth: 140 }
        Field {
            Layout.fillWidth: true
            Layout.minimumWidth: 112
            Layout.preferredWidth: 260
            objectName: option.path
            Accessible.name: option.title
            text: page.source.get(option.path, option.fallback)
            onTextEdited: page.source.set(option.path, text)
        }
        Restore { path: option.path; field: option.title }
    }

    // У ползунка отступов рабочий диапазон уже допустимого. Поле принимает весь диапазон.
    component ValueEditor: RowLayout {
        id: editor
        required property string title
        required property real current
        required property real minimum
        required property real maximum
        property string suffix: "px"
        property real step: 1
        property bool fractional: false
        signal edited(real value)
        Layout.fillWidth: true
        spacing: 6
        LevelSlider {
            id: slider
            Layout.fillWidth: true
            Layout.minimumWidth: 42
            Accessible.name: editor.title
            from: editor.minimum < -256 ? Math.min(editor.current, -256) : editor.minimum
            to: editor.maximum > 1000 ? Math.max(editor.current, 256) : editor.maximum
            value: editor.current
            stepSize: editor.step
            snapMode: LevelSlider.SnapAlways
            onMoved: if (!pressed) editor.edited(value)
            onPressedChanged: if (enabled && !pressed && value !== editor.current) editor.edited(value)
        }
        Field {
            id: entry
            objectName: editor.objectName + ".input"
            Layout.preferredWidth: 84
            Accessible.name: editor.title + " · " + editor.suffix
            font.family: Tokens.numberFont
            horizontalAlignment: TextInput.AlignRight
            selectByMouse: true
            leftPadding: 5
            rightPadding: 5
            readonly property real displayed: slider.pressed ? slider.value : editor.current
            readonly property string formatted: String(Number(displayed.toFixed(4))).replace(".", ",")
            text: formatted
            readonly property real number: Number(text.replace(",", "."))
            readonly property bool valid: /^-?\d+([.,]\d+)?$/.test(text) && (editor.fractional || Number.isInteger(number))
                && number >= editor.minimum && number <= editor.maximum
            color: valid ? Tokens.text : Tokens.warning
            onEditingFinished: {
                if (enabled && valid && text !== formatted) editor.edited(number);
                text = Qt.binding(() => entry.formatted);
            }
            Keys.onEscapePressed: text = Qt.binding(() => entry.formatted)
            Hint {
                showing: entry.activeFocus && !entry.valid
                text: (editor.fractional ? "Число" : "Целое число") + " от " + editor.minimum + " до " + editor.maximum
            }
        }
        PageText { text: editor.suffix; visible: !!text }
    }
    component Measure: ColumnLayout {
        id: measure
        required property string title
        required property string path
        required property real fallback
        property real minimum: 0
        required property real maximum
        property string suffix: "px"
        property real step: 1
        property string autoLabel: ""
        property real manualValue: minimum
        readonly property real factor: suffix === "%" ? 100 : 1
        readonly property real current: page.source.get(path, fallback)
        readonly property bool automatic: !!autoLabel && current === -1
        Layout.fillWidth: true
        spacing: 2
        RowLayout {
            Layout.fillWidth: true
            Caption { text: measure.title }
            ActionButton {
                visible: !!measure.autoLabel
                objectName: measure.path + ".auto"
                text: measure.autoLabel
                Accessible.name: measure.title + " · " + text
                selected: measure.automatic
                onClicked: page.source.set(measure.path, measure.automatic ? measure.manualValue : -1)
            }
            Restore { path: measure.path; field: measure.title }
        }
        ValueEditor {
            objectName: measure.path
            visible: !measure.automatic
            title: measure.title
            minimum: measure.minimum * measure.factor
            maximum: measure.maximum * measure.factor
            current: measure.automatic ? minimum : measure.current * measure.factor
            suffix: measure.suffix
            step: measure.step
            fractional: measure.factor > 1 || step < 1
            onEdited: value => page.source.set(measure.path, Number((value / measure.factor).toFixed(10)))
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: ["Раскладка", "Окна", "Заголовки", "Вкладки"]
            ActionButton {
                required property int index
                required property string modelData
                text: modelData
                selected: page.tab === index
                onClicked: page.tab = index
            }
        }
    }
    SettingsGroup {
        visible: page.tab === 0
        heading: "Расположение окон"
        icon: "workspace"
        Choice {
            title: "Режим по умолчанию"
            path: "layout.mode"
            fallback: "scrolling"
            options: [["scrolling", "Столбцы"], ["dwindle", "Деление"], ["master", "Главное окно"], ["stacking", "Свободно"]]
        }
        Note {
            text: ({
                scrolling: "Окна образуют горизонтальную ленту. В каждом столбце может быть несколько окон.",
                dwindle: "Новое окно делит место с активным окном по горизонтали или вертикали.",
                master: "Одно окно занимает главную область, остальные располагаются рядом.",
                stacking: "Окна можно перемещать свободно и размещать поверх других окон."
            })[page.mode] ?? ""
        }
        Measure { title: "Интервал между окнами"; path: "layout.gap"; fallback: 8; maximum: 500 }
        Choice {
            title: "Кнопка развёртывания в приложении"
            path: "layout.client_maximize"
            fallback: "column"
            options: [["column", "По раскладке"], ["edges", "До краёв без рамок"]]
        }
    }
    SettingsGroup {
        visible: page.tab === 0 && page.mode === "scrolling"
        heading: "Столбцы"
        icon: "panels"
        description: "Ширина задаётся в процентах от экрана. Столбец шире 100 % можно прокручивать."
        RowLayout {
            visible: page.extent < 0
            Layout.fillWidth: true
            Note { text: "Начальную ширину выбирает приложение." }
            ActionButton {
                text: "Задать ширину"
                onClicked: page.source.set("layout.scrolling.default_extent_fraction", 0.5)
            }
        }
        Measure {
            visible: page.extent >= 0
            title: "Начальная ширина"
            path: "layout.scrolling.default_extent_fraction"
            fallback: 0.5
            minimum: 0.1
            maximum: 4
            suffix: "%"
        }
        Note {
            visible: page.source.inherited("layout.scrolling.default_extent_fraction", null) !== null
            text: "В подключённом файле задана начальная ширина. Сброс вернёт это значение."
        }
        Choice {
            title: "Центрировать активный столбец"
            path: "layout.scrolling.center_focused"
            fallback: "never"
            options: [["never", "Не перемещать"], ["on_overflow", "Если тесно"], ["always", "Всегда"]]
        }
        Toggle { title: "Центрировать ленту, если она уже экрана"; path: "layout.scrolling.center_underfull_strip"; fallback: true }
        Toggle { title: "Центрировать столбец после выбора в обзоре"; path: "layout.scrolling.center_on_overview_select"; fallback: false }
        Measure { title: "Шаг прокрутки ленты"; path: "layout.scrolling.scroll_step"; fallback: 60; minimum: 1; maximum: 1000 }
    }
    SettingsGroup {
        visible: page.tab === 0 && page.mode === "dwindle"
        heading: "Деление области"
        icon: "panels"
        Toggle { title: "Сохранять направление каждого деления"; path: "layout.dwindle.preserve_split"; fallback: false }
        Toggle { title: "Открывать окно со стороны указателя"; path: "layout.dwindle.new_toward_cursor"; fallback: false }
    }
    SettingsGroup {
        visible: page.tab === 0 && page.mode === "master"
        heading: "Главное окно"
        icon: "window"
        Choice { title: "Положение"; path: "layout.master.position"; fallback: "left"; options: page.alignment }
        Measure { title: "Начальная ширина"; path: "layout.master.default_width_fraction"; fallback: 0.55; minimum: 0.1; maximum: 0.9; suffix: "%" }
        Toggle { title: "Делать новое окно главным"; path: "layout.master.new_becomes_master"; fallback: false }
        Toggle { title: "Добавлять новые окна в начало стопки"; path: "layout.master.new_on_top"; fallback: true }
    }
    SettingsGroup {
        visible: page.tab === 0 && page.mode === "stacking"
        heading: "Перетаскивание к краям"
        icon: "monitor"
        description: "У края окно может занять половину экрана, в углу — четверть. Для каждой зоны можно выбрать другое действие."
        Toggle { title: "Использовать зоны размещения"; path: "layout.stacking.drop_zones"; fallback: true }
        Repeater {
            model: [["left", "Левый край"], ["right", "Правый край"], ["top", "Верхний край"], ["bottom", "Нижний край"],
                ["top_left", "Слева сверху"], ["top_right", "Справа сверху"], ["bottom_left", "Слева снизу"], ["bottom_right", "Справа снизу"]]
            Choice {
                required property var modelData
                visible: page.source.get("layout.stacking.drop_zones", true)
                title: modelData[1]
                path: "layout.stacking.drop_zone_actions." + modelData[0]
                fallback: "region"
                options: [["region", "Занять зону"], ["maximize", "Развернуть"], ["none", "Оставить как есть"]]
            }
        }
    }
    SettingsGroup {
        visible: page.tab === 0
        heading: "Варианты размера"
        icon: "window"
        description: "Команды смены размера перебирают эти значения по порядку. Введите от 10 до 400 %."
        Heading { title: "Доля экрана"; path: "layout.extent_presets" }
        Repeater {
            model: page.presets.length
            RowLayout {
                id: preset
                required property int index
                Layout.fillWidth: true
                ValueEditor {
                    title: "Размер " + (preset.index + 1)
                    objectName: "layout.extent_presets." + preset.index
                    current: (page.presets[preset.index] ?? 0.5) * 100
                    minimum: 10
                    maximum: 400
                    fractional: true
                    suffix: "%"
                    onEdited: value => {
                        const next = page.presets.slice();
                        next[preset.index] = value / 100;
                        page.source.set("layout.extent_presets", next);
                    }
                }
                ActionButton {
                    text: "−"
                    Accessible.name: "Удалить размер " + (preset.index + 1)
                    enabled: page.presets.length > 1
                    onClicked: page.source.set("layout.extent_presets", page.presets.filter((_, i) => i !== preset.index))
                }
            }
        }
        ActionButton {
            text: "Добавить размер"
            onClicked: page.source.set("layout.extent_presets", page.presets.concat([1]))
        }
    }
    SettingsGroup {
        visible: page.tab === 0
        heading: "Отступы от краёв экрана"
        description: "Положительные значения оставляют место у края, отрицательные расширяют рабочую область. В поле можно ввести от −65 535 до 65 535 px."
        icon: "monitor"
        Repeater {
            model: [["top", "Сверху"], ["bottom", "Снизу"], ["left", "Слева"], ["right", "Справа"]]
            Measure {
                required property var modelData
                title: modelData[1]
                path: "layout.struts." + modelData[0]
                fallback: 0
                minimum: -65535
                maximum: 65535
            }
        }
    }

    SettingsGroup {
        visible: page.tab === 1
        heading: "Рамки и скругление"
        icon: "window"
        description: "Нулевая толщина скрывает рамку. На образце показаны активное и соседнее окна."
        Rectangle {
            id: preview
            readonly property int shadowX: Math.max(-24, Math.min(24, page.source.get("appearance.shadow.offset_x", 2)))
            readonly property int shadowY: Math.max(-24, Math.min(24, page.source.get("appearance.shadow.offset_y", 2)))
            Layout.fillWidth: true
            implicitHeight: 128
            radius: Tokens.radius
            color: Tokens.hover
            clip: true
            Row {
                anchors.centerIn: parent
                spacing: Math.min(48, page.source.get("layout.gap", 8))
                Repeater {
                    model: 2
                    Item {
                        id: pane
                        required property int index
                        readonly property int rounding: Math.min(36, page.source.get("appearance.corner_radius", 10))
                        readonly property int outer: Math.min(12, page.source.get("appearance.outer_border_width", 0))
                        readonly property int softness: Math.min(20, page.source.get("appearance.shadow.softness", 10) / 2)
                        width: Math.min(216, preview.width * 0.34)
                        height: 76
                        Repeater {
                            model: page.source.get("appearance.shadow.enabled", true) ? 6 : 0
                            Rectangle {
                                required property int index
                                readonly property real spread: pane.softness * index / 5
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: preview.shadowX
                                anchors.verticalCenterOffset: preview.shadowY
                                width: pane.width + 2 * spread
                                height: pane.height + 2 * spread
                                radius: pane.rounding + spread
                                color: Qt.alpha("black", 0.08)
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: pane.rounding
                            color: pane.index === 0 ? Tokens.secondaryAccent : Tokens.divider
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: pane.outer
                                radius: Math.max(0, pane.rounding - pane.outer)
                                border.width: Math.min(12, page.source.get("appearance.border_width", 2))
                                border.color: pane.index === 0 ? Tokens.accent : Tokens.muted
                                color: pane.index === 0 ? Tokens.panel : Tokens.sidebar
                                PageText {
                                    anchors.centerIn: parent
                                    width: Math.max(0, parent.width - 2 * parent.border.width)
                                    horizontalAlignment: Text.AlignHCenter
                                    text: pane.index === 0 ? "Активное" : "Соседнее"
                                }
                            }
                        }
                    }
                }
            }
        }
        Measure { title: "Внутренняя рамка"; path: "appearance.border_width"; fallback: 2; maximum: 100 }
        Measure { title: "Внешняя рамка"; path: "appearance.outer_border_width"; fallback: 0; maximum: 100 }
        Measure { title: "Радиус углов"; path: "appearance.corner_radius"; fallback: 10; maximum: 100 }
        Measure { title: "Непрозрачность при перетаскивании"; path: "appearance.drag_opacity"; fallback: 0.75; maximum: 1; suffix: "%" }
    }
    SettingsGroup {
        visible: page.tab === 1
        heading: "Тени"
        icon: "effects"
        Toggle { title: "Показывать тени"; path: "appearance.shadow.enabled"; fallback: true }
        ColumnLayout {
            Layout.fillWidth: true
            visible: page.source.get("appearance.shadow.enabled", true)
            Measure { title: "Мягкость"; path: "appearance.shadow.softness"; fallback: 10; maximum: 200 }
            Measure { title: "Смещение по горизонтали"; path: "appearance.shadow.offset_x"; fallback: 2; minimum: -200; maximum: 200 }
            Measure { title: "Смещение по вертикали"; path: "appearance.shadow.offset_y"; fallback: 2; minimum: -200; maximum: 200 }
        }
    }
    SettingsGroup {
        id: fullscreen
        readonly property string path: "layout.new_exits_fullscreen"
        readonly property var kinds: ["tiled", "floating", "pinned"]
        readonly property var selection: {
            const value = page.source.get(path, []);
            const list = Array.isArray(value) ? value : [value];
            return list.includes("all") ? kinds : list;
        }
        visible: page.tab === 1
        heading: "Полноэкранный режим"
        icon: "monitor"
        Toggle { title: "Игнорировать прозрачность из правил окон"; path: "appearance.opaque_fullscreen"; fallback: true }
        Heading { title: "Выходить при появлении окна"; path: fullscreen.path }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["tiled", "Плиточное"], ["floating", "Плавающее"], ["pinned", "Закреплённое"], ["all", "Любое"]]
                ActionButton {
                    required property var modelData
                    readonly property string kind: modelData[0]
                    objectName: fullscreen.path + "." + kind
                    text: modelData[1]
                    selected: kind === "all" ? fullscreen.kinds.every(k => fullscreen.selection.includes(k)) : fullscreen.selection.includes(kind)
                    onClicked: {
                        if (kind === "all") page.source.set(fullscreen.path, selected ? [] : "all");
                        else page.source.set(fullscreen.path, selected ? fullscreen.selection.filter(k => k !== kind) : fullscreen.selection.concat([kind]));
                    }
                }
            }
        }
        Note { text: "Снимите все отметки, чтобы оставаться в этом режиме. В раскладке со столбцами новое плиточное окно открывается рядом." }
    }

    SettingsGroup {
        visible: page.tab === 2
        heading: "Оформление окна"
        icon: "window"
        Toggle { title: "Просить приложения передать оформление Umbriel"; path: "appearance.prefer_no_csd"; fallback: true }
        Note { text: "Чтобы приложение учло запрос, перезапустите его." }
        Choice {
            title: "Когда показывать заголовок Umbriel"
            path: "appearance.title_bar.mode"
            fallback: "off"
            options: [["off", "Никогда"], ["on", "По запросу приложения"], ["negotiated", "По согласованию"], ["forced", "Всегда"]]
        }
        Note { text: "При согласовании Umbriel скрывает заголовок у окон Wayland, которые не поддерживают согласование оформления. Правила окон могут изменить режим." }
        Measure {
            title: "Высота заголовка"
            path: "appearance.title_bar.height"
            fallback: 28
            minimum: Math.max(16, page.buttonSize)
            maximum: 128
        }
        Note {
            visible: page.buttonSize > 16
            text: page.buttonSize > page.barHeight ? "Уменьшите размер кнопок до высоты заголовка или выберите «Авто»."
                : "Чтобы уменьшить высоту ниже " + page.buttonSize + " px, сначала уменьшите размер кнопок."
            color: page.buttonSize > page.barHeight ? Tokens.warning : Tokens.muted
        }
        TextOption { title: "Шрифт"; path: "appearance.title_bar.font"; fallback: "sans 10" }
        Choice { title: "Выравнивание текста"; path: "appearance.title_bar.title_align"; fallback: "left"; options: page.alignment }
    }
    SettingsGroup {
        visible: page.tab === 2
        heading: "Кнопки заголовка"
        icon: "panels"
        description: "Выберите кнопки в порядке от текста к краю окна. Повторное нажатие убирает кнопку, следующее добавляет её в конец."
        Choice {
            title: "Сторона"
            path: "appearance.title_bar.button_position"
            fallback: "right"
            options: [["left", "Слева"], ["right", "Справа"]]
        }
        Heading { title: "Порядок кнопок"; path: "appearance.title_bar.buttons" }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Object.keys(page.buttonLabels)
                ActionButton {
                    required property string modelData
                    readonly property int position: page.buttons.indexOf(modelData)
                    objectName: "appearance.title_bar.buttons." + modelData
                    text: (selected ? (position + 1) + " · " : "") + page.buttonLabels[modelData]
                    selected: position >= 0
                    onClicked: page.source.set("appearance.title_bar.buttons", selected
                        ? page.buttons.filter(key => key !== modelData) : page.buttons.concat([modelData]))
                }
            }
        }
        Toggle { title: "Цветной фон кнопок"; path: "appearance.title_bar.button_background"; fallback: true }
        Measure {
            title: "Размер кнопки"
            path: "appearance.title_bar.button_size"
            fallback: -1
            minimum: 1
            maximum: page.barHeight
            autoLabel: "Авто"
            manualValue: Math.round(page.barHeight / 2)
        }
        Measure { title: "Между кнопками"; path: "appearance.title_bar.button_gap"; fallback: 8; maximum: 100 }
        Measure { title: "От края заголовка"; path: "appearance.title_bar.button_padding"; fallback: -1; maximum: 100; autoLabel: "Авто" }
        Measure {
            title: "Радиус кнопок"
            path: "appearance.title_bar.button_corner_radius"
            fallback: -1
            maximum: 100
            autoLabel: "Как у окна"
            manualValue: page.source.get("appearance.corner_radius", 10)
        }
        Choice {
            title: "Символы на кнопках"
            path: "appearance.title_bar.button_glyph"
            fallback: "hover"
            options: [["always", "Всегда"], ["hover", "При наведении"], ["never", "Никогда"]]
        }
        Measure {
            title: "Размер символа"
            path: "appearance.title_bar.button_glyph_size"
            fallback: -1
            minimum: 1
            maximum: 128
            autoLabel: "Авто"
            manualValue: Math.max(1, Math.round(page.buttonSize > 0 ? page.buttonSize / 2 : page.barHeight / 4))
        }
        Measure { title: "Толщина линии"; path: "appearance.title_bar.button_glyph_stroke"; fallback: -1; minimum: 0.5; maximum: 16; step: 0.1; autoLabel: "Авто" }
    }

    SettingsGroup {
        visible: page.tab === 3
        heading: "Группировка окон"
        icon: "workspace"
        Choice {
            title: "Новые столбцы и главные области"
            path: "layout.tabs.default_display"
            fallback: "normal"
            options: [["normal", "Отдельные окна"], ["tabbed", "Вкладки"]]
        }
        Choice {
            title: "Место новой вкладки"
            path: "layout.tabs.new_tab_position"
            fallback: "end"
            options: [["end", "В конце"], ["after_active", "После активной"]]
        }
        Toggle { title: "Переключать вкладки по кругу"; path: "layout.tabs.wrap_focus"; fallback: true }
        Toggle { title: "Переключать колесом над панелью"; path: "layout.tabs.scroll_switches_tabs"; fallback: true }
        Toggle { title: "Закрывать средней кнопкой мыши"; path: "layout.tabs.middle_click_closes"; fallback: false }
    }
    SettingsGroup {
        visible: page.tab === 3
        heading: "Панель вкладок"
        icon: "panels"
        Toggle { title: "Показывать панель"; path: "appearance.tab_bar.visible"; fallback: true }
        Toggle { title: "Скрывать при одной вкладке"; path: "appearance.tab_bar.hide_when_single"; fallback: false }
        Choice {
            title: "Вид вкладок"
            path: "appearance.tab_bar.style"
            fallback: "titles"
            options: [["titles", "Заголовки"], ["indicator", "Индикаторы"]]
        }
        Choice {
            title: "Положение панели"
            path: "appearance.tab_bar.position"
            fallback: "top"
            options: [["top", "Сверху"], ["bottom", "Снизу"], ["left", "Слева"], ["right", "Справа"]]
        }
        Measure { title: "Толщина панели"; path: "appearance.tab_bar.height"; fallback: 24; minimum: 2; maximum: 400 }
        Measure {
            title: "Отступ от окна"
            path: "appearance.tab_bar.gap"
            fallback: -1
            maximum: 500
            autoLabel: "Как между окнами"
            manualValue: page.source.get("layout.gap", 8)
        }
        Measure { title: "Между вкладками"; path: "appearance.tab_bar.tab_gap"; fallback: 2; maximum: 64 }
        Measure {
            title: "Радиус вкладок"
            path: "appearance.tab_bar.corner_radius"
            fallback: -1
            maximum: 100
            autoLabel: "Как у окна"
            manualValue: page.source.get("appearance.corner_radius", 10)
        }
        Measure { title: "Видимых вкладок (0 — без ограничения)"; path: "appearance.tab_bar.max_tabs"; fallback: 0; maximum: 64; suffix: "" }
        Choice {
            title: "Если вкладки не помещаются"
            path: "appearance.tab_bar.overflow"
            fallback: "scroll"
            options: [["scroll", "Прокручивать"], ["shrink", "Уменьшать ширину"]]
        }
    }
    SettingsGroup {
        visible: page.tab === 3 && page.source.get("appearance.tab_bar.style", "titles") === "titles"
        heading: "Текст вкладки"
        icon: "window"
        description: "В шаблоне {title} означает заголовок окна, {app_id} — идентификатор приложения, {index} — номер вкладки."
        TextOption { title: "Шаблон"; path: "appearance.tab_bar.title_format"; fallback: "{title}" }
        TextOption { title: "Шрифт"; path: "appearance.tab_bar.font"; fallback: "sans 10" }
        Choice { title: "Выравнивание"; path: "appearance.tab_bar.title_align"; fallback: "center"; options: page.alignment }
        Measure { title: "Отступы по бокам"; path: "appearance.tab_bar.padding"; fallback: 8; maximum: 64 }
    }
}
