pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "UmbrielAdvancedLabels.js" as Labels
import "UmbrielAdvancedModel.js" as Model

ColumnLayout {
    id: page
    required property var source
    required property var link
    property string query: ""
    Layout.fillWidth: true
    spacing: 16

    property string section: ""
    property string selectedPath: ""
    property var localSearch: null
    readonly property var catalog: Labels.catalog(source.schema ?? [])
    readonly property var addressed: Labels.addressed(catalog.fields, search.text)
    readonly property var matches: Labels.filter(catalog.fields, section, addressed?.path ?? search.text)
    readonly property int selection: Math.max(0, matches.findIndex(entry => entry.opt.path === selectedPath))
    readonly property var field: matches[selection] ?? null
    readonly property var array: field?.array ?? []
    readonly property string group: array.join(".")
    readonly property var names: field?.names ?? []
    readonly property bool resolved: !!field && (!names.length || !!primary.key) && (names.length < 2 || !!secondary.key)
    readonly property var path: resolved ? Model.resolve(field, [primary.key, secondary.key]) : []
    readonly property bool writable: source.ready && !source.busy
    onQueryChanged: {
        section = "";
        localSearch = null;
        selectedPath = "";
    }
    onSectionChanged: selectedPath = ""

    function openField(path: string): void {
        if (!matches.some(entry => entry.opt.path === path))
            localSearch = "";
        selectedPath = path;
        results.positionViewAtIndex(selection, ListView.Contain);
    }

    component Choice: ComboBox {
        id: picker
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        implicitHeight: 36
        implicitWidth: 150
        leftPadding: 12
        rightPadding: 28
        contentItem: PageText { text: picker.displayText; color: Tokens.text }
        indicator: Glyph {
            kind: "down"; size: 18; ink: Tokens.muted
            x: picker.width - 22
            anchors.verticalCenter: parent.verticalCenter
        }
        background: Rectangle {
            radius: Tokens.radius
            color: picker.hovered ? Tokens.hover : Tokens.surface
            border.color: picker.visualFocus ? Tokens.accent : "transparent"
        }
        delegate: ItemDelegate {
            id: option
            required property string modelData
            required property int index
            width: picker.width - 8
            height: 36
            contentItem: PageText { text: option.modelData; color: Tokens.text }
            background: Rectangle {
                radius: Tokens.corner(Tokens.gap)
                color: option.index === picker.highlightedIndex ? Tokens.panelSelection : "transparent"
            }
        }
        popup: Popup {
            y: picker.height + 3
            width: picker.width
            implicitHeight: Math.min(244, rows.contentHeight + 8)
            padding: 4
            margins: 8
            contentItem: ListView {
                id: rows
                clip: true
                model: picker.delegateModel
                currentIndex: picker.highlightedIndex
                ScrollBar.vertical: ScrollBar {}
            }
            background: PopupSurface {}
        }
    }

    SettingsGroup {
        heading: Tr.t("common.searchConfigToml")
        icon: "settings"
        RowLayout {
            Field {
                id: search
                objectName: "umbrielAdvancedSearch"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                placeholderText: Tr.t("umbrielAdvanced.namePath")
                Accessible.name: placeholderText
                text: page.localSearch ?? page.query
                onTextEdited: page.localSearch = text
                onTextChanged: page.selectedPath = ""
                Keys.onDownPressed: if (page.selection + 1 < page.matches.length) page.selectedPath = page.matches[page.selection + 1].opt.path
                Keys.onUpPressed: if (page.selection > 0) page.selectedPath = page.matches[page.selection - 1].opt.path
            }
            ActionButton {
                visible: !!search.text
                text: Tr.t("common.clear")
                onClicked: { page.localSearch = ""; search.forceActiveFocus(); }
            }
        }
        RowLayout {
            Choice {
                objectName: "umbrielAdvancedSection"
                Accessible.name: Tr.t("umbrielAdvanced.section")
                model: [Tr.t("umbrielAdvanced.allSections")].concat(page.catalog.sections.map(s => Labels.title(s) + "  ·  " + s))
                currentIndex: page.catalog.sections.indexOf(page.section) + 1
                onActivated: index => page.section = page.catalog.sections[index - 1] ?? ""
            }
            PageText { text: page.matches.length + Tr.t("common.of") + page.catalog.fields.length }
        }
        PageText {
            visible: page.matches.length === 0
            text: page.catalog.fields.length ? Tr.t("umbrielAdvanced.noMatches") : Tr.t("umbrielAdvanced.emptySchema")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        ListView {
            id: results
            Layout.fillWidth: true
            spacing: 4
            readonly property int rowHeight: Math.max(48, 20 + Tokens.label + Tokens.caption)
            Layout.preferredHeight: Math.max(0, Math.min(4, count) * (rowHeight + spacing) - spacing)
            visible: count > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: page.matches
            currentIndex: page.selection
            highlightMoveDuration: 0
            ScrollBar.vertical: ScrollBar {}
            delegate: ActionButton {
                id: result
                required property var modelData
                required property int index
                width: results.width - 12
                height: results.rowHeight
                selected: index === page.selection
                text: modelData.name
                Accessible.name: text + " · " + modelData.opt.path
                onClicked: page.selectedPath = modelData.opt.path
                contentItem: ColumnLayout {
                    spacing: 2
                    PageText {
                        Layout.fillWidth: true
                        text: result.text
                        color: result.selected ? Tokens.accent : Tokens.text
                        font.weight: Font.DemiBold
                    }
                    PageText {
                        Layout.fillWidth: true
                        text: result.modelData.opt.path
                        font.family: Tokens.monoFont
                        font.pixelSize: Tokens.caption
                        elide: Text.ElideMiddle
                    }
                }
            }
        }
    }

    component NameSelector: ColumnLayout {
        id: selector
        required property var prefix
        required property string label
        readonly property string identity: JSON.stringify(prefix)
        readonly property var options: prefix.length ? Model.keys(page.source, prefix) : []
        property string chosen: ""
        property string requested: ""
        readonly property string key: chosen || requested || options[0] || ""
        onRequestedChanged: chosen = ""
        readonly property var address: prefix.concat([key])
        readonly property bool exists: !!key && page.source.has(address)
        property bool confirm: false
        visible: prefix.length > 0
        Layout.fillWidth: true
        onIdentityChanged: { chosen = ""; input.clear(); }
        onKeyChanged: confirm = false
        function choose(): void {
            if (!input.text.trim()) return;
            chosen = input.text.trim();
            input.clear();
        }
        RowLayout {
            PageText { text: selector.label; color: Tokens.text }
            Choice {
                Accessible.name: selector.label
                model: selector.options
                currentIndex: selector.options.indexOf(selector.key)
                displayText: currentIndex >= 0 ? currentText : selector.key ? selector.key + Tr.t("umbrielAdvanced.newNameDetail") : Tr.t("umbrielAdvanced.enterName")
                onActivated: index => selector.chosen = selector.options[index]
            }
            ActionButton {
                visible: selector.exists
                text: selector.confirm ? Tr.t("common.confirm") : Tr.t("common.delete")
                Accessible.name: text + " · " + selector.key + Tr.t("umbrielAdvanced.fromCurrentFile")
                onClicked: {
                    if (!selector.confirm) {
                        selector.confirm = true;
                        return;
                    }
                    page.source.reset(selector.address);
                    selector.chosen = "";
                    selector.confirm = false;
                }
            }
        }
        RowLayout {
            visible: !selector.confirm
            Field {
                id: input
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                placeholderText: Tr.t("umbrielAdvanced.newNameExistingKey")
                Accessible.name: selector.label + Tr.t("umbrielAdvanced.newNameSuffix")
                onAccepted: selector.choose()
            }
            ActionButton {
                enabled: !!input.text.trim()
                text: Tr.t("common.choose")
                onClicked: selector.choose()
            }
        }
        RowLayout {
            visible: selector.confirm
            PageText {
                Layout.fillWidth: true
                text: Tr.t("common.deleteNamedPrefix") + selector.key + Tr.t("umbrielAdvanced.removeLocalFields")
                wrapMode: Text.Wrap
                color: Tokens.warning
            }
            ActionButton { text: Tr.t("common.cancel"); onClicked: selector.confirm = false }
        }
        PageText {
            visible: !!selector.key && !selector.options.includes(selector.key)
            text: Tr.t("umbrielAdvanced.specifyValueAddRecording")
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
    }

    SettingsGroup {
        visible: !!page.field
        enabled: page.writable
        icon: "code"
        heading: page.field?.name ?? ""
        description: page.field?.trail ?? ""
        NameSelector {
            id: primary
            requested: page.addressed?.names[0] ?? ""
            prefix: page.names.length ? page.field.parts.slice(0, page.names[0]) : []
            label: ({"keybinds":Tr.t("umbrielAdvanced.keys"), "output":Tr.t("common.monitor"), "global_shortcuts":Tr.t("common.app"),
                     "environment":Tr.t("umbrielAdvanced.variable")})[page.sectionName] || Tr.t("common.name")
        }
        NameSelector {
            id: secondary
            requested: page.addressed?.names[1] ?? ""
            prefix: page.names.length > 1 && primary.key ? primary.address : []
            label: Tr.t("common.action")
        }
        ColumnLayout {
            id: records
            visible: !!page.group
            Layout.fillWidth: true
            readonly property var local: page.group ? page.source.local(page.array, []) : []
            readonly property var inherited: page.group ? page.source.inherited(page.array, []) : []
            readonly property var all: local.concat(inherited)
            readonly property bool included: index >= 0 && index >= local.length
            readonly property int index: Math.min(chosen < 0 ? (page.addressed?.row ?? 0) : chosen, all.length - 1)
            property int chosen: -1
            readonly property bool needsName: ["input.device", "workspace", "scratchpad"].includes(page.group)
            property bool byNumber: false
            property bool confirm: false
            readonly property string group: page.group
            onGroupChanged: { chosen = -1; byNumber = false; confirm = false; newName.clear(); }
            Connections {
                target: page
                function onAddressedChanged(): void { records.chosen = -1; }
            }
            onIndexChanged: confirm = false
            function add(row: var): void {
                const end = local.length;
                Model.saveRows(page.source, page.array, local.concat([row]));
                chosen = end;
                confirm = false;
                newName.clear();
            }
            function move(delta: int): void {
                const rows = local.slice();
                const next = index + delta;
                rows.splice(next, 0, rows.splice(index, 1)[0]);
                Model.saveRows(page.source, page.array, rows);
                chosen = next;
            }
            RowLayout {
                visible: records.index >= 0
                Choice {
                    objectName: "umbrielAdvancedRow"
                    Accessible.name: Tr.t("umbrielAdvanced.tableEntry")
                    model: records.local.map((r, i) => Tr.t("umbrielAdvanced.local") + Model.describeRow(r, i))
                           .concat(records.inherited.map((r, i) => Tr.t("common.files") + Model.describeRow(r, i)))
                    currentIndex: records.index
                    onActivated: index => records.chosen = index
                }
                ActionButton {
                    visible: !records.included && records.local.length > 1
                    text: "↑"
                    Accessible.name: Tr.t("umbrielAdvanced.recordingUp")
                    enabled: records.index > 0
                    onClicked: records.move(-1)
                }
                ActionButton {
                    visible: !records.included && records.local.length > 1
                    text: "↓"
                    Accessible.name: Tr.t("umbrielAdvanced.recordingDown")
                    enabled: records.index < records.local.length - 1
                    onClicked: records.move(1)
                }
                ActionButton {
                    visible: !records.included
                    text: records.confirm ? Tr.t("common.confirm") : Tr.t("common.delete")
                    Accessible.name: text + Tr.t("umbrielAdvanced.entireEntry")
                    onClicked: {
                        if (!records.confirm) {
                            records.confirm = true;
                            return;
                        }
                        const rows = records.local.slice();
                        rows.splice(records.index, 1);
                        records.chosen = Math.max(0, Math.min(records.index, rows.length - 1));
                        records.confirm = false;
                        Model.saveRows(page.source, page.array, rows);
                    }
                }
            }
            RowLayout {
                visible: records.confirm
                PageText { text: Tr.t("umbrielAdvanced.deleteRecording"); color: Tokens.warning; Layout.fillWidth: true; wrapMode: Text.Wrap }
                ActionButton { text: Tr.t("common.cancel"); onClicked: records.confirm = false }
            }
            PageText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: records.included ? Tr.t("umbrielAdvanced.recordingAvailable")
                    : Tr.t("umbrielAdvanced.currentFilePrefix") + records.local.length + Tr.t("umbrielAdvanced.files") + records.inherited.length + "."
            }
            RowLayout {
                ActionButton {
                    visible: page.group === "workspace"
                    text: records.byNumber ? Tr.t("umbrielAdvanced.byIndex") : Tr.t("umbrielAdvanced.byName")
                    onClicked: { records.byNumber = !records.byNumber; newName.clear(); }
                }
                Field {
                    id: newName
                    visible: records.needsName
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    placeholderText: records.byNumber ? Tr.t("umbrielAdvanced.value164") : Tr.t("umbrielAdvanced.nameRecording")
                    Accessible.name: placeholderText
                }
                ActionButton {
                    text: Tr.t("umbrielAdvanced.addRecording")
                    enabled: !records.needsName || (records.byNumber ? /^[1-9]\d?$/.test(newName.text) && Number(newName.text) <= 64 : !!newName.text.trim())
                    onClicked: records.add(!records.needsName ? {} : records.byNumber ? {index: Number(newName.text)} : {name: newName.text.trim()})
                }
                ActionButton {
                    visible: records.included
                    text: Tr.t("common.copy")
                    onClicked: records.add(JSON.parse(JSON.stringify(records.all[records.index])))
                }
            }
        }

        Repeater {
            model: page.resolved && (!page.group || records.index >= 0) ? [page.field] : []
            UmbrielAdvancedValue {
                required property var modelData
                source: page.source
                link: page.link
                field: modelData
                address: page.path
                row: records.all[records.index] ?? null
                rowIndex: records.index
                included: records.included
                onNavigate: path => page.openField(path)
            }
        }
    }
    readonly property string sectionName: field?.section ?? ""
}
