pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../services"
import "../../design"

// Shared model, agent and session chooser. Only the server supplies the options.
Popup {
    id: menu
    required property AssistantService service
    property real modelAnchor: 0
    required property real selectorTop
    readonly property real popupBottom: selectorTop - 6
    property string category: ""
    readonly property bool history: category === "history"
    readonly property bool models: category === "model"
    property var expanded: []
    function provider(id: string): string {
        const key = id.split("/")[0];
        return ({"openai":"OpenAI","opencode":"OpenCode","opencode-go":"OpenCode Go",
            "openrouter":"OpenRouter","google":"Google","anthropic":"Anthropic",
            "github-copilot":"GitHub Copilot","xai":"xAI","deepseek":"DeepSeek"})[key]
            || key.charAt(0).toUpperCase()+key.slice(1);
    }
    function groupedName(row: var): string {
        const name = row.name || row.id;
        const split = name.indexOf("/");
        if (split < 0) return name;
        const prefix = name.slice(0,split).trim().toLowerCase();
        const key = row.id.split("/")[0];
        if (prefix !== key.toLowerCase() && prefix !== provider(key).toLowerCase()) return name;
        return name.slice(split+1).trim() || name;
    }
    readonly property var entries: {
        if (history) {
            const pins = new Set(service.pinnedSessions);
            const ordered = service.sessions.slice().sort((a,b) =>
                (Date.parse(b.updatedAt) || 0) - (Date.parse(a.updatedAt) || 0));
            const pinned = ordered.filter(row => pins.has(row.id));
            return pinned.map(row => Object.assign({},row,{group:Tr.t("common.pinned")}))
                .concat(ordered.filter(row => !pins.has(row.id)).map(row =>
                    Object.assign({},row,{group:pinned.length ? Tr.t("assistantMenu.chats") : ""})));
        }
        if (!models) return service.modes;
        // An id is consumed at most once. Stale preferences never create a choice.
        const available = new Map();
        for (const row of service.models)
            if (!available.has(row.id)) available.set(row.id,row);
        const result = [];
        function take(ids, group) {
            for (const id of ids) {
                if (!available.has(id)) continue;
                result.push(Object.assign({},available.get(id),{group:group}));
                available.delete(id);
            }
        }
        take(service.pinnedModels,Tr.t("common.pinned"));
        take(service.recentModels,Tr.t("common.recent"));
        take(Array.from(available.keys()),Tr.t("assistantMenu.models"));
        return result;
    }
    readonly property string current: history ? service.sessionId : category === "mode" ? service.modeId : service.modelId
    readonly property var choices: {
        const needle = query.text.trim().toLowerCase();
        const matches = needle ? entries.filter(row =>
            [row.name,row.id,row.title,row.directory,models ? provider(row.id) : ""]
                .join(" ").toLowerCase().includes(needle)) : entries;
        if (!models) return matches;
        const result = [];
        const groups = new Map();
        for (const row of matches) {
            if (row.group !== Tr.t("assistantMenu.models") || !row.id.includes("/")) {
                result.push(row);
                continue;
            }
            const key = row.id.split("/")[0];
            if (!groups.has(key)) groups.set(key,[]);
            groups.get(key).push(row);
        }
        for (const key of Array.from(groups.keys()).sort()) {
            const rows = groups.get(key);
            if (needle) {
                for (const row of rows) result.push(Object.assign({},row,{group:provider(key),name:groupedName(row)}));
                continue;
            }
            const opened = expanded.includes(key);
            result.push({section:key,name:provider(key),count:rows.length,opened:opened,group:Tr.t("assistantMenu.models")});
            if (opened) for (const row of rows) result.push(Object.assign({},row,{nested:true,name:groupedName(row)}));
        }
        return result;
    }
    readonly property int headingHeight: 28
    readonly property int headings: models || history ? choices.filter((row,i)=>startsGroup(i)).length : 0
    function startsGroup(index: int): bool {
        return index >= 0 && !!choices[index]?.group && choices[index-1]?.group !== choices[index].group;
    }
    property var removing: null
    onClosed: { actions.close(); removing = null; }
    function present(kind: string): void {
        category = kind;
        query.clear();
        if (history) service.change({command:"history"});
        open();
    }
    function choose(index: int): void {
        const row = choices[index];
        if (!row || !service.idle || removing) return;
        if (row.section) {
            expanded = row.opened ? expanded.filter(key=>key!==row.section) : expanded.concat([row.section]);
            list.currentIndex = index;
            return;
        }
        if (row.id !== current) {
            if (history) service.change({command:"load",id:row.id,directory:row.directory || ""});
            else service.change({command:category,id:row.id});
        }
        close();
    }
    modal: true
    dim: false
    focus: true
    padding: 10
    width: Math.min(history ? 460 : 350,parent.width-24)
    height: removing ? 146 : models && service.models.length > 10 ? Math.min(446,Math.max(0,popupBottom-10))
        : Math.min(history ? parent.height-64 : Math.max(0,popupBottom-10), 2 * padding + (query.visible ? 46 : 0)
                     + Math.max(50,list.count * (history ? 58 : 40) + headings * headingHeight))
    x: history ? parent.width-width-18 : models ? Math.min(modelAnchor,parent.width-width-12) : 16
    y: history ? 52 : popupBottom-height
    background: PopupSurface {}
    onOpened: {
        list.currentIndex = models || history ? 0 : Math.max(0,entries.findIndex(row=>row.id === current));
        if (models || history) list.positionViewAtBeginning();
        else list.positionViewAtIndex(list.currentIndex,ListView.Contain);
        if (query.visible) query.forceActiveFocus();
        else list.forceActiveFocus();
    }
    contentItem: ColumnLayout {
        spacing: 8
        Field {
            id: query
            objectName: "assistantChoiceQuery"
            visible: !menu.removing && (menu.history || menu.models || menu.entries.length > 7)
            Layout.fillWidth: true
            placeholderText: menu.history ? Tr.t("assistantMenu.chat") : menu.models ? Tr.t("common.modelOrProvider") : Tr.t("assistantMenu.findAgent")
            onTextChanged: list.currentIndex = 0
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            onAccepted: menu.choose(list.currentIndex)
        }
        IslandLabel {
            visible: !!menu.removing
            Layout.fillWidth: true
            text: Tr.t("common.deleteNamedPrefix") + (menu.removing?.title || Tr.t("common.chat")) + Tr.t("assistantMenu.chatsCancelDelete")
            maximumLineCount: 3
            elide: Text.ElideRight
        }
        RowLayout {
            visible: !!menu.removing
            Layout.alignment: Qt.AlignRight
            ActionButton {
                objectName: "assistantDeleteCancel"
                text: Tr.t("common.cancel")
                onClicked: { menu.removing = null; query.forceActiveFocus(); }
            }
            ActionButton {
                objectName: "assistantDeleteConfirm"
                text: Tr.t("common.delete")
                enabled: menu.service.idle
                onClicked: {
                    if (!menu.removing) return;
                    menu.service.change({command:"delete",id:menu.removing.id});
                    menu.close();
                }
            }
        }
        ListView {
            id: list
            visible: !menu.removing
            objectName: "assistantChoices"
            Layout.fillHeight: true
            Layout.fillWidth: true
            model: menu.choices
            clip: true
            Keys.onReturnPressed: menu.choose(currentIndex)
            Keys.onEnterPressed: menu.choose(currentIndex)
            ScrollBar.vertical: ScrollBar {}
            IslandLabel {
                anchors.centerIn: parent
                visible: !list.count
                text: menu.service.pending ? Tr.t("common.loading") : query.text ? Tr.t("common.nothingFound") : menu.history ? Tr.t("common.emptyHistory") : Tr.t("assistantMenu.noAvailable")
                color: Tokens.muted
            }
            delegate: Item {
                id: choice
                required property int index
                required property var modelData
                readonly property bool section: !!modelData.section
                readonly property bool checkedOption: modelData.id === menu.current
                readonly property string label: modelData.name || modelData.title || modelData.id
                width: list.width
                height: (menu.history ? 58 : 40) + (heading.visible ? menu.headingHeight : 0)
                readonly property bool highlighted: ListView.isCurrentItem
                IslandLabel {
                    id: heading
                    x: 12
                    lineHeight: 1
                    height: menu.headingHeight
                    verticalAlignment: Text.AlignVCenter
                    visible: (menu.models || menu.history) && menu.startsGroup(choice.index)
                    text: choice.modelData.group || ""
                    color: Tokens.muted
                    font.pixelSize: Tokens.caption
                }
                AbstractButton {
                    id: select
                    HoverHandler { enabled: select.enabled; cursorShape: Qt.PointingHandCursor }
                    objectName: choice.section ? "assistantProvider-" + choice.modelData.section : ""
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: menu.history ? 58 : 40
                    hoverEnabled: true
                    Accessible.name: choice.label
                    leftPadding: choice.modelData.nested ? 32 : 12
                    rightPadding: menu.models ? 6 : 12
                    onClicked: menu.choose(choice.index)
                    background: Rectangle {
                        radius: Tokens.radius
                        color: select.hovered || choice.highlighted ? Tokens.hover : "transparent"
                    }
                    contentItem: RowLayout {
                        Glyph {
                            visible: choice.section
                            kind: "down"
                            size: 15
                            rotation: choice.modelData.opened ? 0 : -90
                            ink: Tokens.muted
                            Behavior on rotation { NumberAnimation { duration: Tokens.fade } }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            IslandLabel {
                                Layout.fillWidth: true
                                text: choice.label
                                color: choice.checkedOption ? Tokens.accent : Tokens.text
                                lineHeight: 1
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                            }
                            IslandLabel {
                                Layout.fillWidth: true
                                visible: menu.history
                                text: choice.modelData.directory || Tr.t("common.withoutProject")
                                color: Tokens.muted
                                lineHeight: 1
                                wrapMode: Text.NoWrap
                                elide: Text.ElideMiddle
                                font.pixelSize: Tokens.caption
                            }
                        }
                        IslandLabel {
                            visible: choice.section
                            text: String(choice.modelData.count ?? "")
                            lineHeight: 1
                            color: Tokens.muted
                            Layout.rightMargin: 8
                        }
                        Glyph { visible: choice.checkedOption; kind: "check"; size: 17; ink: Tokens.accent }
                        AbstractButton {
                            id: pin
                            HoverHandler { enabled: pin.enabled; cursorShape: Qt.PointingHandCursor }
                            objectName: menu.models ? "assistantPin-" + choice.modelData.id : ""
                            visible: menu.models && !choice.section
                            readonly property bool pinned: choice.modelData.group === Tr.t("common.pinned")
                            enabled: menu.service.idle && menu.service.supportsPins
                            implicitWidth: 32
                            implicitHeight: 32
                            hoverEnabled: true
                            Accessible.name: pin.pinned ? Tr.t("assistantMenu.unpinModel") : Tr.t("assistantMenu.pinModel")
                            onClicked: menu.service.togglePin(choice.modelData.id)
                            Hint { showing: pin.hovered; text: pin.enabled ? pin.Accessible.name : Tr.t("common.coreHoshira") }
                            background: Rectangle { radius: Tokens.radius; color: pin.hovered ? Tokens.hover : "transparent" }
                            contentItem: Item {
                                Glyph {
                                    anchors.centerIn: parent
                                    kind: "pin"
                                    size: 18
                                    rotation: pin.pinned ? 0 : 35
                                    ink: pin.pinned || pin.hovered ? Tokens.accent : Tokens.muted
                                }
                            }
                        }
                        AbstractButton {
                            id: more
                            HoverHandler { enabled: more.enabled; cursorShape: Qt.PointingHandCursor }
                            objectName: "assistantMore-" + choice.modelData.id
                            visible: menu.history
                            enabled: menu.service.idle
                            implicitWidth: 32
                            implicitHeight: 32
                            hoverEnabled: true
                            Accessible.name: Tr.t("assistantMenu.actions") + choice.label
                            onClicked: {
                                actions.entry = choice.modelData;
                                const pt = mapToItem(menu.contentItem,width,height);
                                actions.x = Math.max(0,pt.x-actions.width);
                                actions.y = pt.y + actions.height < menu.availableHeight
                                    ? pt.y : Math.max(0,pt.y-height-actions.height);
                                actions.open();
                            }
                            background: Rectangle {
                                radius: Tokens.radius
                                color: more.hovered || more.visualFocus ? Tokens.hover : "transparent"
                            }
                            contentItem: Item {
                                Glyph { anchors.centerIn: parent; size: 20; kind:"more"; ink: more.hovered ? Tokens.accent : Tokens.text }
                            }
                        }
                    }
                }
            }
        }
    }
    Popup {
        id: actions
        property var entry: null
        readonly property bool pinned: entry?.group === Tr.t("common.pinned")
        parent: menu.contentItem
        modal: true
        dim: false
        focus: true
        padding: 6
        width: Math.min(menu.availableWidth,186)
        height: buttons.implicitHeight + 2*padding
        background: PopupSurface {}
        contentItem: ColumnLayout {
            id: buttons
            spacing: 4
            IslandLabel {
                visible: !menu.service.supportsPins
                Layout.fillWidth: true
                text: Tr.t("assistantMenu.coreHoshira")
                font.pixelSize: Tokens.label
            }
            ActionButton {
                objectName: "assistantPin-" + (actions.entry?.id ?? "")
                Layout.fillWidth: true
                enabled: menu.service.supportsPins
                text: !enabled ? "hoshira rebuild" : actions.pinned ? Tr.t("common.unpin") : Tr.t("common.pin")
                leadingGlyph: "pin"
                onClicked: {
                    const id = actions.entry.id;
                    actions.close();
                    menu.service.toggleSessionPin(id);
                }
            }
            ActionButton {
                objectName: "assistantDelete-" + (actions.entry?.id ?? "")
                Layout.fillWidth: true
                visible: menu.history && menu.service.canDelete
                text: Tr.t("common.delete")
                leadingGlyph: "trash"
                onClicked: {
                    menu.removing = actions.entry;
                    actions.close();
                }
            }
        }
    }
}
