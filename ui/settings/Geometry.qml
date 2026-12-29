pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    required property CoreLink link
    spacing: 12
    property var draft: ({})
    readonly property bool dirty: Object.keys(draft).length > 0
    readonly property var settings: Object.assign({}, source.value ?? {}, draft)

    readonly property bool syncFrame: !!link.preferences.integrations?.frame && !link.integrations.issues?.frame
    function previewColor(field: string, fallback: color): color {
        if (syncFrame) return field.endsWith("_inactive") ? Qt.alpha(Tokens.muted, 0.4) : Tokens.accent;
        const hex = settings[field] ?? "";
        if (!/^#[0-9a-f]{6}([0-9a-f]{2})?$/i.test(hex)) return fallback;
        return Qt.alpha(hex.slice(0,7), hex.length === 9 ? parseInt(hex.slice(-2),16) / 255 : 1);
    }
    function setValue(key: string, value: var): void {
        const patch = Object.assign({}, draft);
        if (source.value[key] === value)
            delete patch[key];
        else
            patch[key] = value;
        draft = patch;
    }
    PresetFile {
        id: source
        executable: page.executable
        section: "geometry"
        onAccepted: page.draft = ({})
    }
    SettingsGroup {
        heading: "Автоматическая ширина"
        icon: "monitor"
        description: "Одно окно занимает всю доступную ширину. Два и более открываются по половине экрана с горизонтальной прокруткой. Правила окон имеют приоритет."
        SettingToggle {
            text: "Подстраивать ширину окон"
            current: !!page.link.preferences.auto_width
            enabled: page.link.ready && !page.link.needsUpdate
            onEdited: state => page.link.setOption("auto_width", state)
        }
    }
    RowLayout {
        Layout.fillWidth: true
        PageText {
            Layout.fillWidth: true
            text: page.dirty ? "Проверьте изменения перед применением" : source.feedback || "Настройки из cfg/layout.kdl"
            color: page.dirty || source.feedback ? Tokens.accent : Tokens.muted
        }
        ActionButton {
            text: page.dirty ? "Сбросить" : "Обновить"
            enabled: !source.busy
            onClicked: source.refresh()
        }
        ActionButton {
            text: "Применить"
            selected: true
            enabled: page.dirty && !source.busy
            onClicked: source.save(page.draft)
        }
    }
    PageText {
        Layout.fillWidth: true
        visible: !!source.issue
        text: source.issue
        color: Tokens.warning
        wrapMode: Text.Wrap
        maximumLineCount: 6
    }
    SettingsGroup {
        heading: "Предпросмотр"
        icon: "monitor"
        Rectangle {
            id: preview
            visible: !!source.value
            Layout.fillWidth: true
            implicitHeight: 146
            radius: Tokens.radius
            color: Tokens.hover
            clip: true
            Row {
                anchors.centerIn: parent
                spacing: Math.min(60, page.settings.gaps ?? 0)
                Repeater {
                    model: 2
                    Item {
                        id: pane
                        required property int index
                        width: Math.min(210, preview.width * 0.34)
                        height: 88
                        Rectangle {
                            visible: !!page.settings.shadow
                            readonly property real extent: Math.min(20, (page.settings.spread ?? 0) + (page.settings.softness ?? 0) / 5)
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 4
                            width: Math.max(0, pane.width + extent * 2)
                            height: Math.max(0, pane.height + extent * 2)
                            radius: Tokens.radius + Math.max(extent, 0)
                            color: Tokens.panel
                            opacity: 0.55
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: !!page.settings.focus
                            anchors.margins: -Math.min(14, page.settings.focus_width ?? 0)
                            radius: Tokens.radius - anchors.margins
                            color: page.previewColor(pane.index === 0 ? "focus_color" : "focus_inactive", Tokens.accent)
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: Tokens.radius
                            color: pane.index === 0 ? Tokens.panel : Tokens.sidebar
                            border.color: page.previewColor(pane.index === 0 ? "border_color" : "border_inactive", Tokens.muted)
                            border.width: page.settings.border ? Math.min(14, page.settings.border_width ?? 0) : 0
                            PageText {
                                anchors.centerIn: parent
                                text: pane.index === 0 ? "В фокусе" : "Второе окно"
                            }
                        }
                    }
                }
            }
        }
    }
    component ColorRow: PresetText {
        required property string field
        current: page.settings[field] ?? ""
        original: source.value?.[field] ?? ""
        colorPreview: true
        enabled: !page.syncFrame
        hint: "#RRGGBB"
        onEdited: value => page.setValue(field,value)
    }
    component Adjustment: SettingRange {
        id: row
        required property string field
        property int low: 0
        property int high: 64
        current: page.settings[field] ?? 0
        resetValue: source.value?.[field] ?? 0
        resetHint: "Как в файле · " + resetValue + suffix
        minimum: Math.min(low, source.value?.[field] ?? low)
        maximum: Math.max(high, source.value?.[field] ?? high)
        suffix: " px"
        opacity: enabled ? 1 : 0.5
        onEdited: number => page.setValue(field, number)
    }
    component Toggle: SettingToggle {
        required property string field
        current: !!page.settings[field]
        resetValue: !!source.value?.[field]
        resetHint: "Как в файле"
        onEdited: state => page.setValue(field, state)
    }
    ColumnLayout {
        visible: !!source.value
        enabled: !source.busy
        Layout.fillWidth: true
        spacing: 8
        PageText {
            visible: page.syncFrame
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Цветами управляет палитра Hoshira. Для ручного выбора отключите «Рамки окон» в интеграциях."
        }
        SettingsGroup {
            heading: "Отступы и контур фокуса"
            icon: "window"
            Adjustment { title: "Между окнами"; field: "gaps" }
            Toggle { text: "Контур фокуса"; field: "focus" }
            Adjustment { title: "Толщина контура"; field: "focus_width"; enabled: !!page.settings.focus; high: 20 }
            ColorRow { title: "Активный контур"; field: "focus_color"; visible: !!page.settings.focus }
            ColorRow { title: "Остальные контуры"; field: "focus_inactive"; visible: !!page.settings.focus }
        }
        SettingsGroup {
            heading: "Рамки окон"
            icon: "panels"
            Toggle { text: "Рамки окон"; field: "border" }
            Adjustment { title: "Толщина рамки"; field: "border_width"; enabled: !!page.settings.border; high: 20 }
            ColorRow { title: "Активная рамка"; field: "border_color"; visible: !!page.settings.border }
            ColorRow { title: "Остальные рамки"; field: "border_inactive"; visible: !!page.settings.border }
        }
        SettingsGroup {
            heading: "Тени"
            icon: "effects"
            Toggle { text: "Тени"; field: "shadow" }
            Adjustment { title: "Размытие"; field: "softness"; enabled: !!page.settings.shadow; high: 100 }
            Adjustment { title: "Расширение"; field: "spread"; enabled: !!page.settings.shadow; low: -64 }
        }
        SettingsGroup {
            heading: "Колонки"
            icon: "workspace"
            PresetChoice {
                title: "Центрировать"
                choices: [["never","Никогда"],["on-overflow","Если тесно"],["always","Всегда"]]
                current: page.settings.centering ?? ""
                original: source.value?.centering ?? ""
                onEdited: value => page.setValue("centering",value)
            }
            Toggle { text: "Единственную колонку всегда размещать по центру"; field: "single_center" }
            PresetText {
                title: "Новая колонка"
                current: page.settings.initial_width ?? ""
                original: source.value?.initial_width ?? ""
                hint: "Выбор приложения"
                onEdited: value => page.setValue("initial_width",value)
            }
            PresetText {
                title: "Ширины колонок"
                current: page.settings.widths ?? ""
                original: source.value?.widths ?? ""
                hint: "33%, 50%, 800"
                onEdited: value => page.setValue("widths",value)
            }
            PageText { Layout.fillWidth: true; wrapMode: Text.Wrap; text: "Оставьте начальную ширину пустой для выбора приложением. Варианты для переключения укажите через запятую. Знак % задаёт долю экрана, число без знака — пиксели." }
        }
    }
}
