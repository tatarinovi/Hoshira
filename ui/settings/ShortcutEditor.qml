pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "../services"
import "../services/ShortcutInfo.js" as Info
import "ShortcutCapture.js" as Capture

SettingsGroup {
    id: form
    required property PresetFile file
    required property var entry
    required property var actions
    required property PresetFile rules
    signal openRule(string appId)
    required property int initialMode
    required property string preset
    signal cancel()
    readonly property string original: entry.key ?? ""
    readonly property string action: entry.action ?? ""
    readonly property var program: Info.app(action)
    readonly property var initialApp: program && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(program.id) : null
    readonly property bool known: !!action && actions.some(a => a.action === action)
    property int mode: !action ? initialMode : program ? 1 : known ? 0 : 2
    property string selectedAction: known ? action : preset
    property string appId: program?.direct ? initialApp?.id ?? "" : program?.id ?? ""
    property bool reuse: program?.focus ?? true
    property string workspace: program?.workspace ?? ""
    property bool changedApp: false
    property bool choosing: !action && !preset
    property bool removing: false
    property bool recording: false
    property bool unrecognized: false
    readonly property var currentApp: appId && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(appId) : null
    readonly property string command: mode === 0 ? selectedAction : mode === 2 ? raw.text.trim()
        : program && !changedApp && reuse === program.focus && workspace === program.workspace ? action
        : Info.applicationCommand(file.executable,appId,reuse,workspace)
    readonly property string savedKey: chord.text.trim() === Info.chord(original,file.modifier) ? original
        : chord.text.trim().split("+").map(part => part.toLowerCase() === file.modifier.toLowerCase() ? "Mod" : part).join("+")
    readonly property bool hasChanges: savedKey !== original || command !== action
    readonly property var duplicate: (file.value ?? []).find(item => item.key !== original &&
        Capture.canonical(item.key,file.modifier) === Capture.canonical(chord.text,file.modifier))
    readonly property bool locked: !!entry.options?.includes("allow-when-locked=true")
    readonly property bool unsafeChange: locked && command !== action && /^spawn/.test(command)
    readonly property var results: {
        if (!choosing || mode === 2) return [];
        const words = query.text.toLowerCase().trim().split(/\s+/);
        const items = mode === 0 ? actions : DesktopEntries.applications.values.filter(a => a.name && !a.noDisplay);
        return items.filter(a => words.every(w => (a.name+" "+(a.group ?? a.id)).toLowerCase().includes(w)))
            .sort((a,b) => a.name.localeCompare(b.name,"ru",{numeric:true}));
    }
    heading: original ? "Изменить сочетание" : "Новое сочетание"
    icon: "keyboard"
    enabled: !file.busy
    function choose(item: var): void {
        if (mode === 0) selectedAction = item.action;
        else if (item.id !== appId) {
            appId = item.id;
            changedApp = true;
            workspace = "";
        }
        choosing = false;
        query.clear();
    }
    RowLayout {
        Layout.fillWidth: true
        Repeater {
            model: ["Действие","Программа","Команда"]
            ActionButton {
                required property int index
                required property string modelData
                text: modelData
                selected: form.mode === index
                Layout.fillWidth: true
                onClicked: {
                    if (index === 2 && !raw.custom && form.command) raw.text = form.command;
                    form.mode = index;
                    form.choosing = !form.command;
                    query.clear();
                }
            }
        }
    }
    Field {
        id: raw
        property bool custom: false
        onTextEdited: custom = true
        visible: form.mode === 2
        Layout.fillWidth: true
        text: form.action
        maximumLength: 8192
        Accessible.name: "Действие Niri"
        placeholderText: 'spawn "firefox"'
    }
    PageText {
        Layout.fillWidth: true
        visible: form.mode === 2
        text: "Одно действие Niri без внешних скобок"
        wrapMode: Text.Wrap
    }
    ActionButton {
        visible: form.mode !== 2 && !!form.command
        Layout.fillWidth: true
        trailingGlyph: form.choosing ? "up" : "down"
        Image {
            visible: form.mode === 1
            source: form.currentApp?.icon ? Quickshell.iconPath(form.currentApp.icon,true) : ""
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            sourceSize: Qt.size(22,22)
        }
        text: form.mode === 0 ? Info.title(form.selectedAction) : form.currentApp?.name || form.appId || form.program?.id || ""
        onClicked: { form.choosing = !form.choosing; query.clear(); }
    }
    ColumnLayout {
        visible: form.choosing && form.mode !== 2
        Layout.fillWidth: true
        Field {
            id: query
            Layout.fillWidth: true
            placeholderText: form.mode === 1 ? "Найти приложение" : "Найти действие"
            Keys.onReturnPressed: if (form.results.length) form.choose(form.results[0])
        }
        PageText { visible: !form.results.length; text: "Совпадений нет" }
        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(174,contentHeight)
            clip: true
            model: form.results
            boundsBehavior: Flickable.StopAtBounds
            delegate: ActionButton {
                id: choice
                required property var modelData
                width: ListView.view.width
                text: modelData.name
                onClicked: form.choose(modelData)
                background: HoverFill { radius: Tokens.radius; targetColor: choice.hovered ? Tokens.hover : "transparent" }
                contentItem: RowLayout {
                    Image {
                        visible: form.mode === 1
                        source: choice.modelData.icon ? Quickshell.iconPath(choice.modelData.icon,true) : ""
                        sourceSize: Qt.size(22,22)
                        Layout.preferredWidth: 22
                    }
                    PageText { Layout.fillWidth: true; text: choice.text; color: Tokens.text }
                    PageText { visible: form.mode === 0; text: choice.modelData.group ?? ""; font.pixelSize: Tokens.caption }
                }
            }
        }
    }
    SettingToggle {
        visible: form.mode === 1 && !!form.appId && !form.choosing
        text: "Перейти к открытому окну"
        current: form.reuse
        resetValue: form.program?.focus ?? true
        onEdited: state => form.reuse = state
    }
    RulePlacement {
        visible: form.mode === 1 && !form.choosing && (!!appId || !!previous)
        rules: form.rules
        appId: form.appId || form.program?.id || ""
        previous: form.program?.workspace ?? ""
        legacy: form.workspace
        onOpenRule: appId => form.openRule(appId)
        onClearLegacy: form.workspace = ""
    }
    PageText {
        Layout.fillWidth: true
        text: form.recording ? (form.unrecognized ? "Не распознано. Выберите латиницу или введите вручную." : "Нажмите сочетание · Esc для отмены") : "Сочетание клавиш"
        color: form.recording ? Tokens.accent : Tokens.muted
    }
    RowLayout {
        Layout.fillWidth: true
        Field {
            id: chord
            objectName: "shortcutChord"
            text: Info.chord(form.original,form.file.modifier)
            Layout.fillWidth: true
            Accessible.name: "Сочетание клавиш"
            placeholderText: "Super+Shift+T"
            maximumLength: 128
            readOnly: form.recording
            onActiveFocusChanged: if (!activeFocus) form.recording = false
            Keys.onShortcutOverride: event => {
                if (form.recording) event.accepted = true;
            }
            Keys.onPressed: event => {
                if (!form.recording) {
                    if (event.key === Qt.Key_Escape) {
                        form.cancel();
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
                const key = Capture.chord(event.key, event.modifiers, form.file.modifier);
                form.unrecognized = !key;
                if (key) {
                    chord.text = Info.chord(key,form.file.modifier);
                    form.recording = false;
                }
            }
        }
        ResetButton {
            field: chord.Accessible.name
            hint: "Как в файле"
            enabled: chord.text !== Info.chord(form.original,form.file.modifier)
            onClicked: chord.text = Info.chord(form.original,form.file.modifier)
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
            model: ["Super", "Ctrl", "Alt", "Shift"]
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
    RowLayout {
        Layout.fillWidth: true
        PageText { Layout.fillWidth: true; text: "Колесо мыши" }
        Repeater {
            model: ["WheelScrollUp","WheelScrollDown"]
            ActionButton {
                required property string modelData
                text: modelData === "WheelScrollUp" ? "Вверх" : "Вниз"
                onClicked: chord.text = chord.text.split("+").slice(0,-1).concat(modelData).join("+")
            }
        }
    }
    PageText {
        Layout.fillWidth: true
        text: Info.options(form.entry.options)
        visible: !!text
        wrapMode: Text.Wrap
    }
    PageText {
        Layout.fillWidth: true
        visible: !!text
        wrapMode: Text.Wrap
        text: form.duplicate ? "Занято · " + Info.title(form.duplicate.action)
            : form.unsafeChange ? "Эта клавиша работает при блокировке. Создайте отдельное сочетание для запуска."
            : form.file.issue || (form.savedKey && !form.savedKey.endsWith("+") && form.savedKey !== form.original ? "Сочетание свободно в профиле" : "")
        color: form.duplicate || form.unsafeChange || form.file.issue ? Tokens.warning : Tokens.accent
    }
    RowLayout {
        Layout.fillWidth: true
        ActionButton {
            visible: !!form.original
            leadingGlyph: "trash"
            text: form.removing ? "Удалить?" : ""
            Accessible.name: "Удалить"
            onClicked: {
                if (form.removing) form.file.save({old:form.original,delete:true});
                else form.removing = true;
            }
        }
        Item { Layout.fillWidth: true }
        ActionButton { text: "Отмена"; onClicked: form.cancel() }
        ActionButton {
            text: "Сохранить"
            selected: true
            enabled: !form.recording && !form.duplicate && !!chord.text.trim() && !chord.text.endsWith("+") && !!form.command && !form.unsafeChange
            onClicked: form.file.save({old:form.original,key:form.savedKey,action:form.command})
        }
    }
}
