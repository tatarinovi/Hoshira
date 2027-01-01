pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design"
import "../services"

FocusScope {
    id: start
    required property LauncherService launcher
    signal dismiss()
    signal settingsRequested()
    signal accountRequested()
    signal powerRequested()
    implicitWidth: 484 + 16 * Math.max(0, Tokens.delta)
    implicitHeight: 368 + 6 * Math.max(0, Tokens.delta)

    readonly property var categories: [
        ["pin", Tr.t("lineStart.favorites"), "favorites"],
        ["history", Tr.t("common.recent"), "recent"],
        ["panels", Tr.t("common.all"), "all"],
        ["browser", Tr.t("lineStart.internet"), "Network"],
        ["code", Tr.t("lineStart.development"), "Development"],
        ["game", Tr.t("common.games"), "Game"]
    ]
    property string category: "all"
    property bool prepared: false
    property var recent: []
    readonly property var favorites: launcher.link.preferences.line_favorites ?? []
    readonly property var catalogue: !prepared || !visible ? [] : launcher.activated ? launcher.apps : launcher.listApps()
    readonly property bool searching: !!search.text.trim()
    readonly property var results: {
        const apps = catalogue;
        if (searching) {
            const words = search.text.trim().toLowerCase().split(/\s+/);
            const matches = apps.filter(a => words.every(w => a.terms.includes(w)));
            return matches.sort((a,b) => Number(b.name.startsWith(words[0])) - Number(a.name.startsWith(words[0])));
        }
        if (category === "all") return apps;
        if (category === "favorites" || category === "recent") {
            const ids = category === "favorites" ? favorites : recent;
            const byId = new Map(apps.map(app => [app.entry.id, app]));
            return Array.from(new Set(ids)).map(id => byId.get(id)).filter(Boolean);
        }
        return apps.filter(app => app.entry.categories.includes(category));
    }
    onResultsChanged: {
        grid.currentIndex = results.length ? 0 : -1;
        grid.positionViewAtBeginning();
    }
    function prepare(): void {
        prepared = true;
        search.clear();
        category = favorites.some(id => catalogue.some(a => a.entry.id === id)) ? "favorites" : "all";
        search.forceActiveFocus();
    }
    onVisibleChanged: if (!visible) {
        prepared = false;
        recent = [];
    }
    readonly property bool readingHistory: prepared && visible && category === "recent"
        && !searching && launcher.link.ready
    function requestHistory(): void {
        if (readingHistory) launcher.link.send({v:1, op:"history"});
    }
    onReadingHistoryChanged: requestHistory()
    Connections {
        target: start.launcher.link
        enabled: start.readingHistory
        function onUsageChanged() { start.requestHistory(); }
        function onHistoryReceived(history: var) { start.recent = history.recent ?? []; }
    }
    function launch(app: var): void {
        if (!app?.entry || launcher.pending) return;
        launcher.launch(app);
        dismiss();
    }
    function togglePin(id: string): void {
        if (!id || !launcher.link.ready) return;
        const ids = favorites.includes(id) ? favorites.filter(x => x !== id) : favorites.concat([id]);
        if (ids.length <= 64) launcher.link.setOption("line_favorites", ids);
    }
    function choose(key: string): void {
        category = key;
        search.clear();
        search.forceActiveFocus();
    }
    Keys.onEscapePressed: event => {
        if (search.text) search.clear();
        else dismiss();
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F && event.modifiers === Qt.ControlModifier) {
            search.forceActiveFocus();
            search.selectAll();
            event.accepted = true;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 12
        Field {
            id: search
            objectName: "lineStartSearch"
            Layout.fillWidth: true
            Layout.minimumHeight: 42
            leftPadding: 44
            rightPadding: 34
            placeholderText: Tr.t("lineStart.search")
            Accessible.name: placeholderText
            Glyph { x: 14; anchors.verticalCenter: parent.verticalCenter; kind: "search"; ink: Tokens.muted }
            Glyph { x: parent.width - 29; anchors.verticalCenter: parent.verticalCenter; kind: "enter"; ink: Tokens.muted; size: 16 }
            onAccepted: start.launch(start.results[0])
            Keys.onDownPressed: {
                if (grid.count) {
                    grid.currentIndex = 0;
                    grid.forceActiveFocus(Qt.TabFocusReason);
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12
            Rectangle {
                Layout.preferredWidth: Math.min(start.width * .36, 150 + Tokens.delta * 6)
                Layout.fillHeight: true
                color: Tokens.expressive ? Tokens.surfaceLow : Qt.alpha(Tokens.text, .05)
                radius: Tokens.corner(18)
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 2
                    Repeater {
                        model: start.categories
                        delegate: AbstractButton {
                            id: choice
                            required property var modelData
                            objectName: "lineStart_" + modelData[2]
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            hoverEnabled: true
                            focusPolicy: Qt.StrongFocus
                            Accessible.name: modelData[1]
                            Accessible.selected: active
                            readonly property bool active: !start.searching && start.category === modelData[2]
                            readonly property color ink: active ? (Tokens.expressive ? Tokens.primaryContainerInk : Tokens.fgAccent) : Tokens.text
                            background: PanelState {
                                control: choice
                                active: choice.active
                                classicFocus: 1
                                classicColor: active ? Tokens.panelSelection : choice.hovered ? Tokens.hover : "transparent"
                            }
                            contentItem: RowLayout {
                                spacing: 8
                                Glyph { Layout.leftMargin: 12; kind: choice.modelData[0]; ink: choice.ink; size: 17 }
                                Text {
                                    Layout.fillWidth: true
                                    font.family: Tokens.uiFont
                                    font.pixelSize: Tokens.label
                                    color: choice.ink
                                    text: choice.modelData[1]
                                    elide: Text.ElideRight
                                }
                            }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            onClicked: start.choose(modelData[2])
                            Keys.onReturnPressed: click()
                            Keys.onEnterPressed: click()
                        }
                    }
                }
            }
            GridView {
                id: grid
                objectName: "lineStartGrid"
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: start.results
                boundsBehavior: Flickable.StopAtBounds
                readonly property int columns: Math.max(1, Math.min(3, Math.floor(width / 86)))
                cellWidth: width / columns
                cellHeight: height / 2
                activeFocusOnTab: true
                Keys.onReturnPressed: start.launch(start.results[currentIndex])
                Keys.onEnterPressed: start.launch(start.results[currentIndex])
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Up && grid.currentIndex < columns) {
                        search.forceActiveFocus();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && event.modifiers === Qt.ShiftModifier)) {
                        start.togglePin(start.results[grid.currentIndex]?.entry?.id ?? "");
                        event.accepted = true;
                    }
                }
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 24
                    visible: !grid.count
                    horizontalAlignment: Text.AlignHCenter
                    color: Tokens.muted
                    font.family: Tokens.uiFont
                    font.pixelSize: Tokens.body
                    wrapMode: Text.Wrap
                    text: !start.searching && start.category === "recent" ? Tr.t("launcher.recentNo")
                        : !start.searching && start.category === "favorites" ? Tr.t("lineStart.noFavorites")
                        : Tr.t("launcher.appsFound")
                }
                delegate: AbstractButton {
                    id: tile
                    required property var modelData
                    required property int index
                    width: grid.cellWidth
                    height: grid.cellHeight
                    objectName: "lineApp_" + modelData.entry.id
                    readonly property bool pinned: start.favorites.includes(modelData.entry.id)
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    Accessible.name: modelData.entry.name
                    onClicked: start.launch(modelData)
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: start.togglePin(tile.modelData.entry.id)
                    }
                    background: PanelState {
                        control: tile
                        anchors.fill: parent
                        anchors.margins: 5
                        restingRadius: 20
                        active: grid.activeFocus && tile.GridView.isCurrentItem
                        base: Tokens.surfaceHigh
                        classicColor: active ? Tokens.panelSelection : tile.hovered ? Tokens.hover : Qt.alpha(Tokens.text, .055)
                        border.width: active ? 2 : 0
                        border.color: Tokens.focusRing
                    }
                    contentItem: Column {
                        topPadding: Math.max(0, (height - icon.height - 10 - title.height) / 2)
                        spacing: 10
                        Item {
                            id: icon
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(42, tile.height * .4)
                            height: width
                            Image {
                                id: image
                                anchors.fill: parent
                                source: tile.modelData.icon
                                sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }
                            TaskGlyph {
                                anchors.centerIn: parent
                                visible: image.status !== Image.Ready
                                    && tile.y < grid.contentY + grid.height && tile.y + tile.height > grid.contentY
                                appId: tile.modelData.entry.id
                                categories: tile.modelData.entry.categories
                                size: 32
                            }
                        }
                        Text {
                            id: title
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 22
                            horizontalAlignment: Text.AlignHCenter
                            font.family: Tokens.uiFont
                            font.pixelSize: Tokens.label
                            text: tile.modelData.entry.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: Tokens.text
                        }
                    }
                    Glyph {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 13
                        visible: tile.pinned
                        kind: "pin"
                        size: 14
                        ink: Tokens.accent
                    }
                    Hint {
                        showing: tile.hovered
                        text: tile.modelData.entry.name + " · " + (tile.pinned ? Tr.t("common.unpin") : Tr.t("common.pin")) + " (Shift+F10)"
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            ActionButton {
                Layout.maximumWidth: start.width - 142
                text: start.launcher.link.account.username || Tr.t("common.account")
                leadingGlyph: "account"
                onClicked: start.accountRequested()
            }
            Item { Layout.fillWidth: true }
            component FooterButton: AbstractButton {
                id: footer
                padding: 7
                required property string glyph
                hoverEnabled: true
                focusPolicy: Qt.StrongFocus
                implicitWidth: 36
                implicitHeight: 36
                Accessible.name: text
                background: PanelState { control: footer; classicFocus: 1; classicColor: footer.hovered ? Tokens.hover : "transparent" }
                contentItem: Glyph { kind: footer.glyph; ink: footer.glyph === "power" ? Tokens.warning : Tokens.text }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Hint { showing: footer.hovered; text: footer.text }
                Keys.onReturnPressed: click()
                Keys.onEnterPressed: click()
            }
            FooterButton { glyph: "settings"; text: Tr.t("common.settings"); onClicked: start.settingsRequested() }
            FooterButton { glyph: "lock"; text: Tr.t("controlCenter.lock"); onClicked: { start.launcher.link.lockRequested(); start.dismiss(); } }
            FooterButton { glyph: "power"; text: Tr.t("controlCenter.power"); onClicked: start.powerRequested() }
        }
    }
}
