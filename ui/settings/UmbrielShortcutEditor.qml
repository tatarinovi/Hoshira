pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "ShortcutCapture.js" as Capture
import "UmbrielShortcutInfo.js" as Info

ColumnLayout {
    id: form
    required property var source
    required property var link
    required property var entry
    required property var entries
    required property var catalog
    required property string modifier
    signal done()
    Layout.fillWidth: true
    spacing: 16
    enabled: source.ready && !source.busy

    readonly property bool globalBinding: !!entry.global
    readonly property bool existing: !!entry.path
    readonly property bool inherited: entry.inherited !== null
    readonly property bool stale: existing && (JSON.stringify(source.get(entry.path, null)) !== JSON.stringify(entry.value)
        || source.has(entry.path) !== entry.local)
    readonly property var bind: globalBinding ? {} : Info.unpack(entry.value)
    readonly property string initial: bind.action ?? ""
    readonly property string executable: link.executable || "hoshira"
    readonly property string key: chord.text.trim()
    readonly property bool moving: existing && !globalBinding && key !== entry.key
    readonly property var duplicate: {
        if (!key) return null;
        const id = Info.canonical(key, modifier);
        // При переносе локальной замены исходное сочетание из include снова действует.
        return entries.find(row => row.canonical === id && (moving && inherited
            || JSON.stringify(row.path) !== JSON.stringify(entry.path)));
    }
    readonly property var initialAction: catalog.find(a => a.action === initial)
    readonly property var apps: DesktopEntries.applications.values.filter(a => a.name && !a.noDisplay)
    readonly property var initialApp: initial.includes(" open-app ")
        ? apps.find(a => Info.application(executable, a.id, initial.endsWith(" --focus")) === initial) : null
    property var selectedAction: initialAction
    property var app: initialApp
    property bool reuse: initial ? initial.endsWith(" --focus") : true
    property int mode: initialAction || !existing ? 0 : initialApp ? 1 : initial.startsWith("spawn ") ? 2 : 3
    property bool choosing: !existing
    property bool recording: false
    property bool unrecognized: false
    property bool repeating: existing ? bind.repeat ?? true : false
    property bool locked: !!bind.allow_when_locked && action === initial && release === (bind.release ?? "")
    property bool inhibited: bind.allow_when_inhibited ?? false
    property bool advanced: !!(bind.release || bind.submap || inhibited || mode === 3)
    readonly property string action: mode === 0 ? selectedAction?.action ?? ""
        : mode === 1 ? Info.application(executable, app?.id, reuse)
        : mode === 2 ? (command.text.trim() ? "spawn " + command.text : "") : raw.text.trim()
    readonly property string release: onRelease.text.trim()
    readonly property string transition: submap.text.trim()
    readonly property var value: globalBinding ? key : Info.encode(entry.value, moving ? null : entry.inherited,
        action, release, transition, repeating, locked, inhibited, Number(interval.text))
    readonly property var results: {
        if (!choosing || mode > 1) return [];
        const words = query.text.toLowerCase().trim().split(/\s+/);
        return (mode ? apps : catalog).filter(a => {
            const text = [a.name, a.id, a.group, a.action].join(" ").toLowerCase();
            return words.every(word => text.includes(word));
        });
    }
    readonly property string issue: {
        if (stale) return "Назначение изменилось. Откройте его заново.";
        if (!key && !globalBinding) return "Введите сочетание или нажмите «Записать».";
        if (key) {
            const problem = Info.problem(key, release, globalBinding);
            if (problem) return problem;
            if (duplicate) return "Уже занято · " + duplicate.key + " · " + duplicate.name;
        }
        if (globalBinding) return "";
        if (!action && !(mode === 3 && release))
            return ["Выберите действие.", "Выберите приложение.", "Введите команду.", "Укажите действие при нажатии или отпускании."][mode];
        if (!/^\d+$/.test(interval.text) || Number(interval.text) > 3600000)
            return "Интервал должен быть целым числом от 0 до 3 600 000 мс.";
        if (transition.includes("]") || transition === "disable") return "Недопустимое имя режима.";
        if (value === null)
            return "Параметры из подключённого файла останутся в таблице. Чтобы убрать их, оставьте только действие при нажатии, включите повтор и сбросьте остальные параметры.";
        return "";
    }
    function choose(item: var): void {
        if (mode === 0) selectedAction = item;
        else app = item;
        choosing = false;
        query.clear();
    }
    function save(): void {
        if (issue || recording || !enabled) return;
        const old = entry;
        source.set(globalBinding ? old.path : ["keybinds", key], value);
        if (moving && old.local) source.reset(old.path);
        done();
    }
    Component.onCompleted: chord.forceActiveFocus()

    SettingsGroup {
        heading: form.globalBinding ? form.entry.name : form.existing ? "Изменить сочетание" : "Новое сочетание"
        icon: "keyboard"
        description: form.globalBinding ? "Глобальное сочетание приложения. Пустое поле отключает его."
            : form.inherited ? (form.entry.local ? "Локальное назначение заменяет значение из подключённого файла."
                : "Задано в подключённом файле. Можно переопределить здесь. Удалить сочетание в Umbriel 1.1.0 можно только в подключённом файле.")
            : "Mod — " + form.modifier + ". Можно ввести сочетание вручную."
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: chord
                objectName: "umbrielChord"
                Layout.fillWidth: true
                Accessible.name: "Сочетание клавиш"
                text: form.entry.key
                placeholderText: "Mod+Shift+T"
                readOnly: form.recording
                onActiveFocusChanged: if (!activeFocus) form.recording = false
                Keys.onShortcutOverride: event => { if (form.recording) event.accepted = true; }
                Keys.onPressed: event => {
                    if (!form.recording) return;
                    event.accepted = true;
                    if (event.isAutoRepeat || [Qt.Key_Meta, Qt.Key_Shift, Qt.Key_Alt, Qt.Key_Control,
                                               Qt.Key_Super_L, Qt.Key_Super_R].includes(event.key)) return;
                    if (event.key === Qt.Key_Escape && !event.modifiers) {
                        form.recording = false;
                        return;
                    }
                    const key = Capture.chord(event.key, event.modifiers, form.modifier);
                    form.unrecognized = !key;
                    if (key) {
                        const prefix = Info.parseKey(chord.text.trim()).prefix;
                        chord.text = (prefix ? "submap[" + prefix + "]," : "") + key;
                        form.recording = false;
                    }
                }
            }
            ResetButton {
                field: chord.Accessible.name
                enabled: chord.text !== form.entry.key
                hint: "Исходное сочетание"
                onClicked: chord.text = form.entry.key
            }
            ActionButton {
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
        PageText {
            visible: !!text
            Layout.fillWidth: true
            color: Tokens.accent
            wrapMode: Text.Wrap
            text: form.recording ? (form.unrecognized ? "Не распознано. Введите имя клавиши вручную."
                : "Нажмите сочетание · Esc для отмены")
                : form.moving && form.inherited ? "На " + form.entry.key + " останется назначение из подключённого файла." : ""
        }
        RowLayout {
            visible: !form.globalBinding
            Layout.fillWidth: true
            Repeater {
                model: ["Действие", "Программа", "Команда", "Umbriel"]
                ActionButton {
                    required property int index
                    required property string modelData
                    Layout.fillWidth: true
                    selected: form.mode === index
                    text: modelData
                    onClicked: {
                        if (index === 3 && form.mode !== 3) raw.text = form.action;
                        form.mode = index;
                        form.choosing = index < 2;
                        query.clear();
                        if (form.choosing) query.forceActiveFocus();
                    }
                }
            }
        }
        ActionButton {
            visible: !form.globalBinding && form.mode < 2
            Layout.fillWidth: true
            trailingGlyph: form.choosing ? "up" : "down"
            text: form.mode === 0 ? form.selectedAction?.name ?? "Выберите действие" : form.app?.name ?? "Выберите приложение"
            onClicked: {
                form.choosing = !form.choosing;
                query.clear();
                if (form.choosing) query.forceActiveFocus();
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            visible: form.choosing && !form.globalBinding
            Field {
                id: query
                objectName: "umbrielChoiceSearch"
                Layout.fillWidth: true
                placeholderText: form.mode === 1 ? "Найти приложение" : "Найти действие"
                Keys.onReturnPressed: if (form.results.length) form.choose(form.results[0])
            }
            PageText { visible: !form.results.length; text: "Совпадений нет" }
            ListView {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(176, contentHeight)
                model: form.results
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                spacing: 2
                delegate: ActionButton {
                    id: option
                    required property var modelData
                    width: ListView.view.width
                    text: modelData.name
                    onClicked: form.choose(modelData)
                    contentItem: RowLayout {
                        Image {
                            visible: form.mode === 1 && !!option.modelData.icon
                            source: visible ? Quickshell.iconPath(option.modelData.icon, true) : ""
                            sourceSize: Qt.size(21, 21)
                        }
                        PageText { text: option.text; Layout.fillWidth: true; color: Tokens.text }
                        PageText { text: option.modelData.group ?? ""; font.pixelSize: Tokens.caption }
                    }
                }
            }
        }
        SettingToggle {
            visible: !form.globalBinding && form.mode === 1 && !!form.app
            text: "Перейти к уже открытому окну"
            current: form.reuse
            resetValue: true
            onEdited: state => form.reuse = state
        }
        Field {
            id: command
            objectName: "umbrielCommand"
            visible: !form.globalBinding && form.mode === 2
            Layout.fillWidth: true
            text: form.initial.startsWith("spawn ") ? form.initial.slice(6) : ""
            placeholderText: "firefox --private-window"
            Accessible.name: "Команда оболочки без spawn"
        }
        Field {
            id: raw
            objectName: "umbrielAction"
            visible: !form.globalBinding && form.mode === 3
            Layout.fillWidth: true
            text: form.initial
            placeholderText: "workspace-switch --index 1"
            Accessible.name: "Действие Umbriel"
        }
        PageText {
            Layout.fillWidth: true
            visible: !form.globalBinding && !!text
            wrapMode: Text.Wrap
            text: form.mode === 2 ? "Введите команду оболочки без spawn."
                : form.mode === 3 ? "Команда Umbriel с аргументами. Оставьте пустой для действия только при отпускании."
                : form.action
        }
    }

    SettingsGroup {
        visible: !form.globalBinding
        heading: "Поведение"
        icon: "settings"
        SettingToggle {
            objectName: "umbrielRepeat"
            text: "Повторять при удержании"
            current: form.repeating
            resetValue: true
            onEdited: state => form.repeating = state
        }
        RowLayout {
            Layout.fillWidth: true
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Минимальный интервал, мс"
                color: Tokens.text
                font.pixelSize: Tokens.body
            }
            Field {
                id: interval
                objectName: "umbrielCooldown"
                Layout.preferredWidth: 112
                text: String(form.bind.cooldown_ms ?? 0)
                Accessible.name: "Минимальный интервал в миллисекундах"
                inputMethodHints: Qt.ImhDigitsOnly
            }
            ResetButton {
                field: interval.Accessible.name
                enabled: interval.text !== "0"
                hint: "Без ограничения"
                onClicked: interval.text = "0"
            }
        }
        SettingToggle {
            objectName: "umbrielLocked"
            text: "Разрешить при блокировке экрана"
            current: form.locked
            onEdited: state => form.locked = state
        }
        PageText {
            visible: !!text
            Layout.fillWidth: true
            color: Tokens.warning
            wrapMode: Text.Wrap
            text: form.locked ? "Любой человек сможет выполнить действие без разблокировки экрана."
                : form.bind.allow_when_locked ? "Для нового назначения доступ без разблокировки выключен." : ""
        }
        ActionButton {
            text: "Дополнительно"
            trailingGlyph: form.advanced ? "up" : "down"
            onClicked: form.advanced = !form.advanced
        }
        ColumnLayout {
            visible: form.advanced
            Layout.fillWidth: true
            SettingToggle {
                text: "Срабатывать при передаче клавиш приложению"
                current: form.inhibited
                onEdited: state => form.inhibited = state
            }
            PageText { text: "При отпускании · действие Umbriel" }
            Field {
                id: onRelease
                objectName: "umbrielRelease"
                Layout.fillWidth: true
                text: form.bind.release ?? ""
                placeholderText: "overview-close"
                Accessible.name: "При отпускании"
            }
            PageText { text: "Режим после срабатывания" }
            Field {
                id: submap
                objectName: "umbrielSubmap"
                Layout.fillWidth: true
                text: form.bind.submap ?? ""
                placeholderText: "Имя режима или reset для выхода"
                Accessible.name: "Режим после срабатывания"
            }
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: "Для назначения в режиме добавьте к сочетанию префикс, например submap[resize],Mod+H. Для колеса используйте Mod+WheelUp или Mod+WheelDown."
            }
        }
    }
    PageText {
        Layout.fillWidth: true
        visible: !!text
        text: form.issue
        color: Tokens.warning
        wrapMode: Text.Wrap
    }
    RowLayout {
        Layout.fillWidth: true
        ActionButton {
            visible: !!form.entry.local
            enabled: !form.stale
            leadingGlyph: form.inherited ? "reset" : "trash"
            text: form.inherited ? "Вернуть исходное назначение" : "Удалить"
            onClicked: {
                form.source.reset(form.entry.path);
                form.done();
            }
        }
        Item { Layout.fillWidth: true }
        ActionButton { text: "Отмена"; onClicked: form.done() }
        ActionButton {
            text: !form.key && form.globalBinding ? "Отключить"
                : form.moving && !form.entry.local ? "Создать копию" : "В черновик"
            selected: true
            enabled: !form.recording && !form.issue
            onClicked: form.save()
        }
    }
}
