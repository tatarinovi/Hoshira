pragma ComponentBehavior: Bound
import "../../i18n/Tr.js" as Tr
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design"

ColumnLayout {
    id: browser
    required property var service
    required property bool searching
    readonly property bool editing: query.activeFocus
    readonly property bool canGoBack: !!confirmation.action || previous.length > 0
    signal showNow()
    readonly property var snapshot: service.snapshot
    readonly property var catalog: snapshot.catalog ?? ({})
    readonly property var search: catalog.search ?? ({})
    readonly property var feature: snapshot.features ?? ({})
    readonly property bool artistPage: route.request?.command === "catalog_artist"
    readonly property bool albumPage: route.request?.command === "catalog_album"
    readonly property bool playlistPage: route.request?.command === "catalog_playlist" || route.request?.command === "playlist"
    readonly property bool likes: route.request?.command === "likes"
    readonly property bool awaitingLibrary: route.kind === "library" && !!snapshot.libraryBrowseKind &&
        (snapshot.libraryBrowseKind !== route.request.command ||
         (playlistPage && String(snapshot.libraryBrowseArg) !== route.request.kind))
    readonly property var entity: {
        if (route.kind !== "entity") return {};
        const current = catalog.entity ?? {};
        const req = route.request;
        const id = req.artistId || req.albumId || req.uuid || req.owner + ":" + req.kind;
        if (current.type !== (artistPage ? "artist" : albumPage ? "album" : "playlist") ||
                (String(current.id) !== id && !current.error))
            return {loading: !service.error, error: service.error};
        return current;
    }
    readonly property var filters: [["all", Tr.t("common.all")], ["track", Tr.t("yandexBrowse.track")], ["artist", Tr.t("yandexBrowse.artist")], ["album", Tr.t("common.albums")], ["playlist", Tr.t("yandexBrowse.playlist")], ["podcasts", Tr.t("yandexBrowse.podcasts")]]
    property string filter: "all"
    property var route: ({kind:"root"})
    property var previous: []
    readonly property bool home: route.kind === "root" && !searching
    readonly property bool podcasts: searching && filter === "podcasts" && route.kind === "root"
    readonly property bool catalogRoot: searching && route.kind === "root" && !podcasts
    readonly property string featureView: podcasts ? "podcasts" : route.request?.payload?.view ?? ""
    readonly property string gridSection: route.kind === "playlists" ? "playlists"
        : ["overview", "pins"].includes(featureView) ? featureView : ""
    readonly property bool narrow: width < 530
    property bool episodes: false
    readonly property string queryText: query.text.trim()
    readonly property bool stale: searching && route.kind === "root" && (podcasts
        ? submitted !== queryText || feature.view !== "podcasts"
        : search.query !== queryText || (search.filter || "all") !== filter)
    property string submitted: ""
    readonly property bool busy: service.loading || (awaitingLibrary && !service.error) || (catalogRoot ? !!search.loading : route.kind === "entity" ? !!entity.loading :
                                 featureView ? !!feature.loading || !!feature.busy : !!snapshot.libraryLoading)
    readonly property var sections: search.sections ?? ({})
    readonly property var otherResults: {
        if (!catalogRoot || stale) return [];
        const artists = sections.artists?.items ?? [];
        const albums = sections.albums?.items ?? [];
        const lists = sections.playlists?.items ?? [];
        if (filter !== "all") return sections[filter + "s"]?.items ?? [];
        return [artists[0],albums[0],lists[0]].filter(Boolean).concat(artists.slice(1), albums.slice(1), lists.slice(1));
    }
    readonly property bool splitSearch: !narrow && filter === "all" && otherResults.length > 0 && !!sections.tracks?.items?.length
    spacing: 8

    // The service keeps search results while a catalogue entity is open.
    // Record both scroll columns and restore them once that route has data.
    property var restore: null
    function reset(): void {
        restore = null;
        previous = [];
        route = {kind:"root"};
        confirmation.action = null;
        query.focus = false;
        results.positionViewAtBeginning();
        highlights.positionViewAtBeginning();
    }
    function push(next: var): void {
        restore = null;
        previous = previous.concat([Object.assign({},route,{
            offset: gridSection ? collection.contentY : results.contentY,
            side: artistPage ? releases.list.contentY : highlights.contentY,
            section: releases.section
        })]);
        query.focus = false;
        route = next;
        if (artistPage) releases.section = "albums";
        if (next.request) service.send(next.request);
        results.positionViewAtBeginning();
        releases.list.positionViewAtBeginning();
        collection.positionViewAtBeginning();
    }
    function restorePosition(): void {
        if (!restore || busy) return;
        const pane = gridSection ? collection : results;
        if (restore.offset > 0 && !pane.count) return;
        pane.contentY = Math.max(0, restore.offset || 0);
        if (artistPage) releases.list.contentY = Math.max(0, restore.side || 0);
        if (splitSearch) highlights.contentY = Math.max(0, restore.side || 0);
        restore = null;
    }
    onBusyChanged: if (!busy) Qt.callLater(restorePosition)
    function back(): void {
        if (confirmation.action) {
            confirmation.action = null;
            return;
        }
        if (!previous.length) return;
        const old = previous[previous.length-1];
        previous = previous.slice(0,-1);
        if (old.kind === "now") {
            showNow();
            return;
        }
        const child = route;
        route = old;
        releases.section = old.section || "albums";
        if (old.kind === "entity" || (old.kind === "feature" && child.kind === "feature"))
            service.send(old.request);
        else if (old.kind === "root" && searching && queryText && stale)
            submit();
        restore = old;
        Qt.callLater(restorePosition);
    }
    function fromPlayer(kind: string, value: var): void {
        reset();
        route = {kind:"now"};
        openEntity(kind,value);
    }
    function openFeature(spec: var): void {
        push({kind:"feature", title:spec.title || Tr.t("common.overview"), request:{command:"feature_open", payload:spec}});
    }
    function submit(): void {
        const q = queryText;
        if (!q) return;
        submitted = q;
        if (podcasts)
            service.send({command:"feature_open", payload:{view:"podcasts", query:q, episodes:episodes}});
        else
            service.send({command:"catalog_search", type:filter, query:q});
        results.positionViewAtBeginning();
        highlights.positionViewAtBeginning();
    }
    function openCollection(index: int): void {
        if (index === 0)
            push({kind:"library", title:Tr.t("common.liked"), request:{command:"likes"}});
        else if (index === 1)
            push({kind:"playlists", title:Tr.t("yandexBrowse.playlist"), request:{command:"library_home"}});
        else
            openFeature({view:index === 2 ? "pins" : "overview", title:index === 2 ? Tr.t("common.pinnedItem") : Tr.t("common.overview")});
    }
    function openEntity(kind: string, value: var): void {
        let request;
        if (kind === "artist") request = {command:"catalog_artist", artistId:String(value.id)};
        else if (kind === "album") request = {command:"catalog_album", albumId:String(value.id)};
        else if (kind === "playlist") request = {command:"catalog_playlist", uuid:String(value.uuid || ""), owner:String(value.owner || ""), kind:String(value.kind || "")};
        else return;
        push({kind:"entity", title:value.name || value.title, request:request, summary:value});
    }
    function featureAction(action: var): void {
        if (feature.identity && action?.op)
            service.send({command:"feature_action", payload:Object.assign({},action,{identity:feature.identity})});
    }
    function select(row: var, index: int): void {
        if (busy || !row || row.available === false) return;
        const kind = row.category || row.entityType || "track";
        if (route.kind === "playlists") {
            push({kind:"library", title:row.title, summary:row, request:{command:"playlist", kind:String(row.kind)}});
        } else if (route.kind === "library") {
            service.send({command:"play_library_track", index:row.index ?? index});
        } else if (featureView) {
            if (row.action?.view) openFeature(Object.assign({title:row.title}, row.action));
            else if (row.action?.op === "stream") confirmation.action = row.action;
            else if (row.action) featureAction(row.action);
            else if (kind === "track") featureAction({op:"play", index:row.index ?? index});
            else openEntity(kind,row);
        } else if (kind === "track") {
            service.send({command:"play_catalog_track", source:catalogRoot ? "search" : "entity", index:row.index ?? index});
        } else openEntity(kind,row);
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: browser.width >= 570 ? 156 : 96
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
            Accessible.name: Tr.t("yandexBrowse.enable")
            enabled: !browser.busy && !browser.snapshot.loading
            onClicked: {
                browser.service.send({command:"wave"});
                browser.showNow();
            }
            background: HoverFill {
                radius: Tokens.radius
                targetColor: wave.hovered || wave.visualFocus ? Tokens.hover : "transparent"
            }
            contentItem: Column {
                leftPadding: 19
                topPadding: Math.max(2, height - 88)
                spacing: 6
                IslandLabel {
                    text: Tr.t("common.myWave")
                    color: "white"
                    font.family: Tokens.headingFont
                    font.pixelSize: Tokens.title + 6
                    font.weight: Font.DemiBold
                    lineHeight: 1
                }
                Rectangle {
                    width: 32; height: width; radius: Tokens.corner(width / 2)
                    color: Tokens.accent
                    YandexIcon { anchors.centerIn: parent; kind: "play"; size: 17; ink: Tokens.accentInk }
                }
            }
        }
    }
    GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: browser.width >= 570 ? 112 : 150
        visible: browser.home
        columns: browser.width >= 570 ? 4 : 2
        columnSpacing: 10
        rowSpacing: 8
        Repeater {
            model: [[Tr.t("common.liked"),"likes"],[Tr.t("yandexBrowse.playlist"),"mix"],[Tr.t("common.pinnedItem"),"pins"],[Tr.t("common.overview"),"discover"]]
            AbstractButton {
                id: tile
                HoverHandler { cursorShape: Qt.PointingHandCursor }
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
                        picture: Qt.resolvedUrl("../../assets/music/" + tile.modelData[1] + ".webp")
                    }
                    HoverFill {
                        anchors.fill: parent
                        radius: Tokens.radius
                        targetColor: tile.hovered || tile.visualFocus ? Tokens.hover : "transparent"
                    }
                }
                contentItem: IslandLabel {
                    leftPadding: 12
                    rightPadding: 8
                    bottomPadding: 10
                    color: "white"
                    verticalAlignment: Text.AlignBottom
                    lineHeight: 1
                    text: tile.modelData[0]
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    font.pixelSize: Tokens.subtitle
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Field {
        id: query
        objectName: "catalogQuery"
        visible: browser.searching && browser.route.kind === "root"
        Layout.fillWidth: true
        placeholderText: Tr.t("yandexBrowse.trackAlbum")
        maximumLength: 256
        onAccepted: browser.submit()
        leftPadding: 40
        rightPadding: 40
        YandexButton {
            objectName: "catalogSubmit"
            anchors.left: parent.left
            anchors.leftMargin: 3
            anchors.verticalCenter: parent.verticalCenter
            flat: true
            symbol: "search"
            text: Tr.t("yandexBrowse.find")
            enabled: !!browser.queryText && !browser.busy
            onClicked: browser.submit()
        }
        YandexButton {
            visible: !!query.text
            anchors.right: parent.right
            anchors.rightMargin: 3
            anchors.verticalCenter: parent.verticalCenter
            flat: true
            symbol: "close"
            text: Tr.t("common.clear")
            onClicked: { query.clear(); query.forceActiveFocus(); }
        }
    }
    Flickable {
        visible: query.visible
        Layout.fillWidth: true
        Layout.preferredHeight: chips.implicitHeight
        contentWidth: chips.implicitWidth
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Row {
            id: chips
            spacing: 3
            Repeater {
                model: browser.filters
                YandexFilter {
                    required property var modelData
                    objectName: "catalogFilter-" + modelData[0]
                    text: modelData[1]
                    selected: browser.filter === modelData[0]
                    onClicked: { browser.filter = modelData[0]; browser.submit(); }
                }
            }
        }
    }
    Row {
        visible: browser.podcasts
        spacing: 3
        Repeater {
            model: [Tr.t("yandexBrowse.shows"),Tr.t("yandexBrowse.episodes")]
            YandexFilter {
                required property int index
                required property string modelData
                objectName: index ? "catalogEpisodes" : "catalogShows"
                text: modelData
                selected: browser.episodes === (index === 1)
                onClicked: { browser.episodes = index === 1; browser.submit(); }
            }
        }
    }
    RowLayout {
        visible: browser.route.kind !== "root" && browser.route.kind !== "entity" && !browser.playlistPage
        Layout.fillWidth: true
        spacing: 10
        IslandLabel {
            Layout.maximumWidth: Math.max(0,browser.width - (browser.likes ? 165 : 4))
            text: browser.route.title || Tr.t("yandexBrowse.collection")
            font.family: Tokens.headingFont
            font.pixelSize: Tokens.title + 4
            font.weight: Font.DemiBold
            lineHeight: 1
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }
        IslandLabel {
            visible: browser.likes && !!browser.snapshot.libraryTotal
            text: String(browser.snapshot.libraryTotal || "")
            color: Tokens.muted
            font.pixelSize: Tokens.subtitle
            font.family: Tokens.numberFont
        }
        Item { Layout.fillWidth: true }
        YandexFilter {
            objectName: "playLikes"
            text: Tr.t("yandexBrowse.listen")
            selected: true
            visible: browser.likes && results.count > 0
            enabled: !browser.busy
            onClicked: browser.select(results.model[0],0)
        }
    }
    RowLayout {
        id: confirmation
        objectName: "featureConfirm"
        Layout.fillWidth: true
        property var action: null
        property string title: ""
        readonly property bool removing: action?.op === "unpin"
        visible: !!action
        IslandLabel {
            Layout.fillWidth: true
            text: confirmation.removing ? Tr.t("yandexBrowse.unpin") + confirmation.title + "»?" : Tr.t("yandexBrowse.replace")
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }
        ActionButton { text: Tr.t("common.cancel"); onClicked: confirmation.action = null }
        ActionButton {
            objectName: "featureAccept"
            text: confirmation.removing ? Tr.t("common.unpin") : Tr.t("common.enable")
            enabled: !browser.busy
            onClicked: {
                browser.featureAction(confirmation.action);
                confirmation.action = null;
            }
        }
    }
    IslandLabel {
        visible: browser.gridSection === "pins" && !!browser.feature.error && collection.count > 0
        Layout.fillWidth: true
        text: browser.feature.error || ""
        color: Tokens.warning
        maximumLineCount: 2
        elide: Text.ElideRight
    }
    Item {
        id: prompt
        objectName: "musicSearchPrompt"
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: query.visible && !browser.queryText
        Column {
            anchors.centerIn: parent
            spacing: 9
            YandexIcon { anchors.horizontalCenter: parent.horizontalCenter; kind: "search"; size: 34; ink: Tokens.accent }
            IslandLabel { anchors.horizontalCenter: parent.horizontalCenter; text: Tr.t("yandexBrowse.prompt"); font.pixelSize: Tokens.subtitle }
            IslandLabel { text: Tr.t("yandexBrowse.enterNameName"); width: prompt.width - 24; horizontalAlignment: Text.AlignHCenter; color: Tokens.muted }
        }
    }
    YandexCollection {
        id: collection
        objectName: "yandexCollection"
        Layout.fillWidth: true
        Layout.fillHeight: true
        // GridView reserves the gap after every cell, including the final one.
        Layout.rightMargin: -columnGap
        visible: !!browser.gridSection
        section: browser.gridSection
        enabled: !browser.busy && !confirmation.action
        onRequestUnpin: row => {
            confirmation.title = row.title || row.name || Tr.t("common.withoutNames");
            confirmation.action = row.trailing;
        }
        emptyText: browser.busy ? Tr.t("common.loading") : section === "playlists" ? Tr.t("yandexBrowse.noPlaylists")
            : browser.feature.error || Tr.t("common.empty")
        more: section === "pins" && !!browser.feature.hasMore
        model: {
            if (!section) return [];
            if (section === "playlists") return browser.snapshot.playlists ?? [];
            if (browser.feature.view !== section) return [];
            const rows = browser.feature.rows ?? [];
            if (section !== "overview" || !rows.length || rows.some(r => r.action?.view === "streams")) return rows;
            return rows.concat([{title:Tr.t("yandexBrowse.music"), action:{view:"streams"}}]);
        }
        onChoose: (row,index) => browser.select(row,index)
        onLoadMore: browser.featureAction({op:"more"})
        onCountChanged: if (browser.restore) Qt.callLater(browser.restorePosition)
    }
    RowLayout {
        visible: !browser.home && !prompt.visible && !browser.gridSection
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: browser.narrow ? 8 : 16
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.fillHeight: true
            spacing: 5
            RowLayout {
                visible: browser.route.kind === "entity" || browser.playlistPage
                Layout.fillWidth: true
                spacing: 12
                YandexArtwork {
                    visible: browser.artistPage
                    Layout.preferredWidth: browser.narrow ? 42 : 64
                    Layout.preferredHeight: Layout.preferredWidth
                    round: true
                    picture: visible ? browser.entity.artUrl || browser.route.summary?.artUrl || "" : ""
                    resolution: 144
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    IslandLabel {
                        Layout.fillWidth: true
                        text: browser.albumPage ? Tr.t("yandexBrowse.albumTracks") : browser.entity.name || browser.entity.title || browser.route.title || ""
                        font.family: Tokens.headingFont
                        font.pixelSize: browser.narrow ? Tokens.subtitle : Tokens.title + 4
                        font.weight: Font.DemiBold
                        lineHeight: 1
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }
                    IslandLabel {
                        Layout.fillWidth: true
                        visible: !!text
                        text: {
                            if (browser.artistPage) return (browser.entity.genres ?? []).slice(0,3).join(" · ");
                            const local = browser.route.kind === "library";
                            if (browser.awaitingLibrary) return "";
                            const total = local ? browser.snapshot.libraryTotal : browser.entity.trackCount;
                            const duration = local ? browser.snapshot.libraryDuration : -1;
                            const hours = Math.floor(duration / 3600);
                            return [total ? Tr.t("common.trackCount") + total : "", duration > 0
                                ? (hours ? hours + Tr.t("yandexBrowse.hours") : "") + Math.floor(duration % 3600 / 60) + Tr.t("common.minutes") : ""].filter(Boolean).join(" · ");
                        }
                        color: Tokens.muted
                        lineHeight: 1
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }
                }
            }
            IslandLabel {
                visible: browser.artistPage
                text: Tr.t("yandexBrowse.popularTracks")
                font.weight: Font.DemiBold
                Layout.fillWidth: true
                Layout.preferredHeight: 23
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
            }
            YandexRows {
                id: results
                objectName: "yandexResults"
                Layout.fillWidth: true
                Layout.fillHeight: true
                enabled: !browser.busy && !confirmation.action
                compact: browser.artistPage || browser.albumPage || browser.likes || browser.playlistPage || browser.podcasts
                numbered: browser.albumPage
                liked: browser.likes
                episodes: browser.podcasts && browser.episodes
                model: {
                    if (browser.gridSection || browser.stale || browser.awaitingLibrary) return [];
                    if (browser.route.kind === "library") return browser.snapshot.libraryTracks ?? [];
                    if (browser.route.kind === "entity") return browser.entity.tracks ?? [];
                    if (browser.featureView) return browser.feature.view === browser.featureView ? browser.feature.rows ?? [] : [];
                    if (!browser.catalogRoot || !browser.queryText) return [];
                    if (browser.filter !== "all") return browser.otherResults;
                    const tracks = browser.sections.tracks?.items ?? [];
                    return browser.splitSearch ? tracks : tracks.concat(browser.otherResults);
                }
                emptyText: browser.busy ? Tr.t("common.loading") : browser.stale ? Tr.t("yandexBrowse.enterEnter") : browser.catalogRoot ? browser.search.error || Tr.t("common.nothingFound")
                    : browser.route.kind === "library" ? browser.snapshot.libraryError || Tr.t("common.empty")
                    : browser.route.kind === "entity" ? browser.entity.error || Tr.t("yandexBrowse.noTracks")
                    : browser.feature.error || Tr.t("yandexBrowse.noResults")
                more: browser.stale || browser.awaitingLibrary ? false : browser.route.kind === "library" ? !!browser.snapshot.libraryHasMore && !browser.snapshot.libraryLoadingMore
                    : browser.route.kind === "entity" ? !!browser.entity.hasMore && !browser.entity.loadingMore
                    : browser.catalogRoot ? Object.values(browser.sections).some(key => key.hasMore) && !browser.search.loadingMore
                    : !!browser.featureView && !!browser.feature.hasMore
                onChoose: (row,index) => browser.select(row,index)
                onCountChanged: if (browser.restore) Qt.callLater(browser.restorePosition)
                onLoadMore: {
                    if (browser.route.kind === "library") browser.service.send({command:"load_more_library"});
                    else if (browser.route.kind === "entity") browser.service.send({command:"catalog_entity_more"});
                    else if (browser.catalogRoot) browser.service.send({command:"catalog_load_more"});
                    else browser.featureAction({op:"more"});
                }
            }
        }
        YandexRows {
            id: highlights
            objectName: "catalogHighlights"
            visible: browser.splitSearch
            Layout.preferredWidth: Math.round(browser.width * 0.44)
            Layout.maximumWidth: Layout.preferredWidth
            Layout.fillHeight: true
            enabled: !browser.busy
            highlights: true
            model: visible ? browser.otherResults : []
            onChoose: (row,index) => browser.select(row,index)
        }
        YandexRelease {
            id: releases
            visible: browser.albumPage || browser.artistPage || browser.playlistPage
            Layout.preferredWidth: Math.round(browser.width * (browser.narrow ? 0.4 : 0.42))
            Layout.maximumWidth: Layout.preferredWidth
            Layout.minimumWidth: 0
            Layout.fillHeight: true
            album: browser.albumPage
            playlist: browser.playlistPage
            canPlay: results.count > 0
            entity: browser.route.kind === "library" ? {
                artUrl: browser.awaitingLibrary ? "" : browser.snapshot.libraryArtUrl,
                title: browser.route.title
            } : browser.entity
            summary: browser.route.summary ?? ({})
            busy: browser.busy
            onPlay: browser.select(results.model[0],0)
            onOpenAlbum: value => browser.openEntity("album",value)
            onMore: section => browser.service.send({command:"catalog_artist_more", section:section})
        }
    }
}
