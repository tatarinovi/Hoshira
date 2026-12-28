pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "../modules"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    signal openStartup(int entry, string workspace, string revision)
    readonly property var screens: Quickshell.screens.map(s => s.name)
    readonly property var rows: (desks.value ?? []).map((r,i) => Object.assign({},r,{id:i}))
    readonly property var outputs: [...new Set([...screens, ...rows.map(r => r.output ?? "")])]
    readonly property var apps: (startup.value ?? []).map((r,i) => Object.assign({},r,{id:i}))
    readonly property bool busy: desks.busy || startup.busy
    property int indexEditing: -2
    readonly property bool dirty: indexEditing !== -2
    property bool removing: false
    property var draft: ({})
    readonly property var original: rows[indexEditing] ?? ({name:"", output:"", icon:"workspace", startup:false})
    readonly property var values: Object.assign({},original,draft)
    property var moving: null
    property point pointer
    spacing: 12

    PresetFile {
        id: desks
        section: "workspaces"
        executable: page.executable
        onAccepted: page.edit(-2,"")
    }
    PresetFile {
        id: startup
        section: "autostart"
        executable: page.executable
    }
    function edit(index: int, output: string): void {
        indexEditing = index;
        draft = index === -1 && output ? {output} : {};
        removing = false;
        desks.issue = "";
    }
    function change(key: string, value: var): void {
        draft = Object.assign({},draft,{[key]:value});
        removing = false;
    }
    function move(row: var, output: string, to: int): void {
        if (row.id === to && row.output === output) return;
        desks.save({index:row.id, output, move_to:to});
    }
    function drop(output: string, row: var): void {
        if (!moving || busy) return;
        if (moving.app) {
            if (row && row.name && moving.app.workspace !== row.name)
                startup.save({index:moving.app.id, workspace:row.name});
        } else move(moving.desk, output, row?.id ?? moving.desk.id);
    }
    component Handle: MouseArea {
        id: handle
        required property var payload
        property point origin
        signal activated()
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : payload.app ? Qt.PointingHandCursor : Qt.OpenHandCursor
        onPressed: mouse => origin = Qt.point(mouse.x,mouse.y)
        onPositionChanged: mouse => {
            if (!pressed || (!page.moving && Math.hypot(mouse.x-origin.x,mouse.y-origin.y) < Tokens.style.startDragDistance)) return;
            page.pointer = mapToItem(page,mouse.x,mouse.y);
            page.moving = payload;
        }
        onReleased: {
            if (page.moving) {
                page.ghost.Drag.drop();
                page.moving = null;
            } else activated();
        }
        onCanceled: page.moving = null
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !page.dirty
        PageText {
            Layout.fillWidth: true
            text: "Именованные столы остаются даже без окон."
            wrapMode: Text.Wrap
        }
        ActionButton {
            text: "Обновить"
            enabled: !page.busy
            onClicked: { desks.refresh(); startup.refresh(); }
        }
        ActionButton {
            text: "Добавить стол"
            selected: true
            leadingGlyph: "plus"
            enabled: !page.busy && !!desks.value
            onClicked: page.edit(-1,"")
        }
    }
    PageText {
        Layout.fillWidth: true
        text: desks.issue || startup.issue
        visible: !!text
        color: Tokens.warning
        wrapMode: Text.Wrap
    }

    SettingsGroup {
        visible: page.dirty
        enabled: !page.busy
        heading: page.indexEditing === -1 ? "Новый рабочий стол" : "Изменить рабочий стол"
        icon: page.values.icon ?? "workspace"
        PresetText {
            title: "Имя стола"
            hint: "Работа"
            current: page.values.name
            original: page.original.name
            onEdited: value => page.change("name", value)
        }
        Flow {
            Layout.fillWidth: true
            spacing: 5
            Repeater {
                model: ["workspace","home","code","browser","chat","music","game","folder","command","palette"]
                ActionButton {
                    id: iconButton
                    required property string modelData
                    required property int index
                    Accessible.name: ["Столы","Дом","Код","Браузер","Общение","Музыка","Игры","Папка","Терминал","Творчество"][index]
                    implicitWidth: 38
                    selected: page.values.icon === modelData
                    contentItem: Glyph { kind: iconButton.modelData; size: 18 }
                    onClicked: page.change("icon",modelData)
                }
            }
        }
        PageText { text: "Монитор" }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: ["",...page.outputs.filter(n => n)]
                ActionButton {
                    required property string modelData
                    text: modelData || "Автоматически"
                    selected: page.values.output === modelData
                    onClicked: page.change("output",modelData)
                }
            }
        }
        SettingToggle {
            text: "Открывать при входе"
            current: page.values.startup
            resetValue: page.original.startup
            resetHint: "Как в файле"
            onEdited: state => page.change("startup",state)
        }
        PageText {
            Layout.fillWidth: true
            visible: page.indexEditing >= 0
            text: "При смене имени проверьте правила окон и горячие клавиши."
            wrapMode: Text.Wrap
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                visible: page.indexEditing >= 0
                text: page.removing ? "Подтвердить удаление" : "Удалить"
                leadingGlyph: "trash"
                onClicked: {
                    if (page.removing) desks.save({index:page.indexEditing, delete:true});
                    else page.removing = true;
                }
            }
            Item { Layout.fillWidth: true }
            ActionButton { text: "Отмена"; onClicked: page.edit(-2,"") }
            ActionButton {
                text: "Сохранить"
                selected: true
                enabled: !!page.values.name.trim() && Object.keys(page.draft).length > 0
                onClicked: desks.save(Object.assign({index:page.indexEditing},page.draft))
            }
        }
    }
    GridLayout {
        visible: !page.dirty
        Layout.fillWidth: true
        columns: width >= 660 ? 2 : 1
        columnSpacing: 12
        rowSpacing: 12
        Repeater {
            model: page.outputs
            SettingsGroup {
                id: output
                required property string modelData
                readonly property var members: page.rows.filter(row => (row.output ?? "") === modelData)
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignTop
                heading: modelData ? modelData + (page.screens.includes(modelData) ? "" : " · отключён") : "Автоматически"
                icon: "monitor"
                Repeater {
                    model: output.members
                    Rectangle {
                        id: card
                        objectName: "workspaceCard-" + (row.name ?? "")
                        required property var modelData
                        required property int index
                        readonly property var row: modelData
                        Layout.fillWidth: true
                        implicitHeight: content.implicitHeight + 22
                        radius: Tokens.radius
                        color: target.containsDrag ? Tokens.panelSelection : Qt.alpha(Tokens.text,0.045)
                        border.color: target.containsDrag ? Tokens.accent : "transparent"
                        DropArea {
                            id: target
                            anchors.fill: parent
                            enabled: !card.row.readonly
                            keys: ["sorae-workspace"]
                            onDropped: page.drop(output.modelData,card.row)
                        }
                        ColumnLayout {
                            id: content
                            x: 10
                            y: 11
                            width: parent.width - 20
                            spacing: 8
                            PageText {
                                visible: !!card.row.readonly
                                text: card.row.description ?? ""
                                Layout.fillWidth: true
                            }
                            RowLayout {
                                visible: !card.row.readonly
                                Layout.fillWidth: true
                                spacing: 8
                                Handle {
                                    implicitWidth: 21
                                    implicitHeight: 32
                                    payload: ({desk:card.row, label:card.row.name})
                                    objectName: "workspaceHandle-" + card.row.name
                                    enabled: !page.busy
                                    onActivated: page.edit(card.row.id,"")
                                    Grid {
                                        anchors.centerIn: parent
                                        columns: 2
                                        spacing: 3
                                        Repeater {
                                            model: 6
                                            Rectangle {width: 3; height: 3; radius: 1.5; color: Tokens.muted}
                                        }
                                    }
                                }
                                PageText { text: String(card.index+1); font.family: Tokens.numberFont }
                                Glyph { kind: card.row.icon ?? "workspace"; ink: Tokens.accent; size: 19 }
                                PageText {
                                    Layout.fillWidth: true
                                    text: card.row.name ?? ""
                                    color: Tokens.text
                                    font.weight: Font.DemiBold
                                    font.pixelSize: Tokens.body
                                }
                                Glyph { visible: !!card.row.startup; kind: "pin"; ink: Tokens.accent; size: 16 }
                                ActionButton {
                                    id: pencil
                                    implicitWidth: 32
                                    implicitHeight: 32
                                    enabled: !page.busy
                                    Accessible.name: "Изменить " + card.row.name
                                    contentItem: Glyph {kind: "edit"; size: 15}
                                    onClicked: page.edit(card.row.id,"")
                                }
                            }
                            Flow {
                                visible: !card.row.readonly
                                Layout.fillWidth: true
                                spacing: 6
                                Repeater {
                                    model: page.apps.filter(app => !!app.workspace && app.workspace === card.row.name)
                                    Rectangle {
                                        id: chip
                                        required property var modelData
                                        readonly property var app: modelData.app_id && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(modelData.app_id) : null
                                        readonly property string title: app?.name || modelData.app_id || modelData.command
                                        width: Math.min(parent.width,label.implicitWidth + 43)
                                        height: 32
                                        radius: Tokens.radius
                                        opacity: modelData.enabled ? 1 : 0.55
                                        color: grip.containsMouse ? Tokens.hover : Tokens.surface
                                        Image {
                                            id: logo
                                            x: 9
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 17; height: 17
                                            source: chip.app?.icon ? Quickshell.iconPath(chip.app.icon,true) : ""
                                            visible: status === Image.Ready
                                        }
                                        TaskGlyph {
                                            x: 9
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: !logo.visible
                                            appId: chip.modelData.app_id || ""
                                            categories: chip.app?.categories ?? []
                                            ink: Tokens.accent
                                            size: 17
                                        }
                                        PageText {
                                            id: label
                                            x: 32
                                            width: parent.width - x - 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: chip.title
                                            color: Tokens.text
                                        }
                                        Handle {
                                            id: grip
                                            objectName: "startupHandle-" + chip.modelData.id
                                            anchors.fill: parent
                                            payload: ({app:chip.modelData,label:chip.title})
                                            hoverEnabled: true
                                            enabled: !page.busy
                                            onActivated: page.openStartup(chip.modelData.id,card.row.name,startup.revision)
                                        }
                                    }
                                }
                                ActionButton {
                                    id: addApp
                                    text: page.apps.some(a => a.workspace === card.row.name) ? "" : "Приложение"
                                    implicitWidth: text ? 134 : 32
                                    implicitHeight: 32
                                    leftPadding: 8
                                    Accessible.name: "Добавить приложение · " + card.row.name
                                    contentItem: Row {
                                        spacing: 5
                                        Glyph {kind: "plus"; size: 16; anchors.verticalCenter: parent.verticalCenter}
                                        PageText {text: addApp.text; anchors.verticalCenter: parent.verticalCenter}
                                    }
                                    enabled: !page.busy && !!startup.value
                                    onClicked: page.openStartup(-1,card.row.name,startup.revision)
                                }
                            }
                        }
                    }
                }
                ActionButton {
                    id: addDesk
                    Layout.fillWidth: true
                    text: "Добавить стол"
                    leadingGlyph: "plus"
                    enabled: !page.busy && !!desks.value
                    selected: emptyDrop.containsDrag
                    onClicked: page.edit(-1,output.modelData)
                    DropArea {
                        id: emptyDrop
                        enabled: !!page.moving?.desk
                        anchors.fill: parent
                        keys: ["sorae-workspace"]
                        onDropped: page.drop(output.modelData,null)
                    }
                }
            }
        }
    }
    SettingsGroup {
        visible: !page.dirty
        heading: "При входе"
        icon: "autostart"
        description: "Закреплённый стол открывается при запуске Biri. Если монитор отключён, размещением управляет композитор."
        Flow {
            Layout.fillWidth: true
            spacing: 6
            ActionButton {
                text: "Автоматически"
                selected: !page.rows.some(r => r.startup)
                enabled: !page.busy
                onClicked: if (!selected) desks.save({index:page.rows.find(r => r.startup).id,startup:false})
            }
            Repeater {
                model: page.rows.filter(r => !r.readonly)
                ActionButton {
                    required property var modelData
                    text: modelData.name
                    selected: modelData.startup
                    enabled: !page.busy
                    onClicked: if (!selected) desks.save({index:modelData.id,startup:true})
                }
            }
        }
        PageText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: "Перетащите стол за точки, чтобы изменить порядок или монитор. Нажмите на приложение для настройки автозапуска или перетащите его на другой стол."
        }
    }
    // The drag preview is reparented to the Loader, outside this ColumnLayout.
    // qmllint disable Quick.layout-positioning
    property Rectangle ghost: Rectangle {
        parent: page.parent
        visible: !!page.moving
        width: Math.min(210,dragLabel.implicitWidth+26)
        height: 36
        radius: Tokens.radius
        color: Tokens.panel
        border.color: Tokens.accent
        z: 5
        x: page.pointer.x - 12
        y: page.pointer.y - 18
        // qmllint enable Quick.layout-positioning
        Drag.active: !!page.moving
        Drag.keys: ["sorae-workspace"]
        Drag.hotSpot.x: 12
        Drag.hotSpot.y: 18
        PageText { id: dragLabel; anchors.centerIn: parent; width: parent.width-20; text: page.moving?.label ?? ""; color: Tokens.text }
    }
}
