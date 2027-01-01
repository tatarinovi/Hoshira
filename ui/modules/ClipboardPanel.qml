pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "../design"
import "../services"

Item {
    id: panel
    required property ClipboardService clipboard
    property bool shown: false
    property real sideSpace: 0
    property bool previewLeft: false
    signal selected(real source)
    signal dismiss
    property int filter: 0
    readonly property var categories: [Tr.t("clipboardPanel.allEntries"), Tr.t("common.pinned"), Tr.t("common.text"), Tr.t("common.images"), Tr.t("clipboardPanel.files")]
    readonly property var matches: {
        const query = search.text.trim().toLowerCase();
        // Preserve the worker's copy order, including ties within one second.
        return clipboard.rows.filter(row => (filter === 0 || (filter === 1 && row.pinned) ||
            (filter === 2 && row.mime.startsWith("text/plain")) || (filter === 3 && row.mime.startsWith("image/")) ||
            (filter === 4 && row.mime === "text/uri-list")) && (row.preview + " " + row.mime).toLowerCase().includes(query));
    }
    property var copyToken: ({})
    function choose(index: int): void {
        const row = matches[index];
        if (row && !actions.visible)
            clipboard.copyEntry(row.id, copyToken);
    }
    function showActions(): void {
        if (actions.visible) actions.close();
        else actions.present(null, 0);
    }
    // The worker can prepend, remove or reorder entries between a key press and
    // Enter. A missing selection must not authorize copying its replacement.
    property var selectedId: null
    property bool selectionLost: false
    readonly property int selectedIndex: selectedId === null ? -1 : matches.findIndex(row => row.id === selectedId)
    function revealSelection(): void {
        if (!shown) return;
        list.currentIndex = selectedIndex;
        if (selectedIndex >= 0)
            list.positionViewAtIndex(selectedIndex, ListView.Contain);
    }
    function firstRow(): void {
        selectionQuery = search.text;
        selectionFilter = filter;
        selectionLost = false;
        selectedId = matches?.[0]?.id ?? null;
        if (!shown) return;
        list.cancelFlick();
        list.positionViewAtBeginning();
        Qt.callLater(revealSelection);
    }
    function moveSelection(step: int): void {
        if (!matches.length) return;
        const next = selectedIndex < 0 ? (step > 0 ? 0 : matches.length - 1)
            : Math.max(0, Math.min(matches.length - 1, selectedIndex + step));
        selectedId = matches[next].id;
        selectionLost = false;
        revealSelection();
    }
    property string selectionQuery: ""
    property int selectionFilter: 0
    function reset(): void {
        copyToken = {};
        actions.close();
        search.clear();
        filter = 0;
        panel.enlarged = "";
        firstRow();
        if (shown) Qt.callLater(() => {
            if (shown) (clipboard.ready ? search : begin).forceActiveFocus();
        });
    }
    onShownChanged: reset()
    Component.onCompleted: {
        clipboard.previewClients++;
        reset();
    }
    Component.onDestruction: if (clipboard) clipboard.previewClients--
    onMatchesChanged: {
        panel.enlarged = "";
        if (!shown) return;
        if (selectionQuery !== search.text || selectionFilter !== filter) {
            firstRow();
            return;
        }
        if (selectedId !== null && !matches.some(row => row.id === selectedId)) {
            selectionLost = true;
            selectedId = null;
        } else if (selectedId === null && !selectionLost) {
            selectedId = matches?.[0]?.id ?? null;
        }
        Qt.callLater(revealSelection);
    }
    Connections {
        target: panel.clipboard
        function onInspected(entryId, action) {
            if (actions.visible && actions.row?.id === entryId) actions.suggestion = action;
        }
        function onRowsChanged() {
            if (actions.row && !panel.clipboard.rows.some(r => r.id === actions.row.id)) actions.close();
        }
        function onReadyChanged(): void { panel.reset(); }
        function onCopied(source: real, owner: var): void {
            if (!panel.shown || (source && owner !== panel.copyToken)) return;
            panel.selected(source);
            panel.dismiss();
        }
    }
    component Label: Text {
        font.family: Tokens.uiFont
        font.pixelSize: Tokens.body
        color: Tokens.text
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    ColumnLayout {
        visible: !panel.clipboard.ready
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 24)
        spacing: 12
        Glyph { Layout.alignment: Qt.AlignHCenter; kind: "clipboard"; size: 36; ink: Tokens.accent }
        Label {
            text: panel.clipboard.wanted ? Tr.t("clipboardPanel.connection") : Tr.t("clipboardPanel.hoshiraUntil50Recording")
            horizontalAlignment: Text.AlignHCenter
        }
        Label {
            visible: !panel.clipboard.wanted
            text: Tr.t("clipboardPanel.passwordWarning")
            color: Tokens.muted
            horizontalAlignment: Text.AlignHCenter
        }
        Label {
            visible: !!text
            text: panel.clipboard.issue
            color: Tokens.warning
            horizontalAlignment: Text.AlignHCenter
        }
        ActionButton {
            id: begin
            text: panel.clipboard.wanted ? Tr.t("common.disable") : Tr.t("clipboardPanel.enableHistory")
            selected: true
            Layout.alignment: Qt.AlignHCenter
            enabled: !!panel.clipboard.executable
            onClicked: panel.clipboard.enableHistory(!panel.clipboard.wanted)
        }
    }
    ColumnLayout {
        visible: panel.clipboard.ready
        anchors.fill: parent
        spacing: 6
        Field {
            id: search
            objectName: "historySearch"
            Layout.fillWidth: true
            leftPadding: 36
            placeholderText: panel.filter ? panel.categories[panel.filter] : Tr.t("common.search")
            Accessible.name: placeholderText
            maximumLength: 240
            Glyph {
                anchors { left: parent.left; leftMargin: 11; verticalCenter: parent.verticalCenter }
                kind: "search"
                size: 17
                ink: Tokens.muted
            }
            onAccepted: panel.choose(panel.selectedIndex)
            Keys.onDownPressed: panel.moveSelection(1)
            Keys.onUpPressed: panel.moveSelection(-1)
            Keys.onEscapePressed: event => {
                if (text) clear();
                else if (panel.filter) panel.filter = 0;
                else event.accepted = false;
            }
            Keys.onMenuPressed: if (panel.selectedIndex >= 0) actions.present(panel.matches[panel.selectedIndex], 44)
        }
        Label {
            visible: !!text
            color: Tokens.accent
            font.pixelSize: Tokens.label
            text: panel.clipboard.issue || (panel.clipboard.paused ? Tr.t("clipboardPanel.history") : "")
        }
        ListView {
            id: list
            objectName: "historyList"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: panel.matches
            cacheBuffer: 0
            highlightMoveDuration: Tokens.clipboardFade
            Controls.ScrollBar.vertical: Controls.ScrollBar {}
            delegate: Item {
                id: entry
                required property var modelData
                required property int index
                readonly property bool image: modelData.mime.startsWith("image/")
                readonly property bool pinned: modelData.pinned
                readonly property bool active: ListView.isCurrentItem
                property string picture: ""
                width: list.width - 8
                height: row.height
                Component.onCompleted: if (image) panel.clipboard.send({op:"preview", id:modelData.id})
                Connections {
                    target: entry.image ? panel.clipboard : null
                    function onPreview(entryId: int, source: string): void {
                        if (entryId === entry.modelData.id) entry.picture = source;
                    }
                }
                HoverFill {
                    id: row
                    width: entry.width
                    height: 42 + Tokens.delta
                    targetColor: over.hovered ? Tokens.hover : entry.active && Tokens.expressive ? Tokens.primaryContainer : entry.active ? Qt.alpha(Tokens.accent, 0.1) : "transparent"
                    radius: Tokens.radius
                    Accessible.role: Accessible.Button
                    Accessible.name: Tr.t("clipboardPanel.copyPrefix") + caption.text
                    Accessible.onPressAction: panel.choose(entry.index)
                    HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: if (!more.hovered && !actions.visible) panel.choose(entry.index) }
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: actions.present(entry.modelData, row.mapToItem(panel, 0, row.height).y)
                    }
                    readonly property bool inspecting: entry.image && over.hovered && panel.shown &&
                        !actions.visible && !list.moving && thumb.status === Image.Ready
                    onInspectingChanged: {
                        if (inspecting) hoverDelay.restart();
                        else {
                            hoverDelay.stop();
                            if (panel.enlarged === entry.picture) panel.enlarged = "";
                        }
                    }
                    Timer {
                        id: hoverDelay
                        interval: 1000
                        onTriggered: if (row.inspecting) {
                            panel.previewCenter = row.mapToItem(panel, 0, row.height / 2).y;
                            panel.enlarged = entry.picture;
                        }
                    }
                    RowLayout {
                        anchors { fill: parent; leftMargin: 9; rightMargin: 9 }
                        spacing: 10
                        Item {
                            Layout.preferredWidth: 31
                            Layout.preferredHeight: 30
                            Glyph {
                                anchors.centerIn: parent
                                visible: thumb.status !== Image.Ready
                                kind: entry.image ? "wallpaper" : entry.modelData.mime === "text/uri-list" ? "folder" : "file"
                                ink: Tokens.accent
                                size: 19
                            }
                            Image {
                                id: thumb
                                anchors.fill: parent
                                source: entry.picture
                                sourceSize: Qt.size(76, 76)
                                cache: false
                                asynchronous: true
                                fillMode: Image.PreserveAspectFit
                            }
                        }
                        Label {
                            id: caption
                            text: entry.image ? entry.modelData.mime.slice(6).toUpperCase() + " · " + Math.ceil(entry.modelData.bytes / 1024) + Tr.t("clipboardPanel.kib") : entry.modelData.preview.replace(/\s+/g," ").trim()
                            maximumLineCount: 1
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            Layout.minimumWidth: 0
                        }
                        Glyph {
                            visible: entry.pinned
                            kind: "pin"
                            ink: Tokens.accent
                            size: 15
                            Accessible.name: Tr.t("common.pinnedState")
                        }
                        Label {
                            Layout.fillWidth: false
                            visible: !over.hovered
                            text: Qt.formatDateTime(new Date(entry.modelData.time * 1000), "HH:mm")
                            font.family: Tokens.numberFont
                            font.pixelSize: Tokens.label
                            color: Tokens.muted
                        }
                        ActionButton {
                            id: more
                            visible: over.hovered
                            leadingGlyph: "more"
                            Accessible.name: Tr.t("clipboardPanel.actions")
                            implicitHeight: 30
                            onClicked: actions.present(entry.modelData, row.mapToItem(panel,0,row.height).y)
                        }
                    }
                }
            }
            Label {
                anchors.centerIn: parent
                width: parent.width - 20
                horizontalAlignment: Text.AlignHCenter
                visible: list.count === 0
                text: panel.clipboard.rows.length ? Tr.t("common.matchesNo") : Tr.t("clipboardPanel.textFileImage")
                color: Tokens.muted
            }
        }
    }
    property string enlarged: ""
    property real previewCenter: 0
    PopupSurface {
        id: preview
        readonly property bool beside: panel.sideSpace >= 180
        width: Math.min(480, beside ? panel.sideSpace : panel.width)
        height: Math.max(50, Math.min(panel.height, large.paintedHeight + 20))
        x: !beside ? 0 : panel.previewLeft ? -width - 32 : panel.width + 32
        y: Math.min(panel.height-height, Math.max(0, panel.previewCenter-height/2))
        visible: panel.shown && !!panel.enlarged && large.status === Image.Ready
        onVisibleChanged: if (visible) reveal.restart()
        NumberAnimation { id: reveal; target: preview; property: "opacity"; from: 0; to: 1; duration: Tokens.clipboardFade }
        Image {
            id: large
            objectName: "clipboardImagePreview"
            x: 10
            width: parent.width - 20
            height: Math.max(1,panel.height - 20)
            anchors.verticalCenter: parent.verticalCenter
            fillMode: Image.PreserveAspectFit
            sourceSize: Qt.size(Math.max(1,width*2),height*2)
            asynchronous: true
            cache: false
            source: panel.enlarged
        }
    }
    Controls.Popup {
        id: actions
        objectName: "clipboardActions"
        property var row: null
        property string confirm: ""
        property var suggestion: null
        property real anchorY: 0
        x: panel.width - width
        y: Math.max(0, Math.min(anchorY, panel.height - height))
        function present(item: var, top: real): void {
            row = item;
            confirm = "";
            suggestion = null;
            anchorY = top;
            open();
            if (item && !item.mime.startsWith("image/"))
                panel.clipboard.send({op:"inspect", id:item.id});
        }
        focus: true
        width: Math.min(suggestion ? 338 : 226, panel.width)
        padding: 8
        background: PopupSurface {}
        onClosed: {
            row = null;
            suggestion = null;
            if (panel.shown) search.forceActiveFocus();
        }
        contentItem: ColumnLayout {
            spacing: 3
            Repeater {
                model: actions.row || actions.confirm ? [] : panel.categories
                ActionButton {
                    required property int index
                    required property string modelData
                    Layout.fillWidth: true
                    text: modelData
                    selected: panel.filter === index
                    onClicked: { panel.filter = index; actions.close(); }
                }
            }
            ActionButton {
                Layout.fillWidth: true
                visible: !actions.row && !actions.confirm
                leadingGlyph: panel.clipboard.paused ? "play" : "pause"
                text: panel.clipboard.paused ? Tr.t("clipboardPanel.resume") : Tr.t("common.pause")
                onClicked: {
                    panel.clipboard.send({op:"pause", value:!panel.clipboard.paused});
                    actions.close();
                }
            }
            Controls.ScrollView {
                visible: !!actions.suggestion
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(Math.max(36, previewText.contentHeight + 16), Math.max(40, panel.height-188))
                clip: true
                Controls.TextArea {
                    id: previewText
                    objectName: "actionPreview"
                    readOnly: true
                    textFormat: TextEdit.PlainText
                    text: actions.suggestion?.value ?? ""
                    wrapMode: TextEdit.Wrap
                    color: Tokens.text
                    font.family: Tokens.uiFont
                    font.pixelSize: Tokens.caption
                    padding: 8
                    background: Rectangle { color: Tokens.surface; radius: Tokens.radius }
                }
            }
            ActionButton {
                objectName: "applyClipboardAction"
                Layout.fillWidth: true
                visible: !!actions.suggestion
                selected: true
                text: ({rgb:Tr.t("clipboardPanel.copyRgb"), hex:Tr.t("clipboardPanel.copyHex"), json:Tr.t("clipboardPanel.copyIndented"),
                    clean:Tr.t("clipboardPanel.copyWithout"), folder:Tr.t("common.openFolder")})[actions.suggestion?.kind] ?? ""
                leadingGlyph: actions.suggestion?.kind === "folder" ? "folder" : "clipboard"
                onClicked: {
                    if (!actions.suggestion || !actions.row) return;
                    if (actions.suggestion.kind === "folder") {
                        const path = actions.suggestion.value;
                        const local = "file://" + path.split("/").map(segment => encodeURIComponent(segment)).join("/");
                        if (Qt.openUrlExternally(local.endsWith("/") ? local : local + "/")) panel.dismiss();
                        else panel.clipboard.issue = Tr.t("clipboardPanel.failedOpenFolder");
                    } else panel.clipboard.send({op:"transform", id:actions.row.id});
                    actions.close();
                }
            }
            ActionButton {
                Layout.fillWidth: true
                visible: !!actions.row && !actions.confirm
                text: actions.row?.pinned ? Tr.t("common.unpin") : Tr.t("common.pin")
                leadingGlyph: "pin"
                onClicked: {
                    panel.clipboard.send({op:"pin", id:actions.row.id});
                    actions.close();
                }
            }
            ActionButton {
                Layout.fillWidth: true
                visible: !actions.confirm
                enabled: !!panel.clipboard.rows.length
                text: actions.row ? Tr.t("common.delete") : Tr.t("common.clearHistory")
                leadingGlyph: "trash"
                onClicked: {
                    if (!actions.row) actions.confirm = "clear";
                    else {
                        panel.clipboard.send({op:"remove", id:actions.row.id});
                        actions.close();
                    }
                }
            }
            ActionButton {
                Layout.fillWidth: true
                visible: !actions.row && !actions.confirm
                text: Tr.t("clipboardPanel.disableHistory")
                onClicked: actions.confirm = "stop"
            }
            Label {
                visible: !!actions.confirm
                text: actions.confirm === "stop" ? Tr.t("common.confirmDisableClipboard") : Tr.t("clipboardPanel.deleteRecording")
            }
            ActionButton {
                Layout.fillWidth: true
                visible: !!actions.confirm
                text: Tr.t("common.cancel")
                onClicked: actions.close()
            }
            ActionButton {
                Layout.fillWidth: true
                visible: !!actions.confirm
                selected: true
                text: actions.confirm === "stop" ? Tr.t("common.disableAndDelete") : Tr.t("clipboardPanel.delete")
                onClicked: {
                    if (actions.confirm === "stop") panel.clipboard.enableHistory(false);
                    else panel.clipboard.send({op:"clear"});
                    actions.close();
                }
            }
        }
    }
}
