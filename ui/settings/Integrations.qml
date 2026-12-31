pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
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
        ["kitty", "Kitty", Tr.t("integrations.themeFontTransparency")],
        ["fastfetch", "Fastfetch", Tr.t("integrations.colorsLogo")],
        ["btop", "btop", Tr.t("integrations.palettePanels")],
        ["fish", "Fish", Tr.t("integrations.kittyHighlightDescription")],
        ["bat", "bat", Tr.t("integrations.terminalHighlight")],
        ["starship", "Starship", Tr.t("integrations.colors")]
    ]
    FontInfo { id: terminalFont; font.family: Tokens.monoFont }
    spacing: 16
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
        spacing: 8
        RowLayout {
            spacing: 8
            ColumnLayout {
                spacing: 2
                Note { text: app.title; color: Tokens.text; font.weight: Font.Medium; font.pixelSize: Tokens.body }
                Note {
                    text: app.installed ? app.summary : page.sync.busy ? Tr.t("common.check") : Tr.t("integrations.missing")
                    font.pixelSize: Tokens.caption
                }
            }
            QuickSwitch {
                Layout.rightMargin: 40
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
        spacing: 8
        RowLayout {
            Note { text: choice.title; color: Tokens.text; font.pixelSize: Tokens.body }
            ActionButton {
                Layout.maximumWidth: 260
                text: choice.current || choice.detected || Tr.t("common.unchanged")
                trailingGlyph: choices.visible ? "up" : "down"
                enabled: page.writable && !!choice.available.length
                onClicked: choices.visible = !choices.visible
            }
            ResetButton {
                field: choice.title
                hint: Tr.t("common.unchanged")
                enabled: page.writable && !!choice.current
                onClicked: page.choose(choice.key, "")
            }
        }
        Flow {
            id: choices
            visible: false
            Layout.fillWidth: true
            spacing: 8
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

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Note {
            visible: page.link.umbriel
            text: Tr.t("integrations.umbrielApps")
        }
        Item { visible: !page.link.umbriel; Layout.fillWidth: true }
        ActionButton {
            text: page.sync.busy ? Tr.t("common.check") : Tr.t("common.refreshList")
            enabled: !page.sync.busy
            onClicked: page.sync.refresh()
        }
        ActionButton {
            visible: Object.keys(page.sync.issues ?? {}).length > 0
            text: Tr.t("common.retry")
            enabled: page.writable
            onClicked: page.sync.retry()
        }
    }
    Note {
        visible: page.link.umbriel && !!text
        color: Tokens.warning
        text: page.sync.issues?.system ?? ""
    }
    SettingsGroup {
        visible: !page.link.umbriel
        icon: "monitor"
        heading: Tr.t("common.system")
        AppRow {
            key: "frame"
            title: Tr.t("common.bordersWindows")
            summary: Tr.t("integrations.paletteHoshiraSwitchBiri")
        }
        AppRow {
            key: "system"
            title: Tr.t("common.systemTheme")
            summary: Tr.t("integrations.themeHoshiraGtkQtXdg")
        }
        Note {
            visible: !page.options.system
            text: Tr.t("integrations.applyCursorIcons")
            font.pixelSize: Tokens.caption
        }
        ThemeChoice {
            title: Tr.t("common.themeCursor")
            key: "cursor"
            detected: page.info.cursor ?? ""
            available: page.info.cursors ?? []
        }
        SettingRange {
            title: Tr.t("common.sizeCursor")
            current: page.options.cursor_size || page.info.cursor_size || 24
            // The detected size may already be the one applied by Hoshira.
            resetValue: page.options.cursor_size ? 0 : (page.info.cursor_size || 24)
            resetHint: Tr.t("common.unchanged")
            minimum: 16
            maximum: 96
            suffix: " px"
            enabled: page.writable
            onEdited: value => page.choose("cursor_size", value)
        }
        ThemeChoice {
            title: Tr.t("common.iconTheme")
            key: "icons"
            detected: page.info.icons_current ?? ""
            available: page.info.icons ?? []
        }
    }
    SettingsGroup {
        heading: Tr.t("common.terminal")
        icon: "code"
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: terminal.implicitHeight + 32
            radius: Tokens.radius
            color: Tokens.track
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(0, Tokens.radius - 1)
                color: Qt.alpha(Tokens.panel, (page.options.opacity ?? 90) / 100)
            }
            ColumnLayout {
                id: terminal
                anchors.centerIn: parent
                width: parent.width - 32
                spacing: 8
                RowLayout {
                    Note { text: Tokens.light ? Tr.t("integrations.lightTheme") : Tr.t("integrations.darkTheme"); color: Tokens.text }
                    PageText {
                        Layout.maximumWidth: terminal.width / 2
                        text: terminalFont.family || Tokens.monoFont
                        font.family: Tokens.monoFont
                    }
                }
                RowLayout {
                    PageText { text: "~/Hoshira"; font.family: Tokens.monoFont; color: Tokens.secondaryAccent }
                    PageText { text: "❯"; font.family: Tokens.monoFont; color: Tokens.accent }
                    Note { text: Tr.t("display.fastfetch"); font.family: Tokens.monoFont; color: Tokens.text }
                }
                RowLayout {
                    spacing: 4
                    Repeater {
                        model: [Tokens.accent, Tokens.secondaryAccent, Tokens.warning, Tokens.text, Tokens.muted, Tokens.panel]
                        Rectangle {
                            required property color modelData
                            implicitWidth: 28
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
        Repeater {
            model: page.apps
            ColumnLayout {
                id: entry
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 8
                Rectangle { visible: entry.index > 0; Layout.fillWidth: true; implicitHeight: 1; color: Tokens.divider }
                AppRow {
                    id: row
                    key: entry.modelData[0]
                    title: entry.modelData[1]
                    summary: entry.modelData[2]
                }
                SettingRange {
                    visible: row.key === "kitty" && (row.installed || row.active)
                    title: Tr.t("integrations.opacityKitty")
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
                    title: Tr.t("integrations.logoFastfetch")
                    current: page.options.logo ?? "hoshira"
                    options: [["hoshira","Hoshira"], ["system",Tr.t("common.systemMasculine")], ["none",Tr.t("integrations.none")]]
                    enabled: page.writable
                    onChosen: value => page.choose("logo", value)
                }
            }
        }
    }
    SettingsGroup {
        heading: Tr.t("common.apps")
        icon: "window"
        AppRow {
            key: "zed"
            title: Tr.t("display.zed")
            summary: Tr.t("integrations.themeFonts")
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Tokens.divider }
        AppRow {
            key: "strata"
            title: Tr.t("display.strata")
            summary: Tr.t("integrations.colorsEnabledStrata")
        }
    }
}
