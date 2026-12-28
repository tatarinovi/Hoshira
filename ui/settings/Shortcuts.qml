pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../design"
import "../services"
import "../services/ShortcutInfo.js" as Info
import "ShortcutCapture.js" as Capture

ColumnLayout {
    id: page
    objectName: "shortcutPage"
    required property string executable
    property string editing: ""
    property bool removing: false
    property string pendingKey: ""
    property bool singleBinding: false
    readonly property var matches: singleBinding && editing ? (source.value ?? []).filter(entry => entry.key === editing)
        : Info.matches(source.value ?? [], search.text, source.modifier)
    spacing: 10

    function edit(key: string): void {
        editing = key;
        if (!key) singleBinding = false;
        removing = false;
        source.issue = "";
        source.feedback = "";
    }
    function requestEdit(key: string): void {
        pendingKey = key;
        if (!source.busy) source.refresh();
    }
    PresetFile {
        id: source
        executable: page.executable
        section: "shortcuts"
        onAccepted: {
            page.singleBinding = false;
            page.editing = "";
            page.removing = false;
            const key = page.pendingKey;
            if (!key) return;
            page.pendingKey = "";
            if (!value.some(entry => entry.key === key)) {
                source.issue = "Сочетание уже изменилось. Выберите его из обновлённого списка.";
                return;
            }
            search.clear();
            page.singleBinding = true;
            page.edit(key);
        }
    }
    SettingsGroup {
        heading: "Поиск и управление"
        icon: "search"
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: search
                Layout.fillWidth: true
                placeholderText: "Найти действие, команду или сочетание"
                enabled: !page.editing
            }
            ActionButton {
                text: "Обновить"
                enabled: !source.busy && !page.editing
                onClicked: source.refresh()
            }
            ActionButton {
                text: "Добавить"
                leadingGlyph: "plus"
                selected: true
                enabled: !source.busy && !!source.value && !page.editing
                onClicked: page.edit("new")
            }
        }
        PageText {
            Layout.fillWidth: true
            text: source.feedback || ("cfg/keybinds.kdl    ·    Найдено " + page.matches.length + " из " + (source.value?.length ?? 0))
            color: source.feedback ? Tokens.accent : Tokens.muted
        }
        PageText {
            visible: !!source.issue && !page.editing
            text: source.issue
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Tokens.warning
        }
    }
    component Editor: ColumnLayout {
        id: form
        required property string original
        required property string action
        property string options: ""
        Layout.fillWidth: true
        enabled: !source.busy
        spacing: 8
        property bool recording: false
        property bool unrecognized: false
        readonly property var duplicate: (source.value ?? []).find(item => item.key !== original &&
            Capture.canonical(item.key,source.modifier) === Capture.canonical(chord.text,source.modifier))
        onVisibleChanged: {
            if (visible) {
                chord.text = original;
                command.text = action;
                chord.forceActiveFocus();
                chord.selectAll();
            }
        }
        PageText {
            Layout.fillWidth: true
            text: form.recording ? (form.unrecognized ? "Не распознано. Выберите латиницу или введите вручную." : "Нажмите сочетание · Esc для отмены") : "Клавиши · Mod = " + source.modifier
            color: form.recording ? Tokens.accent : Tokens.muted
        }
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: chord
                text: form.original
                Layout.fillWidth: true
                Accessible.name: "Сочетание клавиш"
                placeholderText: "Mod+Shift+Return"
                maximumLength: 128
                readOnly: form.recording
                onActiveFocusChanged: if (!activeFocus) form.recording = false
                Keys.onShortcutOverride: event => {
                    if (form.recording) event.accepted = true;
                }
                Keys.onPressed: event => {
                    if (!form.recording) {
                        if (event.key === Qt.Key_Escape) {
                            page.edit("");
                            event.accepted = true;
                        }
                        return;
                    }
                    event.accepted = true;
                    if (event.isAutoRepeat || [Qt.Key_Meta,Qt.Key_Shift,Qt.Key_Alt,Qt.Key_Control,Qt.Key_Super_L,Qt.Key_Super_R].includes(event.key)) return;
                    if (event.key === Qt.Key_Escape && !event.modifiers) {
                        form.recording = false;
                        return;
                    }
                    const key = Capture.chord(event.key, event.modifiers, source.modifier);
                    form.unrecognized = !key;
                    if (key) {
                        chord.text = key;
                        form.recording = false;
                    }
                }
            }
            ResetButton {
                field: chord.Accessible.name
                hint: "Как в файле"
                enabled: chord.text !== form.original
                onClicked: chord.text = form.original
            }
            ActionButton {
                id: record
                focusPolicy: Qt.TabFocus
                text: form.recording ? "Остановить" : "Записать"
                selected: form.recording
                onClicked: {
                    form.recording = !form.recording;
                    form.unrecognized = false;
                    if (form.recording) chord.forceActiveFocus();
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Repeater {
                model: ["Mod", "Ctrl", "Alt", "Shift"]
                ActionButton {
                    required property string modelData
                    Layout.fillWidth: true
                    text: modelData
                    selected: chord.text.toLowerCase().split("+").slice(0, -1).includes(modelData.toLowerCase())
                    onClicked: {
                        const parts = chord.text.split("+");
                        const key = parts.pop();
                        const mods = parts.filter(part => part && part.toLowerCase() !== modelData.toLowerCase());
                        if (!selected)
                            mods.push(modelData);
                        chord.text = [...mods, key].join("+");
                        chord.forceActiveFocus();
                        chord.cursorPosition = chord.length;
                    }
                }
            }
        }
        PageText { text: "Действие Niri или запуск программы" }
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: command
                text: form.action
                onTextChanged: if (!activeFocus) cursorPosition = 0
                Layout.fillWidth: true
                Accessible.name: "Действие Niri"
                placeholderText: 'spawn "firefox"'
                maximumLength: 8192
                Keys.onEscapePressed: page.edit("")
            }
            ResetButton {
                field: command.Accessible.name
                hint: "Как в файле"
                enabled: command.text !== form.action
                onClicked: command.text = form.action
            }
        }
        PageText {
            visible: !!form.options
            text: "Параметры сохранятся  ·  " + form.options
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        PageText {
            text: form.duplicate ? "Занято · " + Info.title(form.duplicate.action) : source.issue
            visible: !!text
            color: Tokens.warning
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            maximumLineCount: 6
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                text: page.removing ? "Подтвердить удаление" : "Удалить"
                visible: !!form.original
                onClicked: {
                    if (page.removing)
                        source.save({old: form.original, delete: true});
                    else
                        page.removing = true;
                }
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                text: "Отмена"
                onClicked: page.edit("")
            }
            ActionButton {
                text: "Сохранить"
                selected: true
                enabled: !form.recording && !form.duplicate && !!chord.text.trim() && !!command.text.trim()
                onClicked: source.save({old: form.original, key: chord.text.trim(), action: command.text.trim()})
            }
        }
    }
    SettingsGroup {
        heading: "Новое сочетание"
        icon: "plus"
        visible: page.editing === "new"
        Editor {
            visible: page.editing === "new"
            original: ""
            action: ""
        }
    }
    SettingsGroup {
        heading: "Сочетания клавиш"
        icon: "keyboard"
        visible: page.editing !== "new"
        PageText {
            visible: !source.busy && !!source.value && !page.matches.length && !page.editing
            text: "Совпадений нет. Попробуйте другое название."
        }
        Repeater {
            model: page.matches
            ColumnLayout {
                id: row
                required property var modelData
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    id: summary
                    background: Rectangle { radius: Tokens.radius; color: summary.selected ? Tokens.panelSelection : summary.hovered || summary.visualFocus ? Tokens.hover : "transparent" }
                    Layout.fillWidth: true
                    implicitHeight: 60
                    selected: page.editing === row.modelData.key
                    enabled: !source.busy && (!page.editing || selected)
                    Accessible.name: Info.title(row.modelData.action) + " · " + row.modelData.key
                    onClicked: page.edit(selected ? "" : row.modelData.key)
                    contentItem: RowLayout {
                        spacing: 14
                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true
                            PageText {
                                Layout.fillWidth: true
                                color: Tokens.text
                                font.pixelSize: Tokens.body
                                font.weight: Font.Medium
                                text: Info.title(row.modelData.action)
                            }
                            PageText {
                                Layout.fillWidth: true
                                text: row.modelData.action
                                font.pixelSize: Tokens.caption
                                elide: Text.ElideMiddle
                            }
                        }
                        PageText {
                            text: row.modelData.key
                            color: Tokens.accent
                            font.weight: Font.DemiBold
                            Layout.maximumWidth: summary.width * 0.45
                        }
                        Glyph { kind: summary.selected ? "down" : "next"; size: 18; ink: Tokens.muted }
                    }
                }
                Loader {
                    active: summary.selected
                    visible: active
                    Layout.fillWidth: true
                    sourceComponent: Editor {
                        original: row.modelData.key
                        action: row.modelData.action
                        options: row.modelData.options
                    }
                }
            }
        }
    }
}
