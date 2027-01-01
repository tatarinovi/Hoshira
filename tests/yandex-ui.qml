pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "services"
import "modules/island"
import "design"

ShellRoot {
    YandexMusic { id: service }
    QtObject {
        id: source
        readonly property string identity: "Local"
        readonly property string trackTitle: "Example"
        readonly property string trackArtist: "Local"
        readonly property string trackAlbum: ""
        readonly property string trackArtUrl: ""
        readonly property bool canGoNext: false
        readonly property bool canGoPrevious: false
        readonly property bool canTogglePlaying: false
        property bool isPlaying: false
        readonly property bool positionSupported: false
    }
    QtObject {
        id: testMedia
        readonly property var yandex: service
        readonly property QtObject coreLink: QtObject {
            readonly property bool ready: true
            readonly property bool needsUpdate: false
            property var preferences: ({})
            function setOption(key: string, value: bool): void { preferences = {[key]:value}; }
        }
        property bool available: false
        readonly property var player: service.selected ? service.player : available ? source : null
        readonly property real position: service.player.position
    }
    Window {
        id: win
        visible: true
        width: 768
        height: 456
        color: Tokens.panel
        Rectangle {
            anchors.fill: parent
            color: Tokens.panel
            Image { anchors.fill: parent; opacity: 0.18; source: "assets/dusk.png"; fillMode: Image.PreserveAspectCrop }
        }
        MusicCard {
            id: compact
            width: 350
            height: 195
            visible: !expanded.active
            yandex: service
            player: testMedia.player
            players: testMedia.available ? [source] : []
            trackPosition: testMedia.position
            onShowYandex: {
                service.selected = true;
                expanded.active = true;
            }
            onPlayerSelected: selected => service.selected = false
        }
        Loader {
            id: expanded
            anchors.fill: parent
            anchors.margins: 18
            active: false
            sourceComponent: YandexPane {
                media: testMedia
                onBack: expanded.active = false
            }
        }
        Timer { interval: 180; running: true; onTriggered: { try { test.runChecks(); } catch (e) { console.error(e.stack); Qt.quit(); } } }
        TestCase {
            id: test
            when: false
            function checkControls(prefix) {
                const center = suffix => {
                    const button = get(prefix + suffix);
                    return button.mapToItem(win.contentItem, button.width / 2, 0).x;
                };
                verify(center("Share") < center("Toggle"));
                verify(Math.abs(center("Toggle") - (center("Share") + center("Like")) / 2) <= 1);
            }
            function checkQueueTabs(lyrics) {
                const panel = get(lyrics ? "musicLyrics" : "yandexQueue");
                const queue = get("musicQueueButton");
                const words = get("lyricsButton");
                const indicator = get("queueTabIndicator");
                const center = item => item.mapToItem(panel, item.width / 2, 0).x;
                tryVerify(() => Math.abs((center(queue) + center(words)) / 2 - panel.width / 2) <= 1);
                tryVerify(() => Math.abs(center(indicator) - center(lyrics ? words : queue)) <= 1);
            }
            function get(name) {
                const child = findChild(win.contentItem,name);
                if (!child) console.log("Not found", name)
                verify(!!child,name);
                return child;
            }
            function click(name) {
                // Controls can move on the layout pass after a socket response.
                wait(40);
                mouseClick(get(name));
            }
            function capture(name) {
                const dir = Quickshell.env("HOSHIRA_TEST_SHOTS");
                if (!dir) return;
                wait(180);
                let ok=false;
                win.contentItem.grabToImage(result => {ok=result.saveToFile(dir+"/"+name+".png");});
                tryVerify(() => ok);
            }
            function checkLibrary() {
                verify(get("musicFooter").visible && get("footerSeek").visible);
                checkControls("mini");
                click("collection-0");
                tryCompare(get("yandexResults"),"count",5);
                verify(get("playLikes").visible);
                capture("music-likes");
                click("musicBack");
                click("collection-1");
                tryCompare(get("yandexCollection"),"count",4);
                capture("music-playlists");
                click("musicTile-0");
                tryVerify(() => service.snapshot.libraryBrowseName === "Вечерний город");
                verify(get("albumDetails").visible);
                capture("music-playlist");
                click("musicBack");
                tryCompare(get("yandexCollection"),"count",4);
                click("musicBack");
                click("collection-2");
                tryCompare(get("yandexCollection"),"count",2);
                capture("music-pins");
                click("unpin-0");
                tryVerify(() => get("featureConfirm").visible);
                click("musicBack");
                tryVerify(() => !get("featureConfirm").visible);
                click("musicTile-0");
                tryVerify(() => service.snapshot.catalog?.entity?.id === "12");
                click("musicBack");
                tryCompare(get("yandexCollection"),"count",2);
                click("musicBack");
                click("collection-3");
                tryCompare(get("yandexCollection"),"count",4);
                capture("music-overview");
                click("musicTile-3");
                tryVerify(() => service.snapshot.features?.view === "streams");
                tryCompare(get("yandexResults"),"count",1);
                click("musicBack");
                tryCompare(get("yandexCollection"),"count",4);
                click("musicBack");
                verify(!expanded.item.browser.canGoBack);
            }
            function checkSourceContrast() {
                const label = get("musicSourceLabel");
                const icon = get("musicSourceChevron");
                verify(label.text.length > 0 && label.width > 0);
                compare(icon.ink, label.color);
                const ink = Tokens.brightness(label.color);
                const fill = Tokens.brightness(get("musicSourceButton").background.color);
                verify((Math.max(ink, fill) + .05) / (Math.min(ink, fill) + .05) >= 4.5);
            }
            function runChecks() {
                click("musicSourceButton");
                const menu = compact.testMenu;
                tryCompare(menu, "opened", true);
                compare(menu.count,1);
                compare(menu.itemAt(0).text,"Яндекс Музыка");
                menu.itemAt(0).click();
                tryCompare(service,"selected",true);
                tryCompare(service,"viewOpen",true);
                if (Quickshell.env("HOSHIRA_TEST_MISSING") === "1") {
                    tryVerify(() => !!service.error);
                    verify(get("musicConnection").visible);
                    compare(get("connectMusic").text,"Запустить службу");
                    capture("music-offline");
                    click("connectMusic");
                    tryVerify(() => !!service.startError);
                    verify(get("musicConnection").text.includes("Не удалось"));
                    console.log("YANDEX_MISSING_PASS");
                    Qt.quit();
                    return;
                }
                tryVerify(() => service.connected && !service.loading);
                click("connectMusic");
                tryVerify(() => !!service.snapshot.authCode);
                compare(get("openMusicDevice").address,"https://ya.ru/device");
                capture("music-login");
                click("copyMusicCode");
                tryVerify(() => Quickshell.clipboardText === service.snapshot.authCode);
                compare(get("copyMusicCode").text,"Скопировано");
                tryVerify(() => !!service.snapshot.authenticated);
                tryCompare(get("yandexQueue"),"count",5);
                verify(!get("musicFooter").visible && get("yandexSeek").visible);
                verify(!findChild(win.contentItem,"catalogBack"));
                tryCompare(get("musicSource"),"text","Плейлист · Вечерний город");
                const source = get("musicSource");
                const queueTab = get("musicQueueButton");
                const sourceRight = source.mapToItem(queueTab,source.width,source.height/2);
                verify(sourceRight.x < 0);
                tryVerify(() => Math.abs(source.mapToItem(queueTab,0,source.height/2).y - queueTab.height/2) < 2);
                const cover = get("mainCover");
                tryVerify(() => cover.ready && cover.image.paintedHeight > 0);
                verify(cover.width > cover.height);
                compare(cover.image.fillMode, Image.PreserveAspectCrop);
                verify(cover.image.paintedHeight >= cover.height && cover.image.paintedWidth >= cover.width);
                compare(cover.image.paintedWidth, cover.image.paintedHeight);
                checkQueueTabs(false);
                capture("music-now");
                click("mainTitle");
                tryVerify(() => service.snapshot.catalog?.entity?.id === "271");
                tryCompare(get("albumTitle"),"text","Лесной закат");
                verify(get("albumDetails").visible);
                click("musicBack");
                tryCompare(expanded.item,"tab",0);
                click("mainArtist");
                tryVerify(() => !!findChild(win.contentItem,"artistMenu-1"));
                capture("music-artist-choice");
                click("artistMenu-1");
                tryVerify(() => service.snapshot.catalog?.entity?.id === "12");
                tryCompare(get("artistReleases"),"count",1);
                tryCompare(get("yandexResults"),"count",5);
                verify(get("artistReleases").mapToItem(get("yandexResults"),0,0).x > get("yandexResults").width);
                capture("music-artist");
                click("artist-singles");
                tryCompare(get("artistReleases").model[0],"id","273");
                click("artist-albums");
                wait(100);
                mouseClick(get("artistReleases").itemAtIndex(0));
                tryVerify(() => service.snapshot.catalog?.entity?.id === "272");
                tryCompare(get("albumTitle"),"text","Летние ночи");
                verify(get("albumDetails").mapToItem(get("yandexResults"),0,0).x > get("yandexResults").width);
                capture("music-album");
                verify(get("yandexResults").width > get("albumDetails").width);
                click("musicBack");
                tryVerify(() => service.snapshot.catalog?.entity?.id === "12");
                click("musicBack");
                tryCompare(expanded.item,"tab",0);
                service.send({command:"test_single_artist"});
                tryVerify(() => service.snapshot.artists?.length === 1);
                click("mainArtist");
                tryVerify(() => service.snapshot.catalog?.entity?.id === "11");
                click("musicBack");
                tryCompare(expanded.item,"tab",0);
                const playingSource = service.snapshot;
                service.snapshot = Object.assign({}, playingSource, {waveActive:true});
                compare(get("musicSource").text,"Моя волна");
                service.snapshot = Object.assign({}, playingSource, {streamActive:true});
                compare(get("musicSource").text,"Генеративный поток");
                service.snapshot = playingSource;
                checkControls("main");
                click("mainShare");
                tryCompare(Quickshell,"clipboardText","https://music.yandex.ru/album/271/track/314");
                compare(get("mainShare").text,"Ссылка скопирована");
                const before = service.snapshot;
                for (const patch of [{albumId:""}, {trackId:"314?private"}, {streamActive:true}, {loading:true}]) {
                    service.snapshot = Object.assign({}, before, patch);
                    verify(!get("mainShare").visible);
                }
                service.snapshot = before;
                compare(get("mainShare").symbol,"share");
                click("mainToggle");
                tryVerify(() => service.snapshot.playing);
                click("lyricsButton");
                const words = get("musicLyrics");
                tryCompare(words, "count", 40);
                const first = words.currentIndex;
                verify(first >= 12);
                tryVerify(() => words.currentIndex > first && words.contentY > 0);
                checkQueueTabs(true);
                capture("music-lyrics");
                click("mainToggle");
                tryVerify(() => !service.snapshot.playing);
                wait(400);
                compare(words.currentIndex, 12);
                const lineScale = i => words.itemAtIndex(i).children[0].scale;
                verify(lineScale(12) > lineScale(11));
                compare(lineScale(11), lineScale(13));
                verify(lineScale(13) > lineScale(14));
                compare(lineScale(14), 1);
                capture("music-lyrics-paused");
                click("musicQueueButton");
                click("lyricsButton");
                tryCompare(words, "count", 40);
                compare(words.currentIndex, -1);
                words.contentY = 80;
                wait(400);
                compare(words.contentY, 80);
                click("yandexTab-1");
                for (let i = 0; i < 4; ++i) tryCompare(get("musicIllustration-" + i), "ready", true);
                tryCompare(get("waveCover"), "ready", true);
                capture("music-library");
                click("musicWave");
                tryVerify(() => !!service.snapshot.waveActive);
                for (let pass = 0; pass < 3; ++pass) {
                    click("yandexTab-1");
                    tryCompare(get("waveCover"),"ready",true);
                    for (let i = 0; i < 4; ++i) tryCompare(get("musicIllustration-" + i), "ready", true);
                    if (pass < 2) click("yandexTab-0");
                }
                checkLibrary();
                click("yandexTab-2");
                verify(get("musicSearchPrompt").visible);
                capture("music-empty");
                get("catalogQuery").text = "Горы";
                click("catalogSubmit");
                tryVerify(() => service.snapshot.catalog?.search?.query === "Горы");
                tryCompare(get("yandexResults"),"count",1);
                tryCompare(get("catalogHighlights"),"count",2);
                capture("music-search");
                mouseClick(get("catalogHighlights").itemAtIndex(1));
                tryVerify(() => service.snapshot.catalog?.entity?.id === "272");
                click("musicBack");
                tryCompare(get("catalogQuery"),"text","Горы");
                tryCompare(get("yandexResults"),"count",1);
                mouseClick(get("yandexResults").itemAtIndex(0));
                tryVerify(() => service.snapshot.title === "Горы");
                click("musicOptions");
                tryCompare(expanded.item,"pageOpacity",1);
                tryVerify(() => get("autoBarLyrics").visible);
                click("autoBarLyrics");
                tryVerify(() => service.snapshot.preferences?.showBarLyrics === true);
                click("musicQuality-economy");
                tryVerify(() => service.snapshot.preferences?.audioQuality === "economy");
                click("restoreQueue");
                tryVerify(() => service.snapshot.preferences?.restoreQueue === false);
                capture("music-settings");
                click("musicBack");
                tryCompare(expanded.item,"tab",2);
                compare(get("catalogQuery").text,"Горы");
                tryCompare(expanded.item,"pageOpacity",1);
                click("catalogFilter-podcasts");
                tryCompare(expanded.item.browser,"filter","podcasts");
                tryVerify(() => service.snapshot.features?.view === "podcasts");
                tryCompare(get("yandexResults"),"count",1);
                capture("music-podcasts");
                click("catalogEpisodes");
                tryVerify(() => service.snapshot.features?.rows?.[0]?.entityType === "track");
                click("yandexTab-0");
                service.send({command:"test_loss"});
                tryCompare(service,"connected",false);
                tryCompare(service,"connected",true);
                tryCompare(service,"error","mpv: нет потока");
                tryCompare(get("yandexQueue"),"count",1500);
                tryVerify(() => !!get("yandexQueue").itemAtIndex(1300));
                tryVerify(() => get("musicArtFallback").visible);
                click("musicRetry");
                tryVerify(() => service.snapshot.playing && !service.error);
                click("lyricsButton");
                tryCompare(get("musicLyricMessage"),"text","Текст недоступен");
                click("musicQueueButton");
                win.width = 406;
                wait(100);
                checkQueueTabs(false);
                const queue = get("yandexQueue");
                tryVerify(() => {
                    const row = queue.itemAtIndex(1300);
                    return !!row && row.y >= queue.contentY && row.y + row.height <= queue.contentY + queue.height;
                });
                capture("music-narrow");
                queue.positionViewAtBeginning();
                win.width = 768;
                wait(120);
                win.width = 406;
                wait(120);
                verify(queue.atYBeginning);
                checkControls("mini");
                click("miniShare");
                tryCompare(Quickshell,"clipboardText","https://music.yandex.ru/album/456/track/123");
                compare(get("miniShare").symbol,"check");
                testMedia.available = true;
                click("musicBack");
                tryCompare(service,"viewOpen",false);
                click("musicSourceButton");
                tryCompare(menu, "opened", true);
                compare(menu.count,2);
                capture("music-selector");
                menu.itemAt(1).click();
                tryCompare(service,"selected",false);
                compare(testMedia.player.identity,"Local");
                tryCompare(menu, "visible", false);
                for (const theme of ["light", "dark"]) {
                    Tokens.prefs = {component_style:"expressive", theme, motion:0};
                    for (const playing of [false, true]) {
                        testMedia.player.isPlaying = playing;
                        mouseMove(win.contentItem, 2, 2);
                        checkSourceContrast();
                        const selector = get("musicSourceButton");
                        mouseMove(selector, 5, 5);
                        tryCompare(selector, "hovered", true);
                        checkSourceContrast();
                        selector.click();
                        tryCompare(menu, "opened", true);
                        checkSourceContrast();
                        menu.close();
                        tryCompare(menu, "visible", false);
                    }
                }
                console.log("YANDEX_UI_PASS");
                Qt.quit();
            }
        }
    }
}
