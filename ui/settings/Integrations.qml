pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property CoreLink link
    readonly property IntegrationSync sync: link.integrations
    readonly property var options: link.preferences.integrations ?? ({})
    readonly property var info: sync.info ?? ({})
    readonly property bool writable: link.ready && !link.needsUpdate && !sync.busy
    readonly property var apps: [
        ["kitty", "Kitty", "Новая вкладка — Ctrl+Shift+T · Разделить окно — Ctrl+Shift+Enter"],
        ["fastfetch", "Fastfetch", "Цвета и логотип"],
        ["btop", "btop", "Палитра графиков и панелей"],
        ["fish", "Fish", "Подсветка и результат команд Kitty дольше 10 с в острове"],
        ["bat", "bat", "Подсветка кода цветами терминала"],
        ["starship", "Starship", "Цвета приглашения командной строки"]
    ]
    FontInfo { id: terminalFont; font.family: Tokens.monoFont }
    spacing: 14
    Component.onCompleted: sync.refresh()

    function choose(key: string, value: var): void {
        if (!writable || options[key] === value) return;
        const next = Object.assign({}, options);
        next[key] = value;
        link.setOption("integrations", next);
    }

    component Note: PageText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
    }
    component AppRow: ColumnLayout {
        id: app
        required property string key
        required property string title
        required property string summary
        readonly property bool active: !!page.options[key]
        readonly property bool installed: !!page.info.installed?.[key]
        Layout.fillWidth: true
        spacing: 6
        RowLayout {
            spacing: 10
            ColumnLayout {
                spacing: 2
                Note { text: app.title; color: Tokens.text; font.weight: Font.DemiBold; font.pixelSize: Tokens.body }
                Note {
                    text: app.installed ? app.summary : page.sync.busy ? "Проверка…" : "Не обнаружено"
                    font.pixelSize: Tokens.caption
                }
            }
            QuickSwitch {
                objectName: "sync-" + app.key
                text: app.title
                checkedState: app.active
                enabled: page.writable && (app.active || app.installed)
                onClicked: page.choose(app.key, !app.active)
            }
        }
        Note {
            visible: !!text
            color: Tokens.warning
            text: page.sync.issues?.[app.key] ?? ""
        }
    }
    component ThemeChoice: ColumnLayout {
        id: choice
        required property string key
        required property string title
        required property var available
        required property string detected
        readonly property string current: page.options[key] || ""
        Layout.fillWidth: true
        spacing: 6
        RowLayout {
            Note { text: choice.title; color: Tokens.text; font.pixelSize: Tokens.body }
            ActionButton {
                Layout.maximumWidth: 260
                text: choice.current || choice.detected || "Не менять"
                trailingGlyph: choices.visible ? "up" : "down"
                enabled: page.writable && !!choice.available.length
                onClicked: choices.visible = !choices.visible
            }
            ResetButton {
                field: choice.title
                hint: "Не менять"
                enabled: page.writable && !!choice.current
                onClicked: page.choose(choice.key, "")
            }
        }
        Flow {
            id: choices
            visible: false
            Layout.fillWidth: true
            spacing: 5
            Repeater {
                model: choices.visible ? choice.available : []
                ActionButton {
                    required property string modelData
                    text: modelData
                    width: Math.min(implicitWidth, choices.width)
                    selected: choice.current === modelData
                    enabled: page.writable
                    onClicked: {
                        page.choose(choice.key, modelData);
                        choices.visible = false;
                    }
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: terminal.implicitHeight + 36
        radius: Tokens.radius + 4
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.tint(Tokens.panel, Qt.alpha(Tokens.accent, 0.35)) }
            GradientStop { position: 1; color: Qt.tint(Tokens.panel, Qt.alpha(Tokens.secondaryAccent, 0.23)) }
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 8
            radius: Tokens.radius
            color: Qt.alpha(Tokens.panel, (page.options.opacity ?? 90) / 100)
        }
        ColumnLayout {
            id: terminal
            anchors.centerIn: parent
            width: parent.width - 44
            spacing: 8
            RowLayout {
                Glyph { kind: "code"; ink: Tokens.accent }
                Note { text: Tokens.light ? "Светлая тема" : "Тёмная тема"; color: Tokens.text }
                PageText {
                    Layout.maximumWidth: terminal.width / 2
                    text: terminalFont.family || Tokens.monoFont
                    font.family: Tokens.monoFont
                }
            }
            RowLayout {
                PageText { text: "~/Hoshira"; font.family: Tokens.monoFont; color: Tokens.secondaryAccent }
                PageText { text: "❯"; font.family: Tokens.monoFont; color: Tokens.accent }
                Note { text: "fastfetch"; font.family: Tokens.monoFont; color: Tokens.text }
            }
            RowLayout {
                spacing: 4
                Repeater {
                    model: [Tokens.accent, Tokens.secondaryAccent, Tokens.warning, Tokens.text, Tokens.muted, Tokens.panel]
                    Rectangle {
                        required property color modelData
                        implicitWidth: 26
                        implicitHeight: 12
                        radius: 3
                        color: modelData
                        border.width: 1
                        border.color: Qt.alpha(Tokens.text, 0.12)
                    }
                }
            }
        }
    }
    RowLayout {
        Layout.alignment: Qt.AlignRight
        ActionButton {
            text: page.sync.busy ? "Проверка…" : "Обновить"
            enabled: !page.sync.busy
            onClicked: page.sync.refresh()
        }
        ActionButton {
            visible: Object.keys(page.sync.issues ?? {}).length > 0
            text: "Повторить"
            enabled: page.writable
            onClicked: page.sync.retry()
        }
    }
    Note {
        visible: page.link.umbriel
        text: "В Umbriel синхронизация рамок окон, системной темы, курсора и значков недоступна. Настройки отдельных приложений продолжают действовать."
    }
    Note {
        visible: page.link.umbriel && !!text
        color: Tokens.warning
        text: page.sync.issues?.system ?? ""
    }
    SettingsGroup {
        visible: !page.link.umbriel
        icon: "monitor"
        heading: "Система"
        AppRow {
            key: "frame"
            title: "Рамки окон"
            summary: "Градиент из палитры Hoshira и плавная смена фокуса в Biri"
        }
        AppRow {
            key: "system"
            title: "Системная тема"
            summary: "Светлая или тёмная тема для GTK, Qt и XDG Desktop Portal"
        }
        Note {
            visible: !page.options.system
            text: "Курсор и значки применяются при включении системной темы."
            font.pixelSize: Tokens.caption
        }
        ThemeChoice {
            title: "Тема курсора"
            key: "cursor"
            detected: page.info.cursor ?? ""
            available: page.info.cursors ?? []
        }
        SettingRange {
            title: "Размер курсора"
            current: page.options.cursor_size || page.info.cursor_size || 24
            // The detected size may already be the one applied by Hoshira.
            resetValue: page.options.cursor_size ? 0 : (page.info.cursor_size || 24)
            resetHint: "Не менять"
            minimum: 16
            maximum: 96
            suffix: " px"
            enabled: page.writable
            onEdited: value => page.choose("cursor_size", value)
        }
        ThemeChoice {
            title: "Тема значков"
            key: "icons"
            detected: page.info.icons_current ?? ""
            available: page.info.icons ?? []
        }
    }
    SettingsGroup {
        heading: "Терминал"
        icon: "code"
        Repeater {
            model: page.apps
            ColumnLayout {
                id: entry
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Rectangle { visible: entry.index > 0; Layout.fillWidth: true; implicitHeight: 1; color: Tokens.divider }
                AppRow {
                    id: row
                    key: entry.modelData[0]
                    title: entry.modelData[1]
                    summary: entry.modelData[2]
                }
                SettingRange {
                    visible: row.key === "kitty" && (row.installed || row.active)
                    title: "Непрозрачность Kitty"
                    current: page.options.opacity ?? 90
                    resetValue: 90
                    minimum: 40
                    maximum: 100
                    suffix: " %"
                    enabled: page.writable
                    onEdited: value => page.choose("opacity", value)
                }
                SettingChoices {
                    visible: row.key === "fastfetch" && (row.installed || row.active)
                    title: "Логотип Fastfetch"
                    current: page.options.logo ?? "hoshira"
                    options: [["hoshira","Hoshira"], ["system","Системный"], ["none","Без логотипа"]]
                    enabled: page.writable
                    onChosen: value => page.choose("logo", value)
                }
            }
        }
    }
    SettingsGroup {
        heading: "Приложения"
        icon: "window"
        AppRow {
            key: "zed"
            title: "Zed"
            summary: "Тема редактора, подсветка кода и шрифты"
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Tokens.divider }
        AppRow {
            key: "strata"
            title: "Strata"
            summary: "Цвета файлового менеджера. При первом включении перезапустите Strata"
        }
    }
    AiIntegration { link: page.link }
}
