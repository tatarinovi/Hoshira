pragma ComponentBehavior: Bound
import "../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Io
import "../design"
import "../services"
import "Navigation.js" as Nav

Window {
    id: window
    required property CoreLink link
    required property StatusService indicators
    property AssistantService assistant: null
    title: Tr.t("settingsWindow.settingsHoshira")
    flags: Qt.Window | Qt.FramelessWindowHint
    readonly property bool compact: height < 705
    width: Math.min(1240, Math.max(800, Math.round(Screen.width * 0.58)))
    height: Math.min(860, Math.max(510, Math.round(Screen.height * 0.73)))
    minimumWidth: 800
    minimumHeight: 510
    color: "transparent"
    property bool leaving: false
    // Wayland does not provide window opacity. Fade a single composited
    // surface so nested controls and their backgrounds animate together.
    Rectangle {
        id: surface
        anchors.fill: parent
        color: Tokens.panel
        enabled: !window.leaving
        layer.enabled: transition.running
        NumberAnimation {
            id: transition
            target: surface
            property: "opacity"
            onFinished: if (window.leaving) window.hide()
        }
    }
    ThemeWave {
        id: wave
        contentSurface: surface
        onApply: patch => window.link.send({v:1, op:"set", key:"preferences", value:patch})
    }
    function animateWindow(outgoing: bool): void {
        if (outgoing) wave.cancel();
        transition.stop();
        leaving = outgoing;
        const goal = outgoing ? 0 : 1;
        if (Tokens.reducedMotion || surface.opacity === goal) {
            surface.opacity = goal;
            if (outgoing) hide();
            return;
        }
        transition.to = goal;
        transition.duration = outgoing ? Tokens.settingsFade : Tokens.settingsReveal;
        transition.easing.type = outgoing ? Easing.InQuad : Easing.OutCubic;
        transition.start();
    }
    property int section: Nav.home
    // settings.current reports the original IPC destination, including merged pages.
    property int requestedIndex: Nav.home
    readonly property bool biri: link.biriDetected
    readonly property bool umbriel: !!link.umbriel
    onBiriChanged: if (!biri) pruneHistory()
    onUmbrielChanged: {
        recent = [];
        pruneHistory();
        if (visible && pageLoader) pageLoader.load();
    }
    function pruneHistory(): void {
        const available = index => Nav.supportsPage(index, biri, umbriel) && !Nav.redirect(index, umbriel);
        if (pending && !available(pending.index)) discard.close();
        recent = (recent ?? []).filter(page => available(page.index));
        const returnHome = !available(section);
        history = (history ?? []).filter(page => available(page.index) && !(returnHome && page.index === Nav.home));
        if (returnHome) requestedIndex = section = Nav.home;
    }
    // Store destinations only, never the search text, path or app being edited.
    property var recent: []
    property var history: []
    property var pending: null
    readonly property var pages: umbriel ? Nav.pages.map((_, i) => Nav.pageInfo(i, true)) : Nav.pages
    readonly property int category: Nav.category(section)
    readonly property bool standalone: section === Nav.account || Nav.categories[category]?.[2].length === 1
    readonly property int gutter: narrow ? 16 : 24
    property int stylePart: 0
    readonly property bool searching: !!search.text.trim()
    readonly property bool narrow: width < 960
    readonly property var results: searching ? Nav.find(search.text, biri, umbriel) : standalone ? [] : Nav.entries(category, biri, umbriel)
    SectionSummary {id: summaries; link: window.link; indicators: window.indicators}
    property int cursor: 0
    property string ruleTarget: ""
    function showRule(appId: string): void {
        requestPage({index: 12, appId});
    }
    property string shortcutTarget: ""
    property string targetLabel: ""
    property int targetTab: -1
    property string lastTarget: ""
    function selectResult(position: int): void {
        const result = results[position];
        if (result) openPage(result[0],result[1],result[3] ?? -1);
    }
    function openPage(index: int, label = "", tab = -1, key = ""): void {
        const target = Nav.redirect(index, umbriel, label);
        if (index === 0 && (tab < 0 || tab >= Nav.styleViews.length)) tab = Nav.stylePart(label);
        requestPage({index: target?.[0] ?? index, requestedIndex: index, label: label || target?.[1] || "", tab, key});
    }
    function requestPage(page: var): void {
        const index = page.index;
        if (discard.visible || leaving || index < 0 || index >= pages.length || !Nav.supportsPage(index, biri, umbriel)) return;
        if ((index !== section || page.key) && dirty()) {
            pending = page;
            discard.open();
            return;
        }
        activatePage(page);
    }
    function updateHistory(page: var): void {
        const index = page.index;
        const tab = section === 0 ? stylePart : Nav.hasTabs(section, umbriel) ? pageLoader.loadedPage?.tab ?? 0 : -1;
        const leavingPage = index !== section || (index === 0 && tab !== page.tab);
        if (visible && leavingPage && section !== Nav.home && section !== Nav.account) {
            const previous = recent.filter(p => p.index !== section || (section === 0 && p.tab !== tab));
            recent = [{index: section, tab}, ...previous].slice(0, 3);
        }
        if (!visible) {
            history = index === Nav.home ? [] : [{index: Nav.home, back: true, y: 0}];
        } else if (page.back) {
            history = history.slice(0, -1);
        } else if (leavingPage) {
            history = history.filter(p => p.index !== index || (index === 0 && p.tab !== page.tab))
                .concat({index: section, tab, back: true, y: scroll.contentY});
        }
    }
    function activatePage(page: var): void {
        wave.cancel();
        const index = page.index;
        const same = section === index;
        updateHistory(page);
        shortcutTarget = page.key ?? "";
        ruleTarget = page.appId ?? "";
        targetLabel = page.label ?? "";
        targetTab = page.tab ?? -1;
        if (index === 0) {
            if (stylePart !== targetTab) scroll.contentY = 0;
            stylePart = targetTab;
        }
        requestedIndex = page.requestedIndex ?? index;
        section=index;
        search.clear();
        scroll.forceActiveFocus();
        if (same && shortcutTarget && dirty()) pageLoader.load();
        else if (same) pageLoader.reveal();
        if (page.back) {
            scroll.contentY = page.y;
            // A larger window or a shorter page can make the old offset unreachable.
            Qt.callLater(() => {
                if (section === index && scroll.contentY === page.y)
                    scroll.contentY = Math.min(page.y, Math.max(0, scroll.contentHeight - scroll.height));
            });
        }
        Qt.callLater(ensureSelection);
    }
    function currentMenuItem(): var {
        return menu.itemAt(results.findIndex(row => row[0] === section && (section !== 0 || row[3] === stylePart)));
    }
    function ensureSelection(): void {
        const entry = currentMenuItem();
        if (entry && !search.text) navScroll.contentY=Math.max(0,Math.min(entry.y,Math.max(navScroll.contentY,entry.y+entry.height-navScroll.height)));
    }
    function movePage(direction: int): void {
        const all=Nav.categories.reduce((rows,_,i) => rows.concat(Nav.entries(i,biri,umbriel)),[]);
        const current=all.findIndex(row => row[0]===section && (section!==0 || row[3]===stylePart));
        const next=current<0 ? all[direction>0 ? 0 : all.length-1] : all[(current+direction+all.length)%all.length];
        openPage(next[0],"",next[3] ?? -1);
    }
    function dirty(): bool {
        const current = pageLoader.loadedPage;
        if (current && current["hasChanges"] !== undefined) return current["hasChanges"];
        return !!current && (!!current["dirty"] || !!current["editing"]);
    }
    function present(index = Nav.home, label = "", tab = -1, key = ""): void {
        if (umbriel && !Nav.supportsPage(index, biri, umbriel)) return;
        if (visible && leaving) animateWindow(false);
        openPage(index, label, tab, key);
        if (index === Nav.home && section === index) scroll.contentY = 0;
        show();
        raise();
        requestActivate();
    }
    onClosing: event => {
        event.accepted = false;
        if (leaving || discard.visible) return;
        if (dirty()) {
            pending = null;
            discard.open();
        } else animateWindow(true);
    }
    onVisibleChanged: {
        if (visible && link.executable && !umbriel) {
            link.detectBiri(true);
        }
        if (visible) {
            Qt.callLater(ensureSelection);
            surface.opacity = 0;
            animateWindow(false);
            if (section === Nav.home) search.forceActiveFocus();
            else scroll.forceActiveFocus();
        } else {
            transition.stop();
            leaving = false;
            history = [];
            recent = [];
            lastTarget = "";
            search.clear();
        }
    }
    Connections {
        target: window.link
        function onOpenNetworkSettings() {
            window.present(Nav.pages.findIndex(p => p[3] === "NetworkPage"));
        }
        function onOpenSettingField(page, label, tab) {
            window.present(page, label, tab);
        }
        function onOpenShortcutSettings(key) {
            window.present(Nav.pages.findIndex(p => p[3] === "Shortcuts"), "", -1, key);
        }
        function onOpenKeyboardSettings() {
            window.present(Nav.pages.findIndex(p => p[3] === "InputDevices"), Tr.t("common.layoutsXkb"), 0);
        }
        function onOpenSettings() {window.present();}
    }
    IpcHandler {
        target: "settings"
        function open(): void {window.present();}
        function close(): void {window.close()}
        function current(): string {return window.visible && pageLoader.status === Loader.Ready ? window.pages[window.requestedIndex][3] : ""}
        function find(query: string): void {
            if (discard.visible) return;
            const match = Nav.find(query, window.biri, window.umbriel)[0];
            if (match) window.present(match[0], match[1], match[3] ?? -1);
            else {
                window.present();
                search.text = query;
                search.forceActiveFocus();
            }
        }
        function field(): string {return window.lastTarget;}
        function page(index: int): void {window.present(index);}
    }
    Shortcut {sequence: "Ctrl+PgDown"; onActivated:window.movePage(1)}
    Shortcut {sequence: "Ctrl+PgUp"; onActivated:window.movePage(-1)}
    Shortcut {sequence: "Alt+Left"; enabled: backButton.enabled; onActivated: backButton.click()}
    Shortcut {sequence: "Ctrl+F"; enabled: !discard.visible && !window.leaving; onActivated: {search.forceActiveFocus();search.selectAll();}}
    Shortcut {sequence: "Ctrl+W"; onActivated: window.close()}
    Shortcut {sequence: "Escape"; enabled: !discard.visible && search.text.length>0; onActivated: search.clear()}
    onActiveFocusItemChanged: {
        const field=activeFocusItem;
        if (!field || !pageLoader.item) return;
        let parent=field;
        while (parent && parent!==pageLoader.item) parent=parent.parent;
        if (parent) scroll.ensureVisible(field);
    }
    SettingsRail {
        id: rail
        umbriel: window.umbriel
        parent: surface
        anchors {top: parent.top; bottom: parent.bottom; left: parent.left}
        objectName: "settingsRail"
        z: 3
        compactWidth: window.narrow ? 56 : 64
        width: window.standalone ? fullWidth : compactWidth
        section: window.section
        onNavigate: index => window.openPage(index)
    }
    MouseArea {
        parent: surface
        anchors.fill: parent
        anchors.topMargin: window.gutter + header.height
        visible: window.standalone && window.searching
        z: 1
        onPressed: search.clear()
    }
    Rectangle {
        id: side
        parent: surface
        z: 2
        readonly property int inset: window.standalone || window.narrow ? 8 : 12
        // The same search field lives in the header on standalone pages. Its
        // results expand over the content without moving the page or focus.
        readonly property int listWidth: window.narrow ? 188 : Math.min(272, Math.round(window.width * 0.24))
        readonly property int occupied: window.standalone ? 0 : listWidth
        x: window.standalone ? parent.width - window.gutter - 44 - width + inset : rail.width
        y: window.standalone ? window.gutter - inset : 0
        width: window.standalone ? (window.narrow ? 224 : 288) : listWidth
        height: window.standalone ? 2*inset + search.implicitHeight +
            (window.searching ? 8 + Math.min(window.height - 110, Math.max(60,navigation.implicitHeight)) : 0) : parent.height
        color: window.standalone && !window.searching ? "transparent"
            : Tokens.expressive ? Tokens.surfaceLow : Tokens.sidebar
        radius: window.standalone ? (Tokens.expressive ? Tokens.corner(24) : Tokens.radius) : 0
        border.width: window.standalone && window.searching ? 1 : 0
        border.color: Tokens.expressive ? Tokens.outlineVariant : Tokens.divider
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: side.inset
            spacing: 8
            PageText {
                Layout.leftMargin: 8
                Layout.topMargin: window.compact ? 4 : 12
                Layout.bottomMargin: window.compact ? 4 : 8
                visible: !window.standalone
                text: window.searching ? Tr.t("settingsWindow.results") : Nav.categories[window.category]?.[0] ?? ""
                heading: true
                typeStyle: MaterialType.titleLarge
                font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : Tokens.title
                DragHandler { target: null; onActiveChanged: if (active) window.startSystemMove() }
            }
            Field {
                id: search
                objectName: "settingsSearch"
                leftPadding: 36
                Glyph { x: 10; anchors.verticalCenter:parent.verticalCenter; kind:"search"; ink:Tokens.muted; size:17 }
                Layout.fillWidth: true
                placeholderText: Tr.t("common.search")
                rightPadding: text ? 32 : 9
                PageText {
                    visible: !search.text && search.width > 155
                    anchors {right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter}
                    text: Tr.t("display.findShortcut")
                    color: Tokens.expressive ? Tokens.muted : Qt.alpha(Tokens.text, 0.67)
                    typeStyle: MaterialType.labelMedium
                    font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : Tokens.caption
                }
                ActionButton {
                    anchors {right: parent.right; verticalCenter: parent.verticalCenter}
                    visible: !!search.text
                    implicitWidth: 30
                    implicitHeight: 30
                    text: Tr.t("settingsWindow.clearSearch")
                    contentItem: Item { Glyph {anchors.centerIn: parent; kind: "close"; size: 14} }
                    onClicked: {search.clear(); search.forceActiveFocus();}
                }
                Accessible.name: Tr.t("settingsWindow.searchSettings")
                onTextChanged: {
                    window.cursor=0;
                    navScroll.contentY=0;
                    if (!text) Qt.callLater(window.ensureSelection);
                }
                onAccepted: if (window.searching) window.selectResult(window.cursor)
                Keys.onDownPressed: {
                    if (window.searching) window.cursor = Math.min(Math.max(0,window.results.length - 1), window.cursor + 1);
                    else if (window.standalone) scroll.forceActiveFocus(Qt.TabFocusReason);
                    else window.currentMenuItem()?.focusEntry();
                }
                Keys.onUpPressed: if (window.searching) window.cursor = Math.max(0,window.cursor - 1)
            }
            Flickable {
                id: navScroll
                objectName: "sectionList"
                visible: !window.standalone || window.searching
                Connections {
                    target: window
                    function onCategoryChanged() {
                        navScroll.contentY = 0;
                        listEntry.stop();
                        navScroll.opacity = 1;
                        listTravel.y = 0;
                        if (window.visible && !window.standalone && !Tokens.reducedMotion) listEntry.start();
                    }
                }
                transform: Translate { id: listTravel }
                ParallelAnimation {
                    id: listEntry
                    NumberAnimation {target: navScroll; property: "opacity"; from: 0.45; to: 1; duration: Tokens.settingsFade}
                    NumberAnimation {target: listTravel; property: "y"; from: 4; to: 0; duration: Tokens.settingsReveal; easing.type: Easing.OutCubic}
                }
                // Software rendering can paint scaled Shape paths outside the flickable clip.
                layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
                Layout.fillHeight: true
                Layout.fillWidth: true
                clip: true
                contentHeight: navigation.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { width:5 }
                ColumnLayout {
                    id: navigation
                    width: parent.width - 6
                    spacing: 2
                    Repeater {
                        id: menu
                        model: window.results
                        ColumnLayout {
                            id: group
                            required property int index
                            required property var modelData
                            readonly property int pageId: modelData[0]
                            readonly property var info: window.pages[pageId]
                            Layout.fillWidth: true
                            spacing: 2
                            readonly property bool isStyle: !window.searching && pageId === 0
                            readonly property int part: isStyle ? modelData[3] : -1
                            Rectangle {
                                visible: !window.searching && [2, 26, 18, 7].includes(group.pageId)
                                Layout.fillWidth: true
                                Layout.margins: window.compact ? 4 : 8
                                implicitHeight: 1
                                color: Tokens.expressive ? Tokens.outlineVariant : Qt.alpha(Tokens.text, 0.12)
                            }
                            function focusEntry(): void { entryButton.forceActiveFocus(Qt.TabFocusReason); }
                            NavItem {
                                id: entryButton
                                compact: window.narrow || window.compact
                                showDetail: window.searching || !compact
                                text: group.isStyle ? Nav.styleViews[group.part][0] : group.modelData[1] || group.info[0]
                                detail: window.searching ? (group.modelData[1] ? group.info[0] : group.info[1]) : summaries.describe(group.pageId,group.part)
                                selected: window.searching ? group.index===window.cursor
                                    : window.section === group.pageId && (!group.isStyle || window.stylePart === group.part)
                                iconPath: group.isStyle ? Nav.styleViews[group.part][1] : group.info[2]
                                onClicked: window.selectResult(group.index)
                                onActiveFocusChanged: if (activeFocus) navScroll.reveal(group)
                            }
                        }
                    }
                    PageText {visible: !window.results.length; text:Tr.t("common.nothingFound");Layout.topMargin:18}
                }
                function reveal(item: Item): void {
                    if (!item) return;
                    if (item.y < contentY) contentY=item.y;
                    else if(item.y+item.height>contentY+height) contentY=item.y+item.height-height;
                }
                Connections {
                    target:window
                    function onCursorChanged() {navScroll.reveal(menu.itemAt(window.cursor));}
                }
            }
        }
    }
    ColumnLayout {
        parent: surface
        anchors {left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; margins: window.gutter; leftMargin: window.gutter + rail.width + side.occupied}
        spacing: 12
        RowLayout {
            id: header
            spacing: 8
            ActionButton {
                id: backButton
                objectName: "settingsBack"
                text: Tr.t("common.back")
                visible: window.history.length > 0
                enabled: visible && !discard.visible
                implicitWidth: implicitHeight
                Layout.rightMargin: 4
                contentItem: Item { Glyph { anchors.centerIn: parent; kind: "back" } }
                Hint { showing: backButton.hovered || backButton.visualFocus; text: Tr.t("settingsWindow.backAlt") }
                onClicked: window.requestPage(window.history[window.history.length - 1])
            }
            PageText {
                text: window.section === 0 ? Nav.styleViews[window.stylePart][0] : window.pages[window.section][0]
                heading: true
                typeStyle: window.narrow ? MaterialType.titleLargeEmphasized : MaterialType.headlineMedium
                font.pixelSize: Tokens.expressive ? typeStyle.pixelSize : (window.narrow ? 20 : 24) + Tokens.delta
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                DragHandler { target: null; onActiveChanged: if (active) window.startSystemMove() }
                TapHandler { onDoubleTapped: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized() }
            }
            Item { visible: window.standalone; implicitWidth: side.width - 2 * side.inset; implicitHeight: search.implicitHeight }
            ActionButton {
                objectName: "checkUpdates"
                visible: window.pages[window.section][3] === "Updates"
                enabled: visible && window.link.updates.enabled && !window.link.updates.busy
                text: Tr.t("settingsWindow.check")
                leadingGlyph: "reset"
                onClicked: window.link.updates.check()
            }
            ActionButton {
                text:Tr.t("settingsWindow.closeSettings")
                implicitWidth:36
                contentItem: Item {Glyph {anchors.centerIn:parent; kind:"close"}}
                onClicked:window.close()
            }
        }
        PageText {
            visible: !!text
            text: window.pages[window.section][3] === "Updates" ? window.link.updates.subtitle : ""
            Layout.fillWidth: true
            wrapMode: Text.Wrap
        }
        PageText {
            visible: window.link.needsUpdate || !!window.link.errorMessage || !window.link.ready
            Layout.fillWidth:true
            color: Tokens.warning
            text: window.link.needsUpdate ? Tr.t("settingsWindow.coreHoshiraHoshiraRebuild") : window.link.ready ? Tr.t("settingsWindow.failedApply") + window.link.errorMessage : Tr.t("settingsWindow.noConnectionCore")
        }
        Loader {
            Layout.fillWidth: true
            active: pageLoader.item instanceof UmbrielPane
            visible: active
            sourceComponent: UmbrielActions { pane: pageLoader.item as UmbrielPane }
        }
        Flickable {
            id: scroll
            // Keep the heading of a tall search result in view.
            function ensureVisible(control: Item): void {
                const y = control.mapToItem(contentItem, 0, 0).y;
                const maxY = Math.max(0, contentHeight - height);
                if (y < contentY || control.height >= height - 16)
                    contentY = Math.min(maxY, Math.max(0, y - 8));
                else if (y + control.height > contentY + height)
                    contentY = Math.min(maxY, y + control.height + 8 - height);
            }
            // Software Shape nodes otherwise escape the viewport during scrolling.
            layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
            Layout.topMargin: 4
            Layout.fillWidth:true
            Layout.fillHeight:true
            contentWidth: width
            contentHeight: pageLoader.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            ScrollBar.vertical: ScrollBar {}
            // A software layer containing an opaque wallpaper can lose its alpha channel.
            // Paint its base explicitly so translucent sections still blend with the panel.
            Rectangle {
                visible: scroll.layer.enabled
                z: -1
                y: scroll.contentY
                width: scroll.width
                height: scroll.height
                color: Tokens.panel
            }
            Loader {
                id: pageLoader
                readonly property var loadedPage: item
                width: scroll.width - 8
                enabled: window.link.ready
                function load(): void {
                    entryAnimation.stop();
                    pulse.stop();
                    locating.stop();
                    focusMark.opacity = 0;
                    opacity = 1;
                    y = 0;
                    source="";
                    scroll.contentY=0;
                    if (!window.visible || !window.link.executable) return;
                    const idx=window.section;
                    if (!Nav.supportsPage(idx, window.biri, window.umbriel)) return;
                    if (window.umbriel && [4,5,6,7,11,12,13,14,20,Nav.umbrielOverview,Nav.umbrielAdvanced].includes(idx)) {
                        setSource(Qt.resolvedUrl("UmbrielPane.qml"), {section:idx, link:window.link});
                        return;
                    }
                    const props = idx === Nav.home ? {link: window.link, indicators: window.indicators, recent: Qt.binding(() => window.recent)}
                        : idx === 16 ? {wireguard: window.indicators.wireguard, throne: window.indicators.throne, ngate: window.indicators.ngate}
                        : idx<4 || idx===12 || idx===9 || idx===10 || idx===15 || idx===18 || idx===21 || idx===22 || idx>=23 ? {link:window.link} : {executable:window.link.executable};
                    if (idx === Nav.home || idx === 0) props.themeWave = wave;
                    if (idx === 28) props.assistant = window.assistant;
                    if (idx===0) props.part = Qt.binding(() => window.stylePart);
                    if (idx===8) {props.fork=true;props.link=window.link;}
                    if (idx===4 || idx===5 || idx===19 || idx===20 || window.pages[idx][3] === "InputDevices") props.link=window.link;
                    setSource(Qt.resolvedUrl(window.pages[idx][3]+".qml"),props);
                }
                onLoaded: {
                    if (item instanceof NetworkPage) (item as NetworkPage).openPhone.connect(() => window.openPage(Nav.phone));
                    if (window.section === Nav.home) (item as Home).navigate.connect(window.openPage);
                    if (!window.umbriel && window.section === 6) (item as Shortcuts).openRule.connect(window.showRule);
                    if (!window.umbriel && window.section === 14) (item as Autostart).openRule.connect(window.showRule);
                    if (!window.umbriel && window.section === 12 && window.ruleTarget) {
                        (item as WindowRules).openApp(window.ruleTarget);
                        window.ruleTarget = "";
                    }
                    if (!Tokens.reducedMotion && surface.opacity === 1) entryAnimation.restart();
                    reveal();
                }
                function reveal(): void {
                    if (item instanceof UmbrielPane) {
                        (item as UmbrielPane).shortcutTarget = window.shortcutTarget;
                        (item as UmbrielPane).ruleTarget = window.ruleTarget;
                        (item as UmbrielPane).query = window.targetLabel;
                        window.shortcutTarget = "";
                        window.ruleTarget = "";
                    } else if (window.shortcutTarget && loadedPage && window.pages[window.section][3] === "Shortcuts") {
                        (item as Shortcuts).requestEdit(window.shortcutTarget);
                        window.shortcutTarget = "";
                    }
                    if (window.targetTab >= 0 && Nav.hasTabs(window.section, window.umbriel) && loadedPage) loadedPage.tab=window.targetTab;
                    window.lastTarget="";
                    locating.attempts=0;
                    if (window.targetLabel) locating.restart();
                }
                function locate(node: var, label: string): var {
                    if (!node || !node.visible) return null;
                    if (node.searchLabels?.includes(label)) return node;
                    const candidate=node.title || node.text || node.field || (typeof node.heading === "string" ? node.heading : "");
                    if (candidate && Nav.normal(candidate).includes(Nav.normal(label))) return node;
                    for(const child of node.children) {
                        const found=locate(child,label);
                        if(found) return found;
                    }
                    return null;
                }
                function firstField(node: var): var {
                    if (!node.visible || !node.enabled || node.field) return null;
                    if (node.activeFocusOnTab) return node;
                    for (const child of node.children) {
                        const field = firstField(child);
                        if (field) return field;
                    }
                    return null;
                }
                Timer {
                    id:locating
                    property int attempts:0
                    interval:65
                    onTriggered: {
                        if (!window.targetLabel || !window.visible) return;
                        const control=pageLoader.locate(pageLoader.loadedPage,window.targetLabel);
                        if(!control && attempts++<9){restart();return;}
                        if(control) {
                            // Do not steal focus if the user moved on while a page loaded.
                            if (window.activeFocusItem === scroll)
                                pageLoader.firstField(control)?.forceActiveFocus(Qt.TabFocusReason);
                            scroll.ensureVisible(control);
                            window.lastTarget=window.targetLabel;
                            focusMark.y=control.mapToItem(pageLoader,0,0).y;
                            focusMark.height=Math.max(26,control.height);
                            pulse.restart();
                        }
                        window.targetLabel="";
                    }
                }
                ParallelAnimation {
                    id:entryAnimation
                    NumberAnimation {target:pageLoader;property:"opacity";from:0;to:1;duration:Tokens.settingsFade}
                    NumberAnimation {target:pageLoader;property:"y";from:4;to:0;duration:Tokens.settingsReveal;easing.type:Easing.OutCubic}
                }
                Connections {
                    target: window
                    function onSectionChanged(){pageLoader.load();}
                    function onVisibleChanged(){pageLoader.load();}
                }
                Connections {
                    target: window.link
                    function onExecutableChanged(){pageLoader.load();}
                }
            }
            Rectangle {
                id:focusMark
                parent: pageLoader
                width:pageLoader.width
                color:Tokens.accent
                opacity:0
                radius:Tokens.radius
                SequentialAnimation {
                    id:pulse
                    PropertyAction {target:focusMark;property:"opacity";value:0.16}
                    PauseAnimation {duration:650}
                    NumberAnimation {target:focusMark;property:"opacity";to:0;duration:Tokens.settingsFade}
                }
            }
            PageText {visible:pageLoader.status===Loader.Error; text:Tr.t("settingsWindow.failedOpenSection");color:Tokens.warning}
        }
    }
    Popup {
        id: discard
        anchors.centerIn: parent
        modal: true
        focus: true
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Tokens.settingsFade; easing.type: Easing.OutCubic }
        }
        onOpened: stay.forceActiveFocus()
        onClosed: window.pending = null
        padding: 24
        background: PopupSurface {}
        Overlay.modal: Rectangle {color:Tokens.scrim}
        contentItem: ColumnLayout {
            spacing: 16
            PageText {heading:true;text:Tr.t("settingsWindow.cancel")}
            RowLayout {
                ActionButton {id: stay; text:Tr.t("settingsWindow.stay");onClicked:discard.close()}
                ActionButton {
                    text:Tr.t("settingsWindow.discardChanges")
                    onClicked:{
                        const next = window.pending;
                        discard.close();
                        if (!next) window.animateWindow(true);
                        else window.activatePage(next);
                    }
                }
            }
        }
    }
}
