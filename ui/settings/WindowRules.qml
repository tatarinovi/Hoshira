pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../design"
import "../services"
import "RuleInfo.js" as Info

RowLayout {
    id: page
    objectName: "rulesPage"
    required property CoreLink link
    readonly property var defaults: ({matches:[], excludes:[], app:"", title:"", workspace:"", output:"", radius:null, clip:null,
        opacity:null, floating:null, maximized:null, fullscreen:null, x:null, y:null, width:null, height:null, anchor:"top-left"})
    property int indexEditing: -2
    property var draft: ({})
    property string pendingApp: ""
    property bool removing: false
    property bool picking: false
    property bool preview: false
    property bool advanced: false

    property string pickerField: "matches"
    property int pickerIndex: 0
    property string caption: ""
    property bool global: false
    property int dropIndex: -1
    property int savedIndex: -2
    readonly property var rows: rules.value ?? []
    readonly property var original: rows[indexEditing] ?? defaults
    readonly property var values: {
        const row = Object.assign({},defaults,original,draft);
        row.app = row.matches[0]?.app ?? "";
        row.title = row.matches[0]?.title ?? "";
        return row;
    }
    readonly property bool emptyCondition: values.matches.concat(values.excludes).some(c => !c.app && !c.title)
    readonly property bool dirty: Object.keys(draft).length > 0
    readonly property bool creating: indexEditing === -1
    readonly property bool allWindows: !values.matches.length
    readonly property var spaces: (desks.value ?? []).filter(s => s.name)
    readonly property var monitors: [...new Set([...Quickshell.screens.map(s => s.name),original.output].filter(Boolean))]
    readonly property var app: lookup(values.app)
    readonly property var listed: rows.map((row,i) => ({row:row,idx:i,name:label(row),detail:Info.summary(row),icon:lookup(row.app)?.icon ?? ""}))
        .filter(item => [item.name,item.detail,item.row.app,item.row.title,item.row.description,JSON.stringify(item.row.matches),JSON.stringify(item.row.excludes)].join(" ").toLowerCase().includes(search.text.trim().toLowerCase()))
    readonly property bool compact: width < 716
    readonly property bool conflict: !values.excludes.length && !!(values.workspace || values.output) && rows.some((r,i) =>
        i !== indexEditing && !r.excludes?.length && values.matches.some(c => c.app && r.matches?.some(other =>
            other.app === c.app && (!other.title || !c.title || c.title === other.title)))
        && ((r.workspace && r.workspace !== values.workspace) || (r.output && r.output !== values.output)))
    spacing: 12
    function lookup(pattern: string): var {
        const id = Info.literal(pattern);
        return id && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(id) : null;
    }
    function label(row: var): string {
        if (row.readonly) return row.description?.match(/app-id="\^?([^"$]+)/)?.[1] || "Особое правило";
        return lookup(row.app)?.name || Info.literal(row.app) || row.app || row.title || "Все окна";
    }
    function openApp(id: string): void {
        if (!rules.value) { pendingApp = id; return; }
        search.clear();
        const match = rows.findIndex(row => Info.matchesId(row,id));
        edit(match);
        if (match < 0 && id) choose(id,"");
    }
    function edit(index: int): void {
        indexEditing = index;
        draft = {};
        savedIndex = -2;
        picking = index === -1;
        pickerField = "matches";
        pickerIndex = 0;
        advanced = original.matches?.length > 1 || !!original.excludes?.length || !!original.title || (!!original.app && !Info.literal(original.app));
        global = preview = removing = false;
        caption = "";
        rules.issue = "";
        if (index !== -2) rules.feedback = "";
    }
    function apply(patch: var): void {
        const next = Object.assign({},draft);
        for (const key of Object.keys(patch)) {
            if (key === "matches" || key === "excludes") {
                global = false;
                caption = "";
                picking = false;
            }
            if (JSON.stringify(patch[key]) === JSON.stringify(original[key] ?? defaults[key])) delete next[key];
            else next[key] = patch[key];
        }
        draft = next;
        removing = false;
    }
    function choose(id: string, title: string): void {
        const rows = values[pickerField].slice();
        rows[pickerIndex] = {app:Info.exact(id),title:id ? "" : Info.exact(title)};
        apply({[pickerField]:rows});
        caption = title;
        advanced = advanced || !id;
    }
    function save(extra: var): void {
        savedIndex = extra.delete ? -2 : extra.move_to ?? (creating ? rows.length : indexEditing);
        rules.save(Object.assign({index:indexEditing},extra));
    }
    PresetFile { id: desks; executable: page.link.executable; section: "workspaces" }
    PresetFile {
        id: rules
        executable: page.link.executable
        section: "rules"
        onAccepted: {
            const next = page.savedIndex;
            page.savedIndex = -2;
            if (page.pendingApp) {
                const id = page.pendingApp;
                page.pendingApp = "";
                page.openApp(id);
            } else {
                page.edit(next);
                const target = page.listed.findIndex(r => r.idx === next);
                if (target >= 0) list.positionViewAtIndex(target,ListView.Contain);
            }
        }
    }
    ColumnLayout {
        Layout.preferredWidth: page.width * 0.335
        Layout.fillWidth: page.compact
        Layout.alignment: Qt.AlignTop
        visible: !page.compact || page.indexEditing === -2
        spacing: 10
        RowLayout {
            Field { id: search; Layout.fillWidth: true; placeholderText: "Найти правило" }
            ActionButton {
                leadingGlyph: "reset"
                Accessible.name: "Обновить"
                enabled: !rules.busy && !page.dirty
                onClicked: { page.savedIndex = -2; rules.refresh(); desks.refresh(); }
            }
        }
        ActionButton {
            Layout.fillWidth: true
            text: "Добавить правило"
            leadingGlyph: "plus"
            selected: true
            enabled: !!rules.value && !rules.busy && !page.dirty
            onClicked: page.edit(-1)
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight,Math.max(300,(page.Window.window?.height ?? 820)-240))
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}
            spacing: 6
            model: page.listed
            delegate: ActionButton {
                id: button
                required property var modelData
                text: modelData.name
                background: HoverFill { radius: Tokens.radius; targetColor: button.selected || page.dropIndex === button.modelData.idx ? Tokens.panelSelection : button.hovered ? Tokens.hover : Tokens.surface }
                width: list.width - 6
                height: 66
                selected: page.indexEditing === modelData.idx
                enabled: !page.dirty && !rules.busy
                opacity: enabled ? 1 : 0.8
                onClicked: page.edit(modelData.idx)
                contentItem: RowLayout {
                    spacing: 9
                    MouseArea {
                        id: handle
                        objectName: "ruleHandle-" + button.modelData.idx
                        visible: !button.modelData.row.readonly && !search.text
                        implicitWidth: 15
                        implicitHeight: 40
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        Grid {
                            anchors.centerIn: parent
                            columns: 2
                            spacing: 3
                            Repeater {
                                model: 6
                                Rectangle { width: 3; height: 3; radius: 2; color: Tokens.muted }
                            }
                        }
                        onPositionChanged: mouse => {
                            if (!pressed) return;
                            const p = mapToItem(list.contentItem,mouse.x,mouse.y);
                            page.dropIndex = list.indexAt(p.x,p.y);
                        }
                        onCanceled: page.dropIndex = -1
                        onReleased: {
                            const dest = page.dropIndex;
                            page.dropIndex = -1;
                            if (dest < 0 || dest === button.modelData.idx) return;
                            page.edit(button.modelData.idx);
                            page.save({move_to:dest});
                        }
                    }
                    Image {
                        id: logo
                        visible: status === Image.Ready
                        source: button.modelData.icon ? Quickshell.iconPath(button.modelData.icon,true) : ""
                        sourceSize: Qt.size(29,29)
                    }
                    Glyph { visible: !logo.visible; kind: button.modelData.row.readonly ? "lock" : "window"; ink: Tokens.accent; size: 23 }
                    ColumnLayout {
                        spacing: 3
                        PageText { Layout.fillWidth: true; text: button.text; font.weight: Font.DemiBold; color: Tokens.text }
                        PageText { Layout.fillWidth: true; text: button.modelData.detail; font.pixelSize: Tokens.caption }
                    }
                }
            }
        }
        PageText {
            visible: !page.listed.length && !rules.busy
            text: search.text ? "Ничего не найдено" : "Правил пока нет"
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Правила применяются по порядку. Размещение меняется при открытии нового окна."
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.preferredWidth: page.width * 0.65
        Layout.alignment: Qt.AlignTop
        visible: !page.compact || page.indexEditing !== -2 || !!rules.issue
        enabled: !rules.busy
        spacing: 10
        PageText {
            Layout.fillWidth: true
            visible: !!text
            text: page.indexEditing === -2 ? rules.issue || rules.feedback : rules.feedback
            color: rules.issue ? Tokens.warning : Tokens.accent
            wrapMode: Text.Wrap
        }
        SettingsGroup {
            visible: page.creating || page.indexEditing === -2
            heading: "Шаблоны"
            icon: "modules"
            description: "Выберите шаблон, затем приложение или конкретное окно."
            RowLayout {
                Layout.fillWidth: true
                Repeater {
                    model: [["Мессенджер","chat",{floating:true,radius:16,clip:true}],["Игра","game",{fullscreen:true}],["Диалог","window",{floating:true,width:520,height:360}]]
                    ActionButton {
                        id: templateCard
                        required property var modelData
                        Layout.preferredWidth: 100
                        Layout.fillWidth: true
                        implicitHeight: 68
                        text: modelData[0]
                        enabled: !!rules.value
                        contentItem: ColumnLayout {
                            Glyph { Layout.alignment: Qt.AlignHCenter; kind: templateCard.modelData[1]; ink: Tokens.accent }
                            PageText { Layout.alignment: Qt.AlignHCenter; text: templateCard.text; color: Tokens.text }
                        }
                        onClicked: {
                            if (!page.creating) page.edit(-1);
                            page.apply(Object.assign({floating:null,fullscreen:null,maximized:null,width:null,height:null,radius:null,clip:null},modelData[2]));
                        }
                    }
                }
            }
        }
        SettingsGroup {
            visible: page.indexEditing === -2
            heading: "Привязать окно"
            icon: "shot_select"
            description: "Укажите программу, выберите открытое окно или задайте условие вручную. Для всего приложения точнее всего подходит ID из открытого окна."
            ActionButton { text: "Выбрать приложение или окно"; enabled: !!rules.value; onClicked: page.edit(-1) }
        }
        SettingsGroup {
            visible: !!page.original.readonly
            heading: "Только чтение"
            icon: "lock"
            description: "Редактор пока не поддерживает часть параметров правила. Его содержимое сохранено в файле без изменений."
            PageText { Layout.fillWidth: true; text: page.original.description ?? ""; wrapMode: Text.WrapAnywhere }
            ActionButton { text: "Назад"; onClicked: page.edit(-2) }
        }
        ColumnLayout {
            visible: page.indexEditing >= -1 && !page.original.readonly
            Layout.fillWidth: true
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                ActionButton { leadingGlyph: "back"; Accessible.name: "К списку"; visible: !page.dirty; onClicked: page.edit(-2) }
                PageText { heading: true; Layout.fillWidth: true; text: page.creating && page.allWindows ? "Новое правило" : page.label(page.values) }
                ActionButton {
                    visible: !page.creating && page.indexEditing > 0
                    leadingGlyph: "up"
                    Accessible.name: "Выше в списке"
                    enabled: !page.dirty
                    onClicked: page.save({move_to:page.indexEditing-1})
                }
                ActionButton {
                    visible: !page.creating && page.indexEditing < page.rows.length-1
                    leadingGlyph: "down"
                    Accessible.name: "Ниже в списке"
                    enabled: !page.dirty
                    onClicked: page.save({move_to:page.indexEditing+1})
                }
                ActionButton {
                    visible: page.picking || (!page.advanced && !page.values.excludes.length && page.values.matches.length <= 1)
                    text: page.picking ? "Закрыть выбор" : "Выбрать окно"
                    leadingGlyph: "shot_select"
                    onClicked: {
                        page.pickerField = "matches";
                        page.pickerIndex = 0;
                        page.caption = "";
                        page.picking = !page.picking;
                    }
                }
            }
            Loader {
                Layout.fillWidth: true
                active: page.picking
                visible: active
                sourceComponent: RulePicker {
                    windows: page.link.windows ?? []
                    onChosen: (id, title) => page.choose(id,title)
                }
            }
            RowLayout {
                ActionButton { Layout.fillWidth: true; text: "Параметры"; selected: !page.preview; onClicked: page.preview = false }
                ActionButton { Layout.fillWidth: true; text: "Предпросмотр"; selected: page.preview; onClicked: page.preview = true }
            }
            Loader {
                Layout.fillWidth: true
                sourceComponent: page.preview ? visual : parameters
            }
            PageText {
                visible: page.conflict
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Tokens.warning
                text: "Для этого приложения задано другое размещение. Проверьте порядок и условия правил."
            }
            PageText {
                visible: page.allWindows || page.emptyCondition
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Tokens.warning
                text: page.emptyCondition ? "Заполните или удалите пустые условия."
                    : page.values.excludes.length ? "Правило затронет все окна, кроме исключений."
                    : "Без условий правило затронет все окна."
            }
            SettingToggle {
                id: confirmAll
                visible: page.allWindows && (page.creating || page.draft.matches !== undefined || page.draft.excludes !== undefined)
                text: "Применить ко всем окнам"
                current: page.global
                onEdited: state => page.global = state
            }
            RowLayout {
                Layout.fillWidth: true
                ActionButton {
                    visible: page.indexEditing >= 0
                    leadingGlyph: "trash"
                    Accessible.name: "Удалить"
                    text: page.removing ? "Удалить?" : ""
                    onClicked: { if (page.removing) page.save({delete:true}); else page.removing = true; }
                }
                Item { Layout.fillWidth: true }
                ActionButton { text: "Отмена"; onClicked: page.edit(-2) }
                ActionButton {
                    text: "Сохранить"
                    selected: true
                    enabled: page.dirty && !page.emptyCondition && (!confirmAll.visible || page.global)
                    onClicked: page.save(page.draft)
                }
            }
            PageText { visible: !!rules.issue; text: rules.issue; color: Tokens.warning; Layout.fillWidth: true; wrapMode: Text.Wrap }
        }
    }
    Component {
        id: visual
        RulePreview {
            values: page.values
            spaces: page.spaces
            appName: page.label(page.values)
            appIcon: page.app?.icon ?? ""
            readonly property string path: page.link.wallpapers?.[displayName] ?? page.link.wallpapers?.["*"] ?? ""
            wallpaper: path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : Qt.resolvedUrl("../assets/dusk.png").toString()
            onEdited: patch => page.apply(patch)
        }
    }
    Component {
        id: parameters
        RuleParameters {
            values: page.values
            original: page.original
            spaces: page.spaces
            monitors: page.monitors
            caption: page.caption
            pickerField: page.pickerField
            pickerIndex: page.pickerIndex
            onToggleTitle: checked => {
                const title = page.caption;
                const rows = page.values[page.pickerField].slice();
                rows[page.pickerIndex] = Object.assign({},rows[page.pickerIndex],{title:checked ? Info.exact(title) : ""});
                page.apply({[page.pickerField]:rows});
                page.caption = title;
            }
            onToggleAdvanced: page.advanced = !page.advanced
            onPick: (field,index) => {
                page.caption = "";
                page.pickerField = field;
                page.pickerIndex = index;
                page.picking = true;
            }
            advanced: page.advanced
            onEdited: patch => page.apply(patch)
        }
    }
}
