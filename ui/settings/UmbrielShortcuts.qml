pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "UmbrielShortcutInfo.js" as Info

ColumnLayout {
    id: page
    required property var source
    required property var link
    property string shortcutTarget: ""
    Layout.fillWidth: true
    spacing: 12
    enabled: available

    readonly property bool available: !!source?.ready && !source.busy
    readonly property string configuredMod: source.get("general.mod_key", "")
    readonly property string modifier: configuredMod || "Super"
    readonly property string executable: link.executable || "hoshira"
    readonly property var catalog: Info.catalog(executable, Quickshell.env("HOME"), Quickshell.shellDir)
    readonly property var applications: {
        const byCommand = new Map();
        for (const app of DesktopEntries.applications.values) {
            if (!app.name || app.noDisplay) continue;
            byCommand.set(Info.application(executable, app.id, false), app);
            byCommand.set(Info.application(executable, app.id, true), app);
        }
        return byCommand;
    }
    readonly property var entries: source.ready ? Info.entries(source, modifier, catalog, applications) : []
    readonly property var matches: {
        const words = search.text.toLowerCase().trim().split(/\s+/);
        return entries.filter(row => Info.matches(row, filter, words, modifier));
    }
    property string filter: ""
    property var editing: null
    property string pending: ""
    property string notice: ""

    function edit(row: var): void {
        notice = "";
        editing = null;
        editing = row;
    }
    function reveal(): void {
        if (!available || !pending) return;
        const key = pending;
        pending = "";
        const row = entries.find(e => e.key === key)
            ?? entries.find(e => e.canonical === Info.canonical(key, modifier));
        filter = "";
        search.clear();
        if (row) edit(row);
        else {
            editing = null;
            search.text = key;
            notice = "Сочетание «" + key + "» больше не назначено.";
        }
    }
    onShortcutTargetChanged: if (shortcutTarget) {
        pending = shortcutTarget;
        Qt.callLater(page.reveal);
    }
    onAvailableChanged: if (available) Qt.callLater(page.reveal)
    Component.onCompleted: {
        pending = shortcutTarget;
        Qt.callLater(page.reveal);
    }

    SettingsGroup {
        visible: !page.editing
        heading: "Горячие клавиши"
        icon: "keyboard"
        description: page.configuredMod ? "Mod — " + page.modifier + ". Для изменения выберите сочетание."
            : "Mod — Super. Во вложенном сеансе по умолчанию используется Alt."
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: search
                objectName: "umbrielShortcutSearch"
                Layout.fillWidth: true
                placeholderText: "Сочетание, действие или команда"
                Accessible.name: "Поиск сочетаний"
                onTextEdited: page.notice = ""
                Keys.onReturnPressed: if (page.matches.length) page.edit(page.matches[0])
            }
            ActionButton {
                text: "Добавить"
                leadingGlyph: "plus"
                selected: true
                onClicked: page.edit({key: "", value: null, inherited: null, local: false, global: false})
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 5
            Repeater {
                model: [["","Все"],["local","Локальные"],["include","Из include"],["spawn","Запуск"],
                    ["locked","При блокировке"],["global","Приложения"],["conflict","Конфликты"]]
                ActionButton {
                    required property var modelData
                    text: modelData[1]
                    selected: page.filter === modelData[0]
                    onClicked: page.filter = modelData[0]
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            visible: !!text
            color: Tokens.warning
            wrapMode: Text.Wrap
            text: page.notice || (page.source.ready && !page.source.get("keybinds", null)
                ? "Первая запись в [keybinds] заменит встроенные сочетания Umbriel. Чтобы сохранить штатный набор, подключите его через include." : "")
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: page.matches.length ? "Показано " + page.matches.length + " из " + page.entries.length
                : page.entries.length ? "Нет совпадений" : "В файлах нет сочетаний"
        }
        Repeater {
            model: page.matches
            ActionButton {
                id: summary
                required property int index
                required property var modelData
                readonly property var bind: Info.unpack(modelData.value)
                Layout.fillWidth: true
                implicitHeight: Math.max(54, contentItem.implicitHeight + 12)
                text: modelData.name
                Accessible.name: [text, modelData.key || "Отключено", modelData.origin,
                    modelData.conflict ? "Конфликт" : ""].join(" · ")
                onClicked: page.edit(page.matches[index])
                contentItem: RowLayout {
                    spacing: 9
                    Glyph {
                        kind: summary.modelData.icon
                        ink: summary.modelData.conflict ? Tokens.warning : Tokens.accent
                        size: 18
                    }
                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true
                        Layout.preferredWidth: 260
                        PageText {
                            Layout.fillWidth: true
                            color: Tokens.text
                            text: summary.text
                        }
                        PageText {
                            Layout.fillWidth: true
                            font.pixelSize: Tokens.caption
                            color: summary.modelData.conflict ? Tokens.warning : Tokens.muted
                            text: [summary.modelData.conflict ? "Конфликт" : "", summary.modelData.origin,
                                summary.bind.allow_when_locked ? "При блокировке" : "",
                                summary.bind.cooldown_ms ? summary.bind.cooldown_ms + " мс" : "",
                                summary.bind.release && summary.bind.action ? "Есть отпускание" : ""].filter(Boolean).join(" · ")
                        }
                    }
                    Rectangle {
                        Layout.maximumWidth: Math.max(108, summary.width * 0.43)
                        implicitWidth: cap.implicitWidth + 16
                        implicitHeight: 28
                        radius: 7
                        color: Qt.alpha(Tokens.text, 0.075)
                        PageText {
                            id: cap
                            anchors.fill: parent
                            anchors.margins: 4
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: Tokens.caption
                            text: summary.modelData.key || "Отключено"
                            color: Tokens.text
                        }
                    }
                }
            }
        }
    }
    Loader {
        Layout.fillWidth: true
        active: !!page.editing
        visible: active
        sourceComponent: UmbrielShortcutEditor {
            objectName: "umbrielShortcutEditor"
            source: page.source
            link: page.link
            entry: page.editing
            entries: page.entries
            modifier: page.modifier
            catalog: page.catalog
            onDone: {
                page.editing = null;
                search.forceActiveFocus();
            }
        }
    }
}
