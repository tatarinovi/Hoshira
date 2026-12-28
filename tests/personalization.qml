import QtQuick
import Quickshell
import QtTest
import "services"
import "modules/desktop"
import "settings"
import "settings/Navigation.js" as Nav

ShellRoot {
    CoreLink { id: core }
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
            function button(root, label) {
                const item = find(root, obj => obj.text === label && !!obj.click);
                verify(!!item, label);
                return item;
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
                const to = button(zones, "Слева внизу");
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
                if (Quickshell.env("SORAE_TEST_THUMBS") === "1")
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
                verify(button(naomi, "Pulse").selected);
                const modelNotice = findChild(naomi, "naomiModelNotice");
                const modelPreview = findChild(naomi, "naomiModelPreview");
                const modelCaption = findChild(naomi, "naomiModelCaption");
                const gaze = findChild(naomi, "naomiGaze");
                function checkModelPreview(name, path) {
                    tryCompare(modelCaption, "text", name);
                    tryVerify(() => modelPreview.status === Image.Ready && modelPreview.source.toString().endsWith(path));
                    compare(core.preferences.naomi_enabled, false);
                }
                checkModelPreview("Pulse", "/naomi/street/lean.png");
                verify(!modelNotice.visible);
                verify(gaze.visible);
                core.send({v:1, op:"set", key:"preferences", value:{naomi_tracking:false, naomi_glance_seconds:27}});
                tryVerify(() => core.preferences.naomi_tracking === false && core.preferences.naomi_glance_seconds === 27);
                button(naomi, "Mist").click();
                tryVerify(() => core.preferences.naomi_model === "mist" && button(naomi, "Mist").selected);
                checkModelPreview("Mist", "/naomi/mist/standing.png");
                tryCompare(modelNotice, "visible", true);
                verify(modelNotice.text.includes("наушники") && modelNotice.text.includes("макушкой"));
                verify(!gaze.visible);
                compare(Nav.find("Следить за курсором", false, core.preferences.naomi_model).length, 0);
                compare(Nav.find("Интервал между поворотами", true, core.preferences.naomi_model).length, 0);
                compare(core.preferences.naomi_tracking, false);
                compare(core.preferences.naomi_glance_seconds, 27);
                reset(naomi, "Модель Наоми");
                tryVerify(() => core.preferences.naomi_model === "pulse" && button(naomi, "Pulse").selected);
                checkModelPreview("Pulse", "/naomi/street/lean.png");
                tryCompare(modelNotice, "visible", false);
                verify(gaze.visible);
                compare(Nav.find("Следить за курсором", false, core.preferences.naomi_model)[0][0], 30);
                compare(Nav.find("Интервал между поворотами", true, core.preferences.naomi_model)[0][0], 30);
                compare(find(gaze, o => o.text === "Следить за курсором" && !!o.edited).current, false);
                compare(find(gaze, o => o.title === "Интервал между поворотами").current, 27);
                reset(gaze, "Следить за курсором");
                reset(gaze, "Интервал между поворотами");
                reset(naomi, "Скрывать при демонстрации экрана");
                tryVerify(() => core.preferences.privacy.naomi);
                for (const [key, label, initial] of [
                    ["naomi_enabled", "Показывать Наоми", false],
                    ["naomi_tracking", "Следить за курсором", true],
                    ["naomi_hide_fullscreen", "Скрывать в полноэкранном режиме", true]
                ]) {
                    const row = find(naomi, obj => obj.text === label && !!obj.edited);
                    compare(row.current, initial);
                    find(row, obj => !!obj.click).click();
                    tryVerify(() => core.preferences[key] === !initial);
                    reset(naomi, label);
                    compare(core.preferences[key], initial);
                }
                for (const [key, title, initial] of [
                    ["naomi_scale", "Размер Наоми", 100],
                    ["naomi_glance_seconds", "Интервал между поворотами", 15]
                ]) {
                    const row = find(naomi, obj => obj.title === title);
                    const slider = find(row, obj => !!obj.moved);
                    mouseClick(slider, slider.width * 0.8, slider.height / 2);
                    tryVerify(() => core.preferences[key] > initial);
                    reset(naomi, title);
                    compare(core.preferences[key], initial);
                }
                core.setOption("naomi_output","DP-Test");
                tryCompare(naomi, "output", "DP-Test");
                verify(naomi.missing && button(naomi,"DP-Test · отключён").selected);
                reset(naomi,"Экран Наоми");
                tryCompare(naomi, "output", "");
                verify(button(naomi,"Активный при включении").selected);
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
                stylePage.part = 2;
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
