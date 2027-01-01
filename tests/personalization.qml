import QtQuick
import Quickshell
import QtTest
import "services"
import "design" as Design
import "modules/desktop"
import "modules/naomi"
import "settings"
import "settings/Navigation.js" as Nav

ShellRoot {
    CoreLink { id: core }
    LayerPlan { id: layerPlan; link: core }
    QtObject { id: speaker; property real volume: 0.4; property bool muted: false }
    QtObject {
        id: mediaMock
        property bool available: true
        property bool inputAvailable: true
        property var sink: ({audio: speaker})
        property var microphone: ({audio: microphoneNode})
        property QtObject microphoneNode: QtObject { property real volume: 0.7; property bool muted: false }
    }
    OsdEvents { id: osd; media: mediaMock; keyboard: "Russian" }
    SignalSpy { id: changes; target: osd; signalName: "changed" }
    SignalSpy { id: previews; target: core; signalName: "previewOsd" }
    NaomiListening { id: music; active: false; playing: false }
    SignalSpy { id: listening; target: music; signalName: "listeningChanged" }

    Window {
        visible: true
        width: 690
        height: 800
        Zones { id: zones; width: parent.width; link: core }
        Wallpapers { id: wallpaper; width: parent.width; link: core; visible: false }
        ToolsSettings { id: toolsPage; width: parent.width; link: core; visible: false }
        GameSettings { id: gamesPage; width: parent.width; link: core; visible: false }
        IslandSettings { id: island; width: parent.width; link: core; visible: false }
        Modules { id: modules; width: parent.width; link: core; visible: false }
        NaomiSettings { id: naomi; width: parent.width; link: core; visible: false }
        InputDevices {
            id: inputs
            visible: false
            width: parent.width
            link: core
            executable: Quickshell.env("HOME") + "/mock-biri"
        }
        StylePage { id: stylePage; width: parent.width; link: core; visible: false }
        Loader {
            id: strip
            active: false
            focus: active
            anchors.fill: parent
            sourceComponent: WallpaperStrip {
                plan: layerPlan
                link: core
                output: "DP-Test"
                onDismiss: strip.active = false
                onFailed: message => console.error(message)
            }
        }
        Timer { interval: 100; running: true; onTriggered: { try { test.exercise(); } catch (e) { console.error(e.stack); Qt.quit(); } } }

        TestCase {
            id: test
            when: false
            function find(root, accept) {
                if (!root.visible)
                    return null;
                if (accept(root))
                    return root;
                for (const child of root.children) {
                    const result = find(child, accept);
                    if (result)
                        return result;
                }
                return null;
            }
            function selectMode(label) {
                zones.visible = false;
                stylePage.visible = true;
                button(stylePage, label).click();
                stylePage.visible = false;
                zones.visible = true;
            }
            function button(root, label) {
                const item = find(root, obj => obj.text === label && !!obj.click);
                verify(!!item, label);
                return item;
            }
            function checkListening() {
                // No animation frames or player polling needed in reduced motion.
                compare(music.interval, 1800);
                music.playing = true;
                verify(!music.running && !music.listening);
                music.active = true;
                verify(music.listening && !music.running);
                listening.clear();
                music.playing = false;
                verify(music.running && music.listening);
                music.playing = true;
                verify(!music.running && music.listening);
                compare(listening.count, 0);
                music.playing = false;
                verify(music.running);
                music.active = false;
                verify(!music.running && !music.listening);
                music.active = true;
                verify(!music.running && !music.listening);
            }
            function exercise() {
                tryCompare(core, "ready", true);
                wait(100);
                compare(changes.count, 0);
                speaker.volume = 0.54;
                speaker.muted = true;
                tryCompare(changes, "count", 1);
                compare(Array.from(changes.signalArguments[0]), ["sound", 54, true]);
                mediaMock.microphoneNode.volume = 0.8;
                tryCompare(changes, "count", 2);
                compare(Array.from(changes.signalArguments[1]), ["mic", 80, false]);
                mediaMock.available = false;
                wait(25);
                speaker.muted = false;
                mediaMock.available = true;
                wait(25);
                compare(changes.count, 2);
                osd.keyboard = "English (US)";
                compare(Array.from(changes.signalArguments[2]), ["keyboard", 0, false]);
                const settings = find(zones, o => o.heading === "Экранные индикаторы");
                settings.set("position", 8);
                tryVerify(() => core.preferences.osd.position === 8);
                button(settings, "Предпросмотр").click();
                compare(Array.from(previews.signalArguments[0]), ["sound"]);
                const from = button(zones, "Рабочие столы");
                const to = button(zones, "Снизу слева");
                const start = from.mapToItem(zones, from.width / 2, from.height / 2);
                const end = to.mapToItem(zones, to.width / 2, to.height / 2);
                mouseDrag(zones, start.x, start.y, end.x - start.x, end.y - start.y);
                tryVerify(() => core.layouts["*"]?.bottom_left?.includes("workspaces"));
                mouseClick(button(zones, "Трей"));
                tryCompare(zones, "chosen", "tray");
                mouseClick(button(zones, "Правее"));
                tryVerify(() => core.layouts["*"]?.top_right?.[0] === "keyboard" && core.layouts["*"].top_right[1] === "tray");
                mouseClick(button(zones, "Скрыть"));
                tryVerify(() => zones.hiddenModules.includes("tray"));
                mouseClick(button(zones, "Стандартная"));
                tryVerify(() => core.layouts["*"]?.top_left?.includes("workspaces"));
                const savedLayout = JSON.stringify(core.layouts);
                selectMode("Line");
                tryVerify(() => zones.line && zones.zones.length === 5 && zones.location("clock") === "top_center");
                mouseClick(button(zones, "Плеер"));
                mouseClick(button(zones, "Скрыть"));
                tryVerify(() => zones.hiddenModules.includes("player"));
                selectMode("Dynamic");
                tryVerify(() => !zones.line && zones.zones.length === 6);
                compare(JSON.stringify(core.layouts), savedLayout);
                selectMode("Line");
                tryVerify(() => zones.line && zones.hiddenModules.includes("player"));
                mouseClick(button(zones, "Стандартная"));
                tryVerify(() => zones.location("player") === "top_midright");
                selectMode("Dynamic");
                tryVerify(() => !zones.line);
                const layouts = {"*": core.layouts["*"], "DP-Test": {}};
                core.send({v: 1, op: "set", key: "layouts", value: layouts});
                tryVerify(() => !!core.layouts["DP-Test"]);
                mouseClick(button(zones, "DP-Test · отключён"));
                mouseClick(button(zones, "Минимум"));
                tryVerify(() => core.layouts["DP-Test"]?.top_center?.includes("island"));
                verify(core.layouts["*"].top_left.includes("workspaces"));
                mouseClick(button(zones, "Использовать общие"));
                tryVerify(() => !core.layouts["DP-Test"]);

                zones.visible = false;
                wallpaper.visible = true;
                const picture = () => find(wallpaper, obj => !!obj.filePath && !obj.fileIsDir);
                tryVerify(() => !!picture());
                if (Quickshell.env("HOSHIRA_TEST_THUMBS") === "1")
                    tryVerify(() => !!find(wallpaper, obj => !!obj.thumbnail && obj.status === Image.Ready));
                mouseClick(picture());
                tryVerify(() => core.wallpapers["*"]?.endsWith("Вечер #1 %.png"));
                const blur = find(wallpaper, obj => obj.to === 64);
                mouseClick(blur, blur.width / 4, blur.height / 2);
                tryVerify(() => core.overviewBlur < 40);
                mouseClick(button(wallpaper, "Использовать эту папку"));
                tryVerify(() => core.preferences.rotation_folder.endsWith("Pictures"));
                mouseClick(button(wallpaper, "5 мин"));
                tryCompare(wallpaper, "minutes", 5);
                const rootFolder = wallpaper.directory;
                const openFolder = name => {
                    const get = () => find(wallpaper, obj => obj.fileIsDir && obj.fileName === name);
                    tryVerify(() => !!get());
                    mouseClick(get());
                    tryVerify(() => wallpaper.directory.endsWith("/" + name));
                };
                openFolder("Природа #1 %");
                openFolder("Ночь");
                tryVerify(() => picture()?.fileName === "Горы.PNG");
                mouseClick(picture());
                tryVerify(() => core.wallpapers["*"]?.endsWith("Природа #1 %/Ночь/Горы.PNG"));
                compare(wallpaper.galleryRoot, rootFolder);
                compare(core.preferences.rotation_folder, rootFolder);
                compare(core.preferences.rotation_minutes, 5);
                mouseClick(button(wallpaper, "Вверх"));
                tryVerify(() => wallpaper.directory.endsWith("Природа #1 %"));
                mouseClick(button(wallpaper, "Pictures"));
                tryCompare(wallpaper, "directory", rootFolder);
                openFolder("Пусто");
                tryVerify(() => !picture());
                tryVerify(() => !button(wallpaper, "Использовать эту папку").enabled);
                mouseClick(button(wallpaper, "Вверх"));
                tryVerify(() => picture()?.fileName === "Вечер #1 %.png");
                function reset(root, field) {
                    const control = find(root, obj => obj.field === field && !!obj.click);
                    verify(!!control && control.enabled, field);
                    compare(control.opacity, 1);
                    control.click();
                    tryVerify(() => !control.enabled);
                    compare(control.opacity, 0);
                }
                reset(wallpaper, "Размытие в Overview");
                compare(core.overviewBlur, 40);
                reset(wallpaper, "Папка автосмены");
                compare(core.preferences.rotation_folder, "");
                compare(core.preferences.rotation_minutes, 0);
                wallpaper.chooseFolder(rootFolder);
                tryVerify(() => core.preferences.gallery_folder === rootFolder);
                wallpaper.visible = false;
                const commonPath = core.wallpapers["*"];
                const alternate = rootFolder + "/Вечер #1 %.png";
                core.send({v:1, op:"set", key:"wallpapers", value:{"*":commonPath, "DP-Test":commonPath, "DP-Other":alternate}});
                tryVerify(() => core.wallpapers["DP-Other"] === alternate);
                strip.active = true;
                const ribbon = () => findChild(strip.item, "wallpaperStrip");
                tryVerify(() => ribbon()?.count === 11);
                tryCompare(ribbon(), "currentIndex", 1);
                tryVerify(() => ribbon().itemAtIndex(0)?.enabled);
                strip.item.forceActiveFocus();
                keyClick(Qt.Key_Left);
                tryCompare(ribbon(), "currentIndex", 0);
                keyClick(Qt.Key_Return);
                tryVerify(() => core.wallpapers["*"] === alternate);
                tryVerify(() => !strip.active);
                compare(Object.keys(core.wallpapers).length, 1);
                compare(core.preferences.rotation_folder, "");
                core.send({v:1, op:"set", key:"wallpapers", value:{"*":alternate,"DP-Other":commonPath}});
                tryVerify(() => !!core.wallpapers["DP-Other"]);
                strip.active = true;
                tryVerify(() => ribbon()?.currentIndex === 0);
                tryVerify(() => ribbon().itemAtIndex(0)?.enabled);
                mouseClick(ribbon().itemAtIndex(0));
                tryVerify(() => !strip.active);
                compare(core.wallpapers["*"], alternate);
                compare(Object.keys(core.wallpapers).length, 1);
                strip.active = true;
                tryVerify(() => ribbon()?.count === 11);
                const initialOffset = ribbon().contentX;
                mouseWheel(ribbon(), 62, 20, 0, -120);
                tryVerify(() => ribbon().contentX > initialOffset);
                keyClick(Qt.Key_Escape);
                tryVerify(() => !strip.active);
                strip.active = true;
                tryVerify(() => ribbon()?.count === 11);
                mouseClick(strip.item, 5, 5);
                tryVerify(() => !strip.active);
                wallpaper.visible = true;
                reset(wallpaper, "Папка галереи");
                compare(core.preferences.gallery_folder, "");
                wallpaper.visible = false;
                toolsPage.visible = true;
                button(toolsPage, "8 px").click();
                tryVerify(() => core.preferences.shot_weight === 8);
                find(toolsPage, obj => obj.modelData === "#ff565e" && !!obj.click).click();
                tryVerify(() => core.preferences.shot_color === "#ff565e");
                reset(toolsPage,"Толщина разметки");
                reset(toolsPage,"Цвет разметки");
                compare(core.preferences.shot_weight,3);
                compare(core.preferences.shot_color,"");
                compare(Nav.find("WebM", false)[0][1], "Формат видео");
                compare(Nav.find("FPS", false)[0][1], "Частота кадров (FPS)");
                verify(button(toolsPage, "MKV").selected && button(toolsPage, "30").selected);
                button(toolsPage, "MP4").click();
                tryVerify(() => core.preferences.recording.format === "mp4");
                button(toolsPage, "60").click();
                tryVerify(() => core.preferences.recording.fps === 60);
                button(toolsPage, "WebM").click();
                tryVerify(() => core.preferences.recording.format === "webm");
                verify(button(toolsPage, "60").selected);
                reset(toolsPage, "Формат видео");
                compare(core.preferences.recording.format, "mkv");
                compare(core.preferences.recording.fps, 60);
                button(toolsPage, "24").click();
                tryVerify(() => core.preferences.recording.fps === 24);
                reset(toolsPage, "Частота кадров (FPS)");
                compare(core.preferences.recording.fps, 30);
                compare(core.preferences.attachment_limit_mb, 20);
                const privacy = findChild(toolsPage, "sharingPrivacy");
                core.desktop = {active_casts:2, casts_ready:true};
                for (const field of ["calendar", "clipboard", "notes", "notifications", "naomi"])
                    verify(core.conceals(field, "DP-Test"));
                function togglePrivacy(label) {
                    const row = find(privacy, o => o.text === label && o.current !== undefined);
                    find(row, o => !!o.click).click();
                }
                togglePrivacy("Скрывать Наоми");
                tryVerify(() => !core.conceals("naomi", "DP-Test") && core.conceals("calendar", "DP-Test"));
                togglePrivacy("Включать автоматически");
                tryVerify(() => !core.privacyActive && !core.conceals("calendar", "DP-Test"));
                reset(privacy, "Включать автоматически");
                tryVerify(() => core.privacyActive && !core.conceals("naomi", "DP-Test"));
                core.desktop = null;
                verify(core.conceals("notifications", "DP-Test"));
                core.desktop = {active_casts:0, casts_ready:false};
                verify(core.conceals("clipboard", "DP-Test"));
                core.desktop = {active_casts:1, casts_ready:true};
                verify(core.conceals("notifications", "DP-Test"));
                core.desktop = {active_casts:0, casts_ready:true};
                verify(!core.privacyActive && !core.conceals("notifications", "DP-Test") && !core.conceals("clipboard", "DP-Test"));
                toolsPage.visible = false;
                island.visible = true;
                compare(Nav.find("Смена карточек", false)[0][0], 31);
                findChild(island, "moveCard-date-1").click();
                tryVerify(() => core.preferences.island.order[0] === "weather");
                tryCompare(findChild(island, "islandExample"), "text", "5° · Ясно");
                const hideWeather = find(island, obj => obj.text === "Погода" && !!obj.edited);
                find(hideWeather, obj => !!obj.click).click();
                tryVerify(() => core.preferences.island.hidden.includes("weather"));
                tryCompare(findChild(island, "islandExample"), "text", "27 дек.");
                reset(island, "Погода");
                reset(island, "Порядок показа");
                compare(core.preferences.island.hidden.length, 0);
                compare(core.preferences.island.order[0], "date");
                core.send({v:1, op:"set", key:"preferences", value:{fox_tracking:false,hover_ms:800}});
                tryVerify(() => !core.preferences.fox_tracking);
                reset(island, "Задержка раскрытия");
                compare(core.preferences.hover_ms, 400);
                compare(core.preferences.fox_tracking, false);
                reset(island, "Лиса следит за курсором");
                compare(core.preferences.fox_tracking, true);
                island.visible = false;
                naomi.visible = true;
                verify(!findChild(naomi, "naomiModel"));
                verify(!find(naomi, obj => obj.text === "Следить за курсором" || obj.title === "Интервал между поворотами"));
                const cargo = button(naomi, "Карго");
                const iris = button(naomi, "Ирис");
                const cargoView = findChild(naomi, "naomiPreview-cargo");
                const irisView = findChild(naomi, "naomiPreview-iris");
                function checkLook(preview, garment) {
                    tryVerify(() => preview.status === Image.Ready && preview.garment === garment
                        && preview.source.toString().endsWith("/naomi/modular/" + garment + ".png"));
                }
                verify(core.preferences.naomi_outfit === "cargo" && cargo.selected && !iris.selected);
                checkLook(cargoView, "top");
                checkLook(irisView, "iris");
                const ears = find(naomi, obj => obj.text === "Ушки" && !!obj.edited);
                verify(ears.current && ears.resetValue && cargoView.ears && irisView.ears);
                find(ears, obj => !!obj.click).click();
                tryVerify(() => core.preferences.naomi_ears === false && !ears.current && !cargoView.ears && !irisView.ears);
                const top = button(naomi, "Топ");
                const tank = button(naomi, "Майка");
                verify(core.preferences.naomi_upper === "top" && top.selected && !tank.selected);
                mouseClick(tank);
                tryVerify(() => core.preferences.naomi_upper === "tank" && tank.selected && !top.selected);
                checkLook(cargoView, "tank");
                mouseClick(iris);
                tryVerify(() => core.preferences.naomi_outfit === "iris" && iris.selected && !cargo.selected);
                verify(!tank.visible && !top.visible && core.preferences.naomi_upper === "tank");
                const base = find(naomi, obj => obj.text === "Базовый образ" && !!obj.edited);
                verify(!base.current && !find(naomi, obj => obj.text === "Акцент Hoshira"));
                find(base, obj => !!obj.click).click();
                tryVerify(() => core.preferences.naomi_base && !iris.enabled && !cargo.enabled);
                const portrait = findChild(naomi, "naomiPreview-base");
                tryVerify(() => portrait.visible && portrait.status === Image.Ready && !iris.visible && !cargo.visible);
                const headphones = find(naomi, obj => obj.text === "Наушники" && !!obj.edited);
                verify(headphones.enabled && !headphones.current);
                find(headphones, obj => !!obj.click).click();
                tryVerify(() => core.preferences.naomi_headphones && headphones.current);
                tryVerify(() => portrait.headphones && portrait.status === Image.Ready);
                verify(!portrait.ears);
                verify(core.preferences.naomi_outfit === "iris" && core.preferences.naomi_upper === "tank");
                reset(naomi, "Базовый образ");
                verify(!core.preferences.naomi_base && !portrait.visible && iris.visible && iris.selected && !top.visible);
                mouseClick(cargo);
                tryVerify(() => cargo.selected && tank.visible && tank.selected && !top.selected);
                find(base, obj => !!obj.click).click();
                tryVerify(() => core.preferences.naomi_base && !top.enabled && !tank.enabled);
                reset(naomi, "Базовый образ");
                verify(tank.selected && top.enabled && tank.enabled);
                mouseClick(iris);
                tryVerify(() => iris.selected);
                reset(naomi, "Комплект");
                verify(core.preferences.naomi_outfit === "cargo" && cargo.selected && tank.selected);
                verify(headphones.current && cargoView.headphones && irisView.headphones);
                verify(!cargoView.ears && !irisView.ears);
                const wardrobe = find(naomi, obj => obj.heading === "Гардероб");
                verify(!!wardrobe && wardrobe.enabled);
                verify(button(wardrobe, "Карго").selected && !find(wardrobe, obj => obj.text === "Eclipse"));
                const model25d = button(naomi, "Наоми 2,5D");
                const model3d = button(naomi, "Наоми 3D");
                verify(model25d.selected && !model3d.selected && core.preferences.naomi_3d.enabled === false);
                model3d.click();
                tryVerify(() => model3d.selected && !model25d.selected && core.preferences.naomi_3d.enabled);
                verify(!core.preferences.naomi_enabled);
                verify(!base.visible && !cargo.visible && !ears.visible && !headphones.visible);
                verify(button(wardrobe, "Eclipse").selected && button(wardrobe, "Сирень").selected);
                for (const key of ["eclipse", "nova", "lunaria", "afterglow"]) {
                    const preview = findChild(wardrobe, "naomi3dPreview-" + key);
                    tryVerify(() => preview.status === Image.Ready && preview.paintedHeight > 100
                        && preview.source.toString().endsWith("/naomi/wardrobe/" + key + ".png"));
                }
                for (const [label, value] of [["Nova", "nova"], ["Lunaria", "lunaria"],
                                              ["Afterglow", "afterglow"], ["По расписанию", "auto"]]) {
                    const choice = button(wardrobe, label);
                    choice.click();
                    tryVerify(() => choice.selected && core.preferences.naomi_3d.outfit === value);
                }
                const shellAccent = core.preferences.accent;
                const autoAccent = core.preferences.auto_accent;
                const fromWallpaper = button(wardrobe, "Из обоев");
                const sample = findChild(wardrobe, "naomi3dAccent-wallpaper");
                const original = Design.Tokens.wallpaperAccent;
                fromWallpaper.click();
                tryVerify(() => fromWallpaper.selected && core.preferences.naomi_3d.accent === "wallpaper");
                for (const value of ["#e4b5cd", "#abebcf"]) {
                    Design.Tokens.wallpaperAccent = value;
                    tryVerify(() => sample.color.toString() === value);
                    compare(core.preferences.naomi_3d.accent, "wallpaper");
                }
                Design.Tokens.wallpaperAccent = original;
                compare(core.preferences.auto_accent, autoAccent);
                compare(core.preferences.accent, shellAccent);
                button(wardrobe, "Мята").click();
                tryVerify(() => button(wardrobe, "Мята").selected && core.preferences.naomi_3d.accent === "#97ded1");
                for (const [label, key, initial] of [["Ушки", "ears", false], ["Заколки", "clips", false],
                                                     ["Наушники", "headphones", false], ["Украшения костюма", "ornaments", true]]) {
                    const row = find(wardrobe, obj => obj.text === label && !!obj.edited);
                    compare(row.current, initial);
                    find(row, obj => !!obj.click).click();
                    tryVerify(() => row.current !== initial && core.preferences.naomi_3d[key] === !initial);
                    reset(wardrobe, label);
                    compare(row.current, initial);
                }
                verify(core.preferences.naomi_3d.outfit === "auto" && core.preferences.naomi_3d.accent === "#97ded1");
                verify(model3d.selected);
                model25d.click();
                tryVerify(() => model25d.selected && !core.preferences.naomi_3d.enabled);
                verify(!fromWallpaper.visible && !fromWallpaper.enabled && !sample.visible);
                verify(cargo.visible && tank.selected && !ears.current && headphones.current);
                model3d.click();
                tryVerify(() => model3d.selected);
                verify(button(wardrobe, "По расписанию").selected && button(wardrobe, "Мята").selected);
                reset(wardrobe, "Комплект 3D");
                reset(wardrobe, "Акцент 3D");
                verify(button(wardrobe, "Eclipse").selected && button(wardrobe, "Сирень").selected);
                reset(naomi, "Модель Наоми");
                verify(model25d.selected && !model3d.selected && !core.preferences.naomi_3d.enabled);
                verify(cargo.selected && tank.selected && !cargoView.ears && cargoView.headphones);
                reset(naomi, "Ушки");
                verify(core.preferences.naomi_ears && cargoView.ears && irisView.ears && headphones.current);
                reset(naomi, "Наушники");
                verify(!core.preferences.naomi_headphones && !cargoView.headphones && !irisView.headphones);
                reset(naomi, "Скрывать при демонстрации экрана");
                tryVerify(() => core.preferences.privacy.naomi);
                for (const [key, label, initial] of [
                    ["naomi_enabled", "Показывать Наоми", false],
                    ["naomi_hide_fullscreen", "Скрывать в полноэкранном режиме", true]
                ]) {
                    const row = find(naomi, obj => obj.text === label && !!obj.edited);
                    compare(row.current, initial);
                    find(row, obj => !!obj.click).click();
                    tryVerify(() => core.preferences[key] === !initial);
                    reset(naomi, label);
                    compare(core.preferences[key], initial);
                }
                verify(tank.selected);
                reset(naomi, "Верх");
                verify(core.preferences.naomi_upper === "top" && top.selected && !tank.selected);
                const sizeRow = find(naomi, obj => obj.title === "Размер Наоми");
                const sizeSlider = find(sizeRow, obj => !!obj.moved);
                mouseClick(sizeSlider, sizeSlider.width * 0.8, sizeSlider.height / 2);
                tryVerify(() => core.preferences.naomi_scale > 100);
                reset(naomi, "Размер Наоми");
                compare(core.preferences.naomi_scale, 100);
                verify(!find(naomi, obj => obj.title === "Экран Наоми"));
                checkListening();
                naomi.visible = false;
                gamesPage.visible = true;
                const gameId = () => find(gamesPage, obj => obj.placeholderText === "app_id игры");
                tryVerify(() => !!gameId());
                gameId().text = "Custom.Game";
                button(gamesPage, "Добавить").click();
                tryVerify(() => core.preferences.game_apps["custom.game"] === "always");
                tryCompare(gameId(), "text", "");
                gameId().text = "CUSTOM.GAME";
                compare(button(gamesPage, "Добавить").enabled, false);
                button(gamesPage, "Никогда").click();
                tryVerify(() => core.preferences.game_apps["custom.game"] === "never");
                button(gamesPage, "Всегда включён").click();
                tryCompare(core, "gameActive", true);
                verify(core.gameQuiet && core.gamePauseMotion && core.gamePauseVisualizers);
                core.setOption("game_pause_motion", false);
                tryVerify(() => !core.gamePauseMotion && core.gamePauseVisualizers && core.gameQuiet);
                core.setOption("game_pause_motion", true);
                button(gamesPage, "Забыть").click();
                tryVerify(() => !Object.keys(core.preferences.game_apps).length);
                button(gamesPage, "Выключен").click();
                tryCompare(core, "gameActive", false);
                // The test core has no compositor. Feed a synthetic projection to the picker.
                core.desktop = {windows: [{app_id:"Demo.App", title:"Private title"},
                                          {app_id:"demo.app"}, {app_id:null}]};
                button(gamesPage, "Из открытых окон").click();
                const chooser = find(gamesPage, obj => obj.choosing === true);
                compare(chooser.candidates.length, 1);
                button(gamesPage, "demo.app").click();
                tryVerify(() => core.preferences.game_apps["demo.app"] === "always");
                verify(!chooser.choosing);
                button(gamesPage, "Забыть").click();
                tryVerify(() => !Object.keys(core.preferences.game_apps).length);
                core.desktop = null;
                gamesPage.visible = false;
                stylePage.visible = true;
                const accent = () => find(stylePage, obj => obj.modelData === "#8bd3ff" && !!obj.click);
                tryVerify(() => !!accent());
                mouseClick(accent());
                tryVerify(() => core.preferences.accent === "#8bd3ff");
                mouseClick(button(stylePage,"Из обоев"));
                tryVerify(() => core.preferences.auto_accent && core.preferences.auto_tint);
                verify(!accent());
                mouseClick(button(stylePage,"Вручную"));
                tryVerify(() => !core.preferences.auto_accent && !core.preferences.auto_tint);
                compare(core.preferences.accent,"#8bd3ff");
                core.send({v:1, op:"set", key:"fonts", value:{ui:"Inter",heading:"Inter",numbers:"Onest"}});
                tryVerify(() => core.fonts.heading === "Inter");
                stylePage.part = 1;
                reset(stylePage, "Заголовки");
                compare(core.fonts.heading, null);
                compare(core.fonts.ui, "Inter");
                compare(core.fonts.numbers, "Onest");
                stylePage.visible = false;
                inputs.visible = true;
                tryVerify(() => inputs.values.mouse_accel === "flat");
                const switcher = findChild(inputs, "switcherSettings");
                verify(switcher.visible);
                compare(Nav.find("Alt+Tab", false)[0][3], 0);
                verify(button(switcher, "Обычные").selected);
                button(switcher, "Крупные").click();
                tryVerify(() => core.preferences.switcher.thumbnail_scale === 125);
                const onlyHere = "Только окна текущего рабочего стола";
                mouseClick(find(switcher, obj => obj.text === onlyHere));
                tryVerify(() => core.preferences.switcher.current_workspace_only);
                verify(!inputs.dirty);
                reset(switcher, "Размер миниатюр");
                verify(core.preferences.switcher.current_workspace_only);
                reset(switcher, onlyHere);
                compare(core.preferences.switcher, {thumbnail_scale:100, current_workspace_only:false});
                button(inputs, "Мышь").click();
                verify(!switcher.visible);
                const lens = findChild(inputs, "magnifierSettings");
                verify(!lens.visible);
                compare(Nav.find("Лупа", false).length, 0);
                compare(Nav.find("Лупа", true)[0][3], 1);
                core.executable = inputs.executable;
                core.detectBiri();
                tryCompare(lens, "visible", true);
                tryCompare(findChild(inputs, "magnifierInstall"), "visible", true);
                verify(!findChild(lens, "magnifierToggle").visible);
                verify(button(lens, "×2").selected && button(lens, "Круг").selected);
                button(lens, "×1,5").click();
                tryVerify(() => core.preferences.magnifier.zoom === 150);
                button(lens, "×12").click();
                tryVerify(() => core.preferences.magnifier.zoom === 1200);
                button(lens, "Квадрат").click();
                tryVerify(() => core.preferences.magnifier.shape === "square");
                const size = find(lens, obj => obj.from === 120 && obj.to === 900);
                compare(size.stepSize, 20);
                mouseClick(size, size.width - 2, size.height / 2);
                tryVerify(() => core.preferences.magnifier.size === 900);
                const crisp = "Чёткие пиксели без сглаживания";
                mouseClick(find(lens, obj => obj.text === crisp));
                tryVerify(() => core.preferences.magnifier.crisp);
                compare(core.preferences.magnifier.zoom, 1200);
                compare(core.preferences.magnifier.shape, "square");
                compare(core.preferences.magnifier.size, 900);
                verify(!inputs.dirty);
                reset(lens, "Увеличение");
                reset(lens, "Форма");
                reset(lens, "Размер лупы");
                reset(lens, crisp);
                compare(core.preferences.magnifier, {zoom:200, size:280, shape:"circle", crisp:false});
                console.log("PERSONALIZATION_PASS");
                Qt.quit();
            }
        }
    }
}
