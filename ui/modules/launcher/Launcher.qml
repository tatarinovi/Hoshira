pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import Quickshell
import "../../settings/Navigation.js" as Nav
import "../../services/LauncherTools.js" as Tools
import "../../design"
import ".." as Panels
import "../../services"
import "../../services/ShortcutInfo.js" as Info

FocusScope {
    id: launcher
    readonly property bool recentEmpty: mode.visible && service.recentOnly && !service.pending && !results.length
    implicitHeight: Tokens.islandHeight + 10 + (recentEmpty ? Math.max(72, empty.implicitHeight + 12)
        : 54 * Math.max(1, Math.min(6, results.length)))
    function switchMode(): void {
        service.recentOnly = !service.recentOnly;
        query.forceActiveFocus();
    }
    required property var service
    required property bool atTop
    property bool shortcuts: false
    readonly property var bindings: keys.item
    property string previousQuery: ""
    readonly property string prefix: !shortcuts && /^[/:=]/.test(query.text) ? query.text[0] : ""
    readonly property string terms: query.text.slice(1)
    readonly property var calculation: prefix === "=" ? Tools.calculate(terms) : null
    readonly property var results: {
        if (shortcuts) return Info.matches(bindings?.value ?? [], query.text, bindings?.modifier);
        if (prefix === "=") return calculation?.copy ? [calculation] : [];
        if (prefix === ":") return Tools.emoji(terms);
        if (prefix === "/") {
            return Nav.find(terms, service.link.biriDetected, service.link.umbriel).map(target => {
                const page = Nav.pageInfo(target[0], service.link.umbriel);
                return {target, title: target[1] || page[0], detail: target[1] ? page[0] : page[1] || Tr.t("common.settings"), glyph: page[2]};
            });
        }
        return service.results;
    }
    onPrefixChanged: if (prefix === "/" && !service.link.umbriel) service.link.detectBiri()
    Loader {
        id: keys
        active: launcher.shortcuts && !launcher.service.link.umbriel
        sourceComponent: PresetFile {
            executable: launcher.service.link.executable
            section: "shortcuts"
        }
    }
    function toggleShortcuts(): void {
        if (service.link.umbriel) return;
        if (!shortcuts) {
            previousQuery = query.text;
            shortcuts = true;
            query.text = "";
        } else {
            query.text = previousQuery;
            shortcuts = false;
        }
        query.forceActiveFocus();
    }
    function choose(result: var): void {
        if (!result) return;
        if (result.copy) {
            Quickshell.clipboardText = result.copy;
        } else if (result.target) {
            const target = result.target;
            service.link.openSettingField(target[0], target[1], target[3] ?? -1);
        } else if (result.key) {
            service.link.openShortcutSettings(result.key);
        } else {
            service.launch(result);
            return;
        }
        service.close();
    }
    onResultsChanged: {
        list.currentIndex = results.length ? 0 : -1;
        list.positionViewAtBeginning();
    }
    function move(delta: int): void {
        if (results.length)
            list.currentIndex = (list.currentIndex + delta + results.length) % results.length;
    }
    function accept(): void {
        choose(results[list.currentIndex]);
    }
    Item {
        id: field
        height: Tokens.islandHeight
        width: parent.width
        y: launcher.atTop ? 0 : parent.height - height
        Glyph {
            kind: "search"
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            ink: Tokens.accent
            width: 20
            height: 20
        }
        TextField {
            font.family: Tokens.uiFont
            id: query
            x: 48
            width: Math.max(1, shortcutsButton.x - x - 6)
            height: parent.height
            focus: true
            maximumLength: 256
            objectName: "launcherQuery"
            onTextChanged: if (!launcher.shortcuts && !/^[/:=]/.test(text)) launcher.service.query = text
            Keys.onPressed: event => {
                if (event.key === Qt.Key_F1 && !launcher.service.link.umbriel) {
                    launcher.toggleShortcuts();
                    event.accepted = true;
                } else if (mode.visible && event.key === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier)) {
                    launcher.switchMode();
                    event.accepted = true;
                }
            }
            placeholderText: launcher.shortcuts ? Tr.t("launcher.shortcutAction")
                : width >= 400 ? Tr.t("launcher.appsSettings") : Tr.t("common.findApp")
            placeholderTextColor: Tokens.muted
            color: Tokens.text
            font.pixelSize: 16
            background: null
            Keys.onDownPressed: launcher.move(1)
            Keys.onUpPressed: launcher.move(-1)
            onAccepted: launcher.accept()
        }
        AbstractButton {
            id: shortcutsButton
            objectName: "shortcutMode"
            visible: !launcher.service.link.umbriel
            width: visible ? 32 : 0
            height: Tokens.expressive ? 32 : 28
            x: mode.x - width - 4
            anchors.verticalCenter: parent.verticalCenter
            focusPolicy: Qt.NoFocus
            Accessible.name: launcher.shortcuts ? Tr.t("launcher.returnApps") : Tr.t("launcher.showShortcuts")
            Hint { showing: shortcutsButton.hovered; text: shortcutsButton.Accessible.name + " · F1" }
            onClicked: launcher.toggleShortcuts()
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            background: Panels.PanelState {
                control: shortcutsButton
                active: launcher.shortcuts
                classicColor: shortcutsButton.hovered ? Tokens.hover : launcher.shortcuts ? Tokens.selected : "transparent"
            }
            contentItem: Item {
                Glyph { anchors.centerIn: parent; kind: launcher.shortcuts ? "back" : "keyboard"; ink: Tokens.accent }
            }
        }
        ActionButton {
            id: mode
            objectName: "launcherMode"
            visible: !launcher.shortcuts && !launcher.prefix && launcher.service.link.ready
            width: visible ? (parent.width < 350 ? 32 : implicitWidth) : 0
            x: parent.width - width - 46
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            text: Tr.t("common.recent")
            selected: launcher.service.recentOnly
            Accessible.role: Accessible.CheckBox
            Accessible.name: Tr.t("launcher.onlyRecentApps")
            Accessible.description: (selected ? Tr.t("launcher.search") : Tr.t("launcher.showRecentApps")) + " · Ctrl+Tab"
            onClicked: launcher.switchMode()
            Keys.onReturnPressed: click()
            Keys.onEnterPressed: click()
            Hint { showing: mode.hovered || mode.visualFocus; text: mode.Accessible.description }
            contentItem: Item {
                implicitWidth: modeLabel.implicitWidth + 23
                Glyph {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    kind: mode.selected ? "check" : "history"
                    size: 15
                    ink: mode.selected ? Tokens.text : Tokens.muted
                }
                Text {
                    id: modeLabel
                    visible: mode.width > 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: mode.text
                    font.family: Tokens.uiFont
                    color: Tokens.text
                    font.pixelSize: Tokens.caption
                }
            }
        }
        AbstractButton {
            HoverHandler { enabled: parent.enabled; cursorShape: Qt.PointingHandCursor }
            width: 48
            height: parent.height
            anchors.right: parent.right
            focusPolicy: Qt.NoFocus
            Accessible.name: Tr.t("common.close")
            onClicked: launcher.service.close()
            contentItem: Item {
                Glyph { anchors.centerIn: parent; kind: "close"; ink: Tokens.muted }
            }
        }
    }
    ListView {
        id: list
        x: 10
        width: parent.width - 20
        y: launcher.atTop ? field.height : 10
        height: parent.height - field.height - 10
        clip: true
        model: launcher.results
        populate: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Tokens.launcherFade; easing.type: Easing.OutCubic }
        }
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: empty
            anchors.centerIn: parent
            width: parent.width - 12
            spacing: 6
            visible: !list.count && (launcher.shortcuts || !!launcher.prefix || !launcher.service.pending)
            Text {
                width: parent.width
                color: Tokens.muted
                font.family: Tokens.uiFont
                font.pixelSize: Tokens.label
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: launcher.shortcuts ? (launcher.bindings?.busy ? Tr.t("launcher.shortcuts") : launcher.bindings?.issue || Tr.t("launcher.shortcutsFound"))
                    : launcher.prefix === "=" ? launcher.calculation?.error ?? ""
                    : launcher.prefix === "/" ? Tr.t("launcher.settingsFound")
                    : launcher.prefix === ":" ? Tr.t("launcher.found")
                    : launcher.recentEmpty ? (query.text.trim() ? Tr.t("launcher.recentMatchesNo") : Tr.t("launcher.recentNo"))
                    : Tr.t("launcher.appsFound")
            }
            ActionButton {
                objectName: "launcherAll"
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, implicitWidth)
                visible: launcher.recentEmpty
                text: query.text.trim() ? Tr.t("launcher.search") : Tr.t("launcher.showApps")
                onClicked: launcher.switchMode()
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
            }
        }
        delegate: AbstractButton {
            id: row
            HoverHandler { enabled: row.enabled; cursorShape: Qt.PointingHandCursor }
            required property var modelData
            required property int index
            width: list.width
            height: 54
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            objectName: "launcherResult" + index
            readonly property bool bindingRow: !!modelData.key
            readonly property string label: bindingRow ? Info.title(modelData.action) : modelData.title ?? modelData.entry.name
            Accessible.name: bindingRow ? Tr.t("common.edit") + modelData.key + " · " + label : label
            onClicked: launcher.choose(modelData)
            readonly property bool chosen: Tokens.expressive && ListView.isCurrentItem
            Accessible.selected: ListView.isCurrentItem
            background: Panels.PanelState {
                control: row
                active: row.chosen
                restingRadius: row.chosen ? 24 : 12
                container: Tokens.secondaryContainer
                ink: active ? Tokens.secondaryContainerInk : Tokens.text
                classicColor: row.ListView.isCurrentItem ? Tokens.selected : row.hovered ? Tokens.hover : "transparent"
                Rectangle {
                    width: 2
                    height: 18
                    anchors.verticalCenter: parent.verticalCenter
                    color: Tokens.accent
                    visible: !Tokens.expressive && row.ListView.isCurrentItem
                }
            }
            contentItem: Item {
                Image {
                    id: icon
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    sourceSize: Qt.size(28, 28)
                    width: 28
                    height: 28
                    source: row.modelData.icon ?? ""
                }
                Text {
                    font.family: Tokens.uiFont
                    visible: !row.bindingRow && !row.modelData.glyph && icon.status !== Image.Ready
                    anchors.centerIn: icon
                    text: row.modelData.symbol ?? row.label.slice(0, 1)
                    font.pixelSize: 18
                    color: Tokens.accent
                }
                Glyph {
                    anchors.centerIn: icon
                    visible: row.bindingRow || !!row.modelData.glyph
                    kind: row.modelData.glyph ?? "keyboard"
                    ink: Tokens.accent
                }
                Text {
                    id: chord
                    anchors.right: parent.right
                    anchors.rightMargin: 42
                    anchors.verticalCenter: parent.verticalCenter
                    width: row.bindingRow ? Math.min(implicitWidth, parent.width * 0.42) : 0
                    elide: Text.ElideMiddle
                    font.family: Tokens.uiFont
                    font.pixelSize: Tokens.body
                    font.weight: Font.DemiBold
                    textFormat: Text.PlainText
                    color: Tokens.accent
                    text: row.bindingRow ? Info.chord(row.modelData.key, launcher.bindings?.modifier) : ""
                }
                Column {
                    x: 52
                    width: parent.width - 98 - chord.width
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        font.family: Tokens.headingFont
                        font.weight: row.chosen ? Font.DemiBold : Font.Medium
                        width: parent.width
                        text: row.label
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: row.chosen ? Tokens.secondaryContainerInk : Tokens.text
                        font.pixelSize: Tokens.body
                    }
                    Text {
                        font.family: Tokens.uiFont
                        width: parent.width
                        text: row.bindingRow ? row.modelData.action : row.modelData.detail || row.modelData.entry.genericName || row.modelData.entry.comment || row.modelData.entry.id
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: row.chosen ? Tokens.secondaryContainerInk : Tokens.muted
                        font.pixelSize: Tokens.caption
                    }
                }
                Glyph {
                    kind: row.bindingRow ? "edit" : row.modelData.copy ? "clipboard" : "enter"
                    ink: Tokens.accent
                    visible: row.bindingRow || row.ListView.isCurrentItem
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                }
            }
        }
    }
}
