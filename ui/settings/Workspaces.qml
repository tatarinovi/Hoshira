pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../design"
import "../services"

ColumnLayout {
    id: page
    required property string executable
    readonly property var screens: Quickshell.screens.map(s => s.name)
    readonly property var rows: (desks.value ?? []).map((r,i) => Object.assign({},r,{id:i}))
    readonly property var outputs: [...new Set([...screens, ...rows.map(r => r.output ?? "")])]
    readonly property bool busy: desks.busy
    property int indexEditing: -2
    readonly property bool dirty: indexEditing !== -2
    property bool removing: false
    property var draft: ({})
    readonly property var original: rows[indexEditing] ?? ({name:"", output:"", icon:"workspace", startup:false})
    readonly property var values: Object.assign({},original,draft)
    property var moving: null
    property point pointer
    spacing: 16

    PresetFile {
        id: desks
        section: "workspaces"
        executable: page.executable
        onAccepted: page.edit(-2,"")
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
        move(moving, output, row?.id ?? moving.id);
    }
    component Handle: MouseArea {
        id: handle
        required property var payload
        property point origin
        signal activated()
        preventStealing: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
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
            text: Tr.t("workspaces.withoutWindows")
            wrapMode: Text.Wrap
        }
        ActionButton {
            text: Tr.t("common.refresh")
            enabled: !page.busy
            onClicked: desks.refresh()
        }
        ActionButton {
            text: Tr.t("common.addDesktop")
            selected: true
            leadingGlyph: "plus"
            enabled: !page.busy && !!desks.value
            onClicked: page.edit(-1,"")
        }
    }
    PageText {
        Layout.fillWidth: true
        text: desks.issue
        visible: !!text
        color: Tokens.warning
        wrapMode: Text.Wrap
    }

    SettingsGroup {
        visible: page.dirty
        enabled: !page.busy
        heading: page.indexEditing === -1 ? Tr.t("workspaces.newDesktop") : Tr.t("workspaces.editDesktop")
        icon: page.values.icon ?? "workspace"
        PresetText {
            title: Tr.t("common.desktopName")
            hint: Tr.t("workspaces.working")
            current: page.values.name
            original: page.original.name
            onEdited: value => page.change("name", value)
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: ["workspace","home","code","browser","chat","music","game","folder","command","palette"]
                ActionButton {
                    id: iconButton
                    required property string modelData
                    required property int index
                    Accessible.name: [Tr.t("workspaces.desktops"),Tr.t("workspaces.home"),Tr.t("common.code"),Tr.t("workspaces.browser"),Tr.t("workspaces.communication"),Tr.t("common.music"),Tr.t("common.games"),Tr.t("workspaces.folder"),Tr.t("common.terminal"),Tr.t("workspaces.creativity")][index]
                    implicitWidth: 36
                    selected: page.values.icon === modelData
                    contentItem: Glyph { kind: iconButton.modelData; size: 18 }
                    onClicked: page.change("icon",modelData)
                }
            }
        }
        PageText { text: Tr.t("common.monitor") }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: ["",...page.outputs.filter(n => n)]
                ActionButton {
                    required property string modelData
                    text: modelData || Tr.t("common.automatic")
                    selected: page.values.output === modelData
                    onClicked: page.change("output",modelData)
                }
            }
        }
        SettingToggle {
            text: Tr.t("workspaces.openAtLogin")
            current: page.values.startup
            resetValue: page.original.startup
            resetHint: Tr.t("common.asInFile")
            onEdited: state => page.change("startup",state)
        }
        PageText {
            Layout.fillWidth: true
            visible: page.indexEditing >= 0
            text: Tr.t("workspaces.checkRulesWindowsHotKeys")
            wrapMode: Text.Wrap
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                visible: page.indexEditing >= 0
                text: page.removing ? Tr.t("common.confirmDelete") : Tr.t("common.delete")
                leadingGlyph: "trash"
                onClicked: {
                    if (page.removing) desks.save({index:page.indexEditing, delete:true});
                    else page.removing = true;
                }
            }
            Item { Layout.fillWidth: true }
            ActionButton { text: Tr.t("common.cancel"); onClicked: page.edit(-2,"") }
            ActionButton {
                text: Tr.t("common.save")
                selected: true
                enabled: !!page.values.name.trim() && Object.keys(page.draft).length > 0
                onClicked: desks.save(Object.assign({index:page.indexEditing},page.draft))
            }
        }
    }
    PageText {
        visible: !page.dirty && page.rows.some(row => !row.readonly)
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: Tr.t("workspaces.dragEditOrderMonitor")
    }
    GridLayout {
        visible: !page.dirty
        Layout.fillWidth: true
        columns: width >= 660 ? 2 : 1
        columnSpacing: 16
        rowSpacing: 16
        Repeater {
            model: page.outputs
            SettingsGroup {
                id: output
                required property string modelData
                readonly property var members: page.rows.filter(row => (row.output ?? "") === modelData)
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignTop
                heading: modelData ? modelData + (page.screens.includes(modelData) ? "" : Tr.t("common.disabledSuffix")) : Tr.t("common.automatic")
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
                        implicitHeight: content.implicitHeight + 24
                        radius: Tokens.radius
                        color: target.containsDrag ? Tokens.panelSelection : Tokens.expressive ? Tokens.surfaceHighest : Qt.alpha(Tokens.text,0.045)
                        border.color: target.containsDrag ? Tokens.accent : "transparent"
                        DropArea {
                            id: target
                            anchors.fill: parent
                            enabled: !card.row.readonly
                            keys: ["hoshira-workspace"]
                            onDropped: page.drop(output.modelData,card.row)
                        }
                        ColumnLayout {
                            id: content
                            x: 12
                            y: 12
                            width: parent.width - 24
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
                                    payload: card.row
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
                                Glyph { kind: card.row.icon ?? "workspace"; ink: Tokens.muted; size: 18 }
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
                                    Accessible.name: Tr.t("common.edit") + card.row.name
                                    contentItem: Glyph {kind: "edit"; size: 15}
                                    onClicked: page.edit(card.row.id,"")
                                }
                            }
                        }
                    }
                }
                ActionButton {
                    id: addDesk
                    Layout.fillWidth: true
                    text: Tr.t("common.addDesktop")
                    leadingGlyph: "plus"
                    enabled: !page.busy && !!desks.value
                    selected: emptyDrop.containsDrag
                    onClicked: page.edit(-1,output.modelData)
                    DropArea {
                        id: emptyDrop
                        enabled: !!page.moving
                        anchors.fill: parent
                        keys: ["hoshira-workspace"]
                        onDropped: page.drop(output.modelData,null)
                    }
                }
            }
        }
    }
    SettingsGroup {
        visible: !page.dirty && page.rows.some(row => !row.readonly)
        heading: Tr.t("common.onLogin")
        icon: "autostart"
        description: Tr.t("workspaces.selectMonitor")
        Flow {
            Layout.fillWidth: true
            spacing: 8
            ActionButton {
                text: Tr.t("common.automatic")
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
        Drag.keys: ["hoshira-workspace"]
        Drag.hotSpot.x: 12
        Drag.hotSpot.y: 18
        PageText { id: dragLabel; anchors.centerIn: parent; width: parent.width-20; text: page.moving?.name ?? ""; color: Tokens.text }
    }
}
