pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

ColumnLayout {
    id: browser
    required property var service
    required property bool searching
    readonly property bool editing: query.activeFocus
    signal showNow()
    readonly property var snapshot: service.snapshot
    readonly property var catalog: snapshot.catalog ?? ({})
    readonly property var search: catalog.search ?? ({})
    readonly property var feature: snapshot.features ?? ({})
    readonly property bool artistPage: route.request?.command === "catalog_artist"
    readonly property bool albumPage: route.request?.command === "catalog_album"
    readonly property var entity: {
        const current = catalog.entity ?? {};
        if (artistPage || albumPage) {
            const id = artistPage ? route.request.artistId : route.request.albumId;
            if (current.type !== (artistPage ? "artist" : "album") || String(current.id) !== id)
                return {loading: !service.error, error: service.error};
        }
        return current;
    }
    readonly property var filters: [["all", "Все"], ["track", "Треки"], ["album", "Альбомы"], ["artist", "Артисты"], ["playlist", "Плейлисты"], ["podcasts", "Подкасты"]]
    property string filter: "all"
    property var route: ({kind: "root"})
    property var previous: []
    readonly property bool home: route.kind === "root" && !searching
    readonly property bool podcasts: searching && filter === "podcasts" && route.kind === "root"
    readonly property bool catalogRoot: searching && route.kind === "root" && !podcasts
    property bool episodes: false
    readonly property string queryText: query.text.trim()
    readonly property bool stale: searching && route.kind === "root" && (podcasts
        ? submitted !== queryText
        : search.query !== queryText || (search.filter || "all") !== filter)
    property string submitted: ""
    readonly property bool busy: service.loading || (catalogRoot ? !!search.loading : route.kind === "entity" ? !!entity.loading :
                                 route.kind === "feature" || podcasts ? !!feature.loading || !!feature.busy : !!snapshot.libraryLoading)
    spacing: 6

    function push(next: var): void {
        previous = previous.concat([Object.assign({},route,{offset: results.contentY})]);
        route = next;
        if (next.request)
            service.send(next.request);
        results.positionViewAtBeginning();
    }
    function back(): void {
        if (!previous.length)
            return;
        const old = previous[previous.length-1];
        previous = previous.slice(0,-1);
        if (old.kind === "now") {
            showNow();
            return;
        }
        route = old;
        if (old.request)
            service.send(old.request);
        else if (catalogRoot && query.text.trim())
            submit();
        Qt.callLater(() => { results.contentY = old.offset || 0; });
    }
    function fromPlayer(kind: string, value: var): void {
        route = {kind:"now"};
        openEntity(kind,value);
    }
    function openFeature(spec: var): void {
        push({kind:"feature", title:spec.title || "Обзор", request:{command:"feature_open", payload:spec}});
    }
    function submit(): void {
        const q = query.text.trim();
        if (!q) return;
        submitted = q;
        if (podcasts)
            service.send({command:"feature_open", payload:{view:"podcasts", query:q, episodes:episodes}});
        else
            service.send({command:"catalog_search", type:filter, query:q});
        results.positionViewAtBeginning();
    }
    function openCollection(index: int): void {
        if (index === 0)
            push({kind:"library", title:"Мне нравится", request:{command:"likes"}});
        else if (index === 1)
            push({kind:"playlists", title:"Плейлисты", request:{command:"library_home"}});
        else
            openFeature({view:index === 2 ? "pins" : "overview", title:index === 2 ? "Закреплённое" : "Обзор"});
    }
    function openEntity(kind: string, value: var): void {
        let request;
        if (kind === "artist") {
            releases.section = "albums";
            request = {command:"catalog_artist", artistId:String(value.id)};
        } else if (kind === "album") request = {command:"catalog_album", albumId:String(value.id)};
        else if (kind === "playlist") request = {command:"catalog_playlist", uuid:String(value.uuid || ""), owner:String(value.owner || ""), kind:String(value.kind || "")};
        else return;
        push({kind:"entity", title:value.name || value.title, request:request, summary:value});
    }
    function featureAction(action: var): void {
        if (feature.identity && action?.op)
            service.send({command:"feature_action", payload:Object.assign({},action,{identity:feature.identity})});
    }
    function select(row: var, index: int): void {
        if (busy) return;
        const kind = row.category || row.entityType || "track";
        if (route.kind === "playlists") {
            push({kind:"library", title:row.title, request:{command:"playlist", kind:String(row.kind)}});
        } else if (route.kind === "library") {
            service.send({command:"play_library_track", index:row.index ?? index});
        } else if (route.kind === "feature" || podcasts) {
            if (row.action?.view) openFeature(row.action);
            else if (row.action?.op === "stream") streamConfirm.action = row.action;
            else if (row.action) featureAction(row.action);
            else if (kind === "track") featureAction({op:"play",index:index});
            else openEntity(kind,row);
        } else if (kind === "track") {
            service.send({command:"play_catalog_track", source:catalogRoot ? "search" : "entity", index:row.index ?? index});
        } else openEntity(kind,row);
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: browser.width >= 570 ? 98 : 82
        visible: browser.home
        color: Tokens.sidebar
        radius: Tokens.radius
        YandexCover {
            objectName: "waveCover"
            banner: true
            picture: Qt.resolvedUrl("../../assets/music/wave.webp")
        }
        AbstractButton {
            id: wave
            HoverHandler { enabled: wave.enabled; cursorShape: Qt.PointingHandCursor }
            objectName: "musicWave"
            anchors.fill: parent
            hoverEnabled: true
            Accessible.name: "Включить Мою волну"
            enabled: !browser.busy && !browser.snapshot.loading
            onClicked: {
                browser.service.send({command:"wave"});
                browser.showNow();
            }
            background: Rectangle {
                radius: Tokens.radius
                color: wave.hovered || wave.visualFocus ? Tokens.hover : "transparent"
            }
            contentItem: Column {
                leftPadding: 18
                topPadding: Math.max(2, (height - 72) / 2)
                spacing: 7
                IslandLabel {
                    text: "Моя волна"
                    font.family: Tokens.headingFont
                    font.pixelSize: 24
                    font.weight: Font.DemiBold
                }
                Rectangle {
                    width: 32; height: width; radius: Tokens.gap
                    color: Tokens.accent
                    YandexIcon { anchors.centerIn: parent; kind: "play"; size: 17; ink: Tokens.accentInk }
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: browser.width >= 570 ? 124 : 150
        visible: browser.home
        columns: browser.width >= 570 ? 4 : 2
        columnSpacing: 10
        rowSpacing: 7
        Repeater {
            model: [["Мне нравится","heart"],["Плейлисты","playlist"],["Закреплённое","pin"],["Обзор","discover"]]
            AbstractButton {
                id: tile
                HoverHandler { enabled: tile.enabled; cursorShape: Qt.PointingHandCursor }
                required property int index
                required property var modelData
                objectName: "collection-" + index
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 140
                Accessible.name: modelData[0]
                hoverEnabled: true
                onClicked: browser.openCollection(index)
                background: Rectangle {
                    radius: Tokens.radius
                    color: Tokens.panel
                    YandexCover {
                        objectName: "musicIllustration-" + tile.index
                        picture: Qt.resolvedUrl("../../assets/music/" + ["likes","mix","pins","discover"][tile.index] + ".webp")
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        radius: Tokens.radius
                        border.color: Tokens.accent
                        border.width: tile.hovered || tile.visualFocus ? 1 : 0
                    }
                }
                contentItem: Item {
                    RowLayout {
                        anchors { left:parent.left; right:parent.right; bottom:parent.bottom; margins:10 }
                        spacing: 7
                        YandexIcon {
                            Layout.alignment: Qt.AlignVCenter
                            kind: tile.modelData[1]
                            ink: Tokens.accent
                            size: 20
                        }
                        IslandLabel {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredHeight: 20
                            lineHeight: 1
                            verticalAlignment: Text.AlignVCenter
                            text: tile.modelData[0]
                            elide: Text.ElideRight
                            wrapMode: Text.NoWrap
                            font.pixelSize: Tokens.label
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        visible: browser.searching && browser.route.kind === "root"
        Layout.fillWidth: true
        Field {
            id: query
            objectName: "catalogQuery"
            Layout.fillWidth: true
            placeholderText: "Артист, трек или альбом"
            maximumLength: 256
            onAccepted: browser.submit()
            rightPadding: clearButton.width + 10
            YandexButton {
                id: clearButton
                visible: !!query.text
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                symbol: "close"
                text: "Очистить"
                onClicked: {query.clear(); query.forceActiveFocus();}
            }
        }
        YandexButton {
            text: "Найти"
            objectName: "catalogSubmit"
            symbol: "search"
            enabled: !!query.text.trim() && !browser.busy
            onClicked: browser.submit()
        }
    }
    Flickable {
        visible: browser.searching && browser.route.kind === "root"
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        contentWidth: chips.implicitWidth
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Row {
            id: chips
            spacing: 5
            Repeater {
                model: browser.filters
                ActionButton {
                    required property var modelData
                    text: modelData[1]
                    selected: browser.filter === modelData[0]
                    onClicked: { browser.filter = modelData[0]; browser.submit(); }
                }
            }
        }
    }
    RowLayout {
        visible: browser.podcasts
        ActionButton { text: "Шоу"; selected: !browser.episodes; onClicked: { browser.episodes = false; browser.submit(); } }
        ActionButton { text: "Выпуски"; selected: browser.episodes; onClicked: { browser.episodes = true; browser.submit(); } }
    }
    RowLayout {
        visible: browser.route.kind !== "root"
        Layout.fillWidth: true
        YandexButton { objectName: "catalogBack"; symbol: "back"; text: "На уровень выше"; onClicked: browser.back() }
        IslandLabel {
            Layout.fillWidth: true
            text: browser.albumPage ? "Треки альбома" : browser.route.title || "Коллекция"
            font.pixelSize: Tokens.subtitle
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }
    }
    RowLayout {
        id: streamConfirm
        property var action: null
        visible: !!action
        IslandLabel { Layout.fillWidth: true; text: "Заменить текущую музыку потоком?" }
        ActionButton { text: "Отмена"; onClicked: streamConfirm.action = null }
        ActionButton { text: "Включить"; onClicked: { browser.featureAction(streamConfirm.action); streamConfirm.action = null; } }
    }
    Item {
        id: prompt
        objectName: "musicSearchPrompt"
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: browser.searching && browser.route.kind === "root" && !browser.queryText
        Column {
            anchors.centerIn: parent
            spacing: 9
            YandexIcon { anchors.horizontalCenter: parent.horizontalCenter; kind: "search"; size: 34; ink: Tokens.accent }
            IslandLabel { anchors.horizontalCenter: parent.horizontalCenter; text: "Что послушаем?"; font.pixelSize: Tokens.subtitle }
            IslandLabel { text: "Введите название трека, альбома или имя исполнителя"; width: prompt.width - 24; horizontalAlignment: Text.AlignHCenter; color: Tokens.muted }
        }
    }
    RowLayout {
        visible: !browser.home && !prompt.visible
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: browser.width < 500 ? 8 : 16
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.fillHeight: true
            spacing: 6
            IslandLabel {
                visible: browser.artistPage
                text: "Популярные треки"
                color: Tokens.muted
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
            }
            YandexRows {
                id: results
                objectName: "yandexResults"
                Layout.fillWidth: true
                Layout.fillHeight: true
                enabled: !browser.busy
                readonly property var sections: browser.search.sections ?? ({})
                readonly property var keys: ["tracks","albums","artists","playlists"]
                model: {
                    if (browser.route.kind === "playlists") return browser.snapshot.playlists ?? [];
                    if (browser.route.kind === "library") return browser.snapshot.libraryTracks ?? [];
                    if (browser.route.kind === "entity") return browser.entity.tracks ?? [];
                    if (browser.searching && browser.route.kind === "root" && (!browser.queryText || browser.stale)) return [];
                    if (browser.podcasts || browser.route.kind === "feature") return browser.feature.rows ?? [];
                    if (!browser.catalogRoot) return [];
                    const entries = [];
                    for (const key of keys) {
                        const category = key.slice(0,-1);
                        if (browser.filter !== "all" && browser.filter !== category) continue;
                        for (const item of sections[key]?.items ?? [])
                            entries.push(Object.assign({},item,{category:category}));
                    }
                    return entries;
                }
                emptyText: browser.busy ? "Загрузка…" : browser.stale ? "Введите запрос и нажмите Enter" : browser.catalogRoot ? browser.search.error || "Ничего не найдено"
                    : browser.route.kind === "library" ? browser.snapshot.libraryError || "Здесь пока пусто"
                    : browser.route.kind === "entity" ? browser.entity.error || "Нет треков"
                    : browser.route.kind === "playlists" ? "Плейлистов пока нет" : browser.feature.error || "Нет результатов"
                more: browser.stale ? false : browser.route.kind === "library" ? !!browser.snapshot.libraryHasMore : browser.route.kind === "entity" ? !!browser.entity.hasMore && !browser.entity.loadingMore :
                      browser.catalogRoot ? keys.some(key => sections[key]?.hasMore) : (browser.podcasts || browser.route.kind === "feature") && !!browser.feature.hasMore
                onChoose: (row,index) => browser.select(row,index)
                onLoadMore: {
                    if (browser.route.kind === "library") browser.service.send({command:"load_more_library"});
                    else if (browser.route.kind === "entity") browser.service.send({command:"catalog_entity_more"});
                    else if (browser.catalogRoot) browser.service.send({command:"catalog_load_more"});
                    else browser.featureAction({op:"more"});
                }
            }
        }
        YandexRelease {
            id: releases
            visible: browser.albumPage || browser.artistPage
            Layout.preferredWidth: Math.round(browser.width * 0.42)
            Layout.maximumWidth: Layout.preferredWidth
            Layout.minimumWidth: 0
            Layout.fillHeight: true
            album: browser.albumPage
            entity: browser.entity
            summary: browser.route.summary ?? ({})
            busy: browser.busy
            onOpenAlbum: value => browser.openEntity("album",value)
            onMore: section => browser.service.send({command:"catalog_artist_more", section:section})
        }
    }
}
