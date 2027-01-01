import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"
import "settings/Navigation.js" as Nav
import "design"

ShellRoot {
    CoreLink { id: core }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    WallpaperPalette {id: colors; source: Qt.resolvedUrl("assets/dusk.png")}
    Binding {target: Tokens; property: "wallpaperAccent"; value: colors.highlight}
    Binding {target: Tokens; property: "wallpaperSecondary"; value: colors.secondary}
    Binding {target: Tokens; property: "wallpaperTint"; value: colors.shade}
    SettingsWindow {
        id: settings
        link: core
        indicators: StatusService { link: core }
    }
    Timer {
        interval: 100
        running: true
        onTriggered: {
            try { test.checkPage() }
            catch (e) { console.error(e.stack) }
            Qt.quit()
        }
    }
    TestCase {
        id: test
        when: false
        function find(root, check) {
            if (!root.visible) return null;
            if (check(root)) return root;
            for (const child of root.children) {
                const found = find(child, check);
                if (found) return found;
            }
            return null;
        }
        function button(label) {
            return find(settings.contentItem, obj => obj.text === label && !!obj.click && obj.enabled);
        }
        function checkBack(search) {
            const back = findChild(settings.contentItem, "settingsBack");
            const scroll = find(settings.contentItem, obj => obj instanceof Flickable && !!obj.ensureVisible);
            settings.width = 800;
            settings.height = 510;
            core.setOption("motion", 0);
            tryVerify(() => Tokens.reducedMotion);

            core.openKeyboardSettings();
            tryCompare(settings, "section", 11);
            core.openNetworkSettings();
            tryCompare(settings, "section", 16);
            keyClick(Qt.Key_Left, Qt.AltModifier);
            tryCompare(settings, "section", 11);
            button("Мышь").click();
            core.openSettingField(0, "Моноширинный", -1);
            tryCompare(settings, "lastTarget", "Моноширинный");
            compare(settings.stylePart, 1);
            keyClick(Qt.Key_F, Qt.ControlModifier);
            keyClick(Qt.Key_Return);
            compare(settings.stylePart, 1);
            keyClick(Qt.Key_Down);
            tryVerify(() => button("Шрифты и размеры").activeFocus);
            keyClick(Qt.Key_F, Qt.ControlModifier);
            keyClick(Qt.Key_A);
            keyClick(Qt.Key_B);
            keyClick(Qt.Key_Backspace);
            compare(search.text.length, 1);
            keyClick(Qt.Key_Escape);
            compare(search.text, "");
            compare(settings.stylePart, 1);
            search.text = "Размер текста";
            keyClick(Qt.Key_Return);
            tryCompare(settings, "lastTarget", "Размер текста");
            compare(settings.stylePart, 1);
            button("Тема и цвета").click();
            tryCompare(settings, "stylePart", 0);
            mouseClick(back);
            tryCompare(settings, "stylePart", 1);
            verify(button("Шрифты и размеры").selected);

            // Revisiting a page moves it to the front of the history, without a loop.
            const account = findChild(settings.contentItem, "accountButton");
            account.click();
            settings.openPage(0, "", 1);
            back.forceActiveFocus();
            keyClick(Qt.Key_Space);
            tryCompare(settings, "section", Nav.account);
            search.text = "Тема";
            tryVerify(() => settings.searching && back.visible);
            mouseClick(back);
            tryCompare(settings, "section", 11);
            verify(button("Мышь").selected);
            compare(search.text, "");

            const input = find(settings.contentItem, obj => obj instanceof InputDevices);
            input.draft = {mouse_speed: 0.4};
            back.click();
            tryVerify(() => !!button("Остаться"));
            button("Остаться").click();
            verify(input.dirty && back.enabled);
            compare(settings.section, 11);
            keyClick(Qt.Key_Left, Qt.AltModifier);
            tryVerify(() => !!button("Отменить изменения"));
            button("Отменить изменения").click();
            tryCompare(settings, "section", Nav.home);
            verify(!back.visible);
            keyClick(Qt.Key_Left, Qt.AltModifier);
            compare(settings.section, Nav.home);

            tryVerify(() => scroll.contentHeight - scroll.height > 80);
            scroll.contentY = 80;
            const link = find(settings.contentItem, obj => obj.text === "Сеть" && !!obj.click && !obj.iconPath);
            link.click();
            compare(settings.section, 16);
            back.click();
            tryCompare(settings, "section", Nav.home);
            tryVerify(() => scroll.contentHeight - scroll.height > 80);
            compare(scroll.contentY, 80);
            verify(!back.visible);
            account.click();
            settings.height = 860;
            tryVerify(() => scroll.height > 700);
            back.click();
            tryVerify(() => scroll.contentHeight <= scroll.height);
            tryCompare(scroll, "contentY", 0);
            keyClick(Qt.Key_PageDown, Qt.ControlModifier);
            tryCompare(settings, "section", 0);
            compare(settings.stylePart, 0);
            keyClick(Qt.Key_Left, Qt.AltModifier);
            tryCompare(settings, "section", Nav.home);
            verify(!back.visible);
        }
        function checkUmbriel(search) {
            settings.width = 800;
            settings.height = 510;
            compare(settings.recent.length, 0);
            for (const [label, tab] of [["Кнопки заголовка", 2], ["Тени", 1], ["Панель вкладок", 3]]) {
                search.text = label;
                search.accepted();
                tryCompare(settings, "lastTarget", label);
                const pane = find(settings.contentItem, obj => obj instanceof UmbrielPane);
                compare(pane.editorItem.tab, tab);
            }
            settings.openPage(Nav.home);
            compare(settings.recent.length, 1);
            findChild(settings.contentItem, "recent-0").click();
            tryVerify(() => find(settings.contentItem, obj => obj instanceof UmbrielPane)?.editorItem?.tab === 3);
            search.text = "Лупа";
            search.accepted();
            tryCompare(settings, "lastTarget", "Лупа");
            const pane = find(settings.contentItem, obj => obj instanceof UmbrielPane);
            tryVerify(() => pane.editorItem?.tab === 1);
            const lens = findChild(pane, "magnifierSettings");
            verify(lens.visible && lens.enabled);
            verify(!findChild(lens, "magnifierInstall").visible);
            verify(button("Включить лупу") && button("×2").selected);
            button("Включить лупу").click();
            tryVerify(() => !!core.magnifierError);
            verify(!core.magnifierActive && !findChild(lens, "magnifierToggle").selected);
            verify(!!find(lens, obj => obj.text === core.magnifierError));
            button("×4").click();
            tryVerify(() => core.preferences.magnifier.zoom === 400);
            button("Квадрат").click();
            tryVerify(() => core.preferences.magnifier.shape === "square");
            compare(core.preferences.magnifier.zoom, 400);
            verify(!pane.dirty);
            button("Клавиатура").click();
            verify(!lens.visible);
            settings.openPage(30);
            verify(!button("Настройки приватности"));
            core.setOption("naomi_enabled", true);
            tryVerify(() => !!button("Настройки приватности"));
            button("Настройки приватности").click();
            tryCompare(settings, "section", 26);
            verify(core.conceals("naomi", ""));
            core.setOption("naomi_enabled", false);
            tryVerify(() => !core.preferences.naomi_enabled);
            settings.openPage(7);
            compare(settings.section, 7);
            core.backendName = "niri";
            tryCompare(settings, "section", Nav.home);
        }
        function checkNaomiPrompt() {
            settings.present(30, "Общение с ИИ");
            tryCompare(settings, "section", Nav.naomiChat);
            const prompt = findChild(settings.contentItem, "naomiSystemPrompt");
            tryVerify(() => prompt.visible);
            prompt.insert(0, "Черновик");
            verify(settings.dirty());
            button("Настроить интеграцию").click();
            tryVerify(() => !!button("Остаться"));
            button("Остаться").click();
            compare(settings.section, Nav.naomiChat);
            compare(prompt.text, "Черновик");
            button("Настроить интеграцию").click();
            tryVerify(() => !!button("Отменить изменения"));
            button("Отменить изменения").click();
            tryCompare(settings, "section", 28);
            verify(!core.naomiChat.persona.prompt);
            settings.openPage(Nav.naomiChat);
            const editor = findChild(settings.contentItem, "naomiSystemPrompt");
            editor.insert(0, "Сохранено");
            const apply = button("Применить");
            apply.click();
            tryVerify(() => core.naomiChat.persona.prompt === "Сохранено" && !settings.dirty());
            editor.insert(editor.length, "x".repeat(16385));
            apply.click();
            tryVerify(() => !!core.errorMessage);
            verify(settings.dirty() && editor.length > 16384);
            compare(core.naomiChat.persona.prompt, "Сохранено");
            editor.clear();
            apply.click();
            tryVerify(() => !settings.dirty() && !core.naomiChat.persona.prompt);
            settings.close();
            tryCompare(settings, "visible", false);
        }
        function checkPrivacy() {
            settings.present(26);
            tryCompare(settings, "section", 26);
            const pane = findChild(settings.contentItem, "sharingPrivacy");
            const summary = findChild(settings.contentItem, "privacySummary");
            const control = find(pane, o => o.Accessible.name === "Скрывать историю буфера обмена" && !!o.click);
            core.setOption("privacy", {enabled:false});
            tryVerify(() => !control.enabled);
            verify(control.Accessible.checked);
            verify(control.parent.opacity < 1);
            verify(summary.text.includes("выключено"));
            core.setOption("privacy", {enabled:true, notifications:false, clipboard:false, calendar:false, notes:false, naomi:false});
            tryCompare(summary, "text", "Не выбрано, что скрывать");
            compare(core.privacySummary, summary.text);
            core.setOption("privacy", {notifications:true, clipboard:true, calendar:true, notes:true, naomi:true});
            tryVerify(() => core.privacyConfigured);
            if (core.umbriel) compare(summary.text,"Выбранные данные скрыты на всех экранах");
            const history = findChild(settings.contentItem, "recordClipboard");
            history.edited(true);
            tryVerify(() => history.current);
            const confirm = findChild(settings.contentItem, "confirmStopClipboard");
            history.edited(false);
            verify(confirm.visible);
            findChild(settings.contentItem, "cancelStopClipboard").click();
            verify(!confirm.visible && history.current);
            history.edited(false);
            confirm.click();
            tryVerify(() => !history.current);
            settings.close();
            tryCompare(settings, "visible", false);
        }
        function checkPage() {
            tryCompare(core, "ready", true);
            compare(Nav.pages[0][3], "StylePage");
            compare(Nav.pages[16][3], "NetworkPage");
            const list = findChild(settings.contentItem,"sectionList");
            const search = findChild(settings.contentItem,"settingsSearch");
            const account = findChild(settings.contentItem,"accountButton");
            const active = findChild(settings.contentItem,"categoryIndicator");
            settings.present();
            tryCompare(settings, "section", Nav.home);
            tryVerify(() => !!button("Светлая"));
            verify(!list.visible && search.visible && active.visible);
            compare(settings.recent.length, 0);
            verify(!find(settings.contentItem, o => o.text === "Недавние"));
            verify(!settings.results.length);
            if (Quickshell.env("XDG_CURRENT_DESKTOP") === "Umbriel") {
                verify(core.umbriel);
                checkUmbriel(search);
                console.log("HOME_PASS Umbriel");
                return;
            }
            const rail = findChild(settings.contentItem,"settingsRail");
            const logo = findChild(rail, "settingsLogo");
            verify(logo.visible && logo.width <= rail.compactWidth);
            compare(logo.animating, !Tokens.reducedMotion);
            tryCompare(rail, "width", rail.fullWidth);
            compare(active.height,44);
            const homeButton=findChild(settings.contentItem,"category-0");
            tryVerify(() => homeButton.y > 0);
            const initialY=homeButton.mapToItem(active.parent,0,0).y;
            tryCompare(active,"y",initialY);
            account.click();
            tryCompare(settings,"section",Nav.account);
            tryCompare(active,"y",account.mapToItem(active.parent,0,0).y);
            verify(!!button("Изменить пароль"));
            tryCompare(rail, "width", rail.fullWidth);
            core.openSettingField(28,"",-1);
            tryCompare(rail,"width",rail.compactWidth);
            tryVerify(() => !!find(settings.contentItem, obj => obj.objectName === "aiUsageInterval"));
            account.click();
            tryCompare(rail,"width",rail.fullWidth);
            verify(!list.visible && search.visible);
            search.text = "учётная запись";
            verify(list.visible && !settings.results.length);
            search.clear();
            verify(!list.visible);
            settings.close();
            tryCompare(settings,"visible",false);
            verify(!logo.animating);
            core.openSettings();
            tryCompare(settings,"section",Nav.home);
            tryVerify(() => !!button("Светлая"));
            tryCompare(active,"y",initialY);
            keyClick(Qt.Key_F,Qt.ControlModifier);
            tryVerify(() => search.activeFocus);
            search.text="Обновления";
            tryVerify(() => list.visible && settings.results[0]?.[0]===23);
            keyClick(Qt.Key_Escape);
            tryVerify(() => !list.visible);
            const system=findChild(settings.contentItem,"category-" + Nav.category(23));
            core.setOption("motion",0);
            tryVerify(() => core.preferences.motion===0);
            verify(!logo.animating);
            system.click();
            compare(active.y,system.mapToItem(active.parent,0,0).y);
            compare(list.opacity,1);
            compare(rail.width,rail.compactWidth);
            core.setOption("motion",100);
            tryVerify(() => core.preferences.motion===100);
            compare(logo.animating, !Tokens.reducedMotion);
            tryVerify(() => list.visible && !!button("Обновления") && !!button("Диагностика"));
            settings.movePage(1);
            compare(settings.section, Nav.activity);
            settings.movePage(1);
            compare(settings.section,19);
            core.openSettings();
            tryCompare(settings,"section",Nav.home);
            tryVerify(() => !!button("Светлая"));
            const picture = () => find(settings.contentItem, obj => obj.objectName === "homeWallpaper");
            tryVerify(() => picture()?.status === Image.Ready);
            const path = Quickshell.env("HOME") + "/Вечер #1 %.png";
            core.send({v:1,op:"set",key:"wallpapers",value:{"*":path}});
            tryVerify(() => picture()?.source.toString().includes("%23") && picture().status === Image.Ready);
            tryVerify(() => !!core.account.avatar.toString());
            if (Quickshell.env("HOSHIRA_HOME_SHOT")) {
                settings.width=1114;
                settings.height=788;
            }
            wait(280);
            if (Quickshell.env("HOSHIRA_HOME_SHOT"))
                grabImage(settings.contentItem).save(Quickshell.env("HOSHIRA_HOME_SHOT"));
            verify(button("Тёмная").Accessible.checkable);
            compare(button("Тёмная").Accessible.checked, !Tokens.light);
            compare(button("Светлая").Accessible.checked, Tokens.light);
            button("Светлая").click();
            tryVerify(() => core.preferences.theme === "light");
            button("Акцент #8bd3ff").click();
            tryVerify(() => core.preferences.accent === "#8bd3ff");
            core.send({v:1,op:"set",key:"preferences",value:{auto_accent:true,auto_tint:true}});
            tryVerify(() => !!button("Из обоев"));
            verify(!button("Акцент #8bd3ff"));

            button("Из обоев").click();
            tryCompare(settings,"section",0);
            verify(core.preferences.auto_accent && core.preferences.auto_tint);
            compare(settings.stylePart,0);
            compare(Nav.order.concat(Nav.account).sort((a,b) => a-b).join(), Nav.pages.map((_,i)=>i).join());
            verify(!Nav.entries(Nav.category(8),false).some(row => row[0]===8));
            verify(Nav.entries(Nav.category(8),true).some(row => row[0]===8));
            const wallpaper = findChild(settings.contentItem,"styleWallpaper");
            tryVerify(() => wallpaper.status === Image.Ready && wallpaper.source.toString().includes("%23"));
            const dir=Quickshell.env("HOSHIRA_NAV_SHOTS");
            if (dir) {
                for (const [theme,w,h] of [["light",1240,860],["dark",1114,788],["dark",800,510]]) {
                    core.setOption("theme",theme);
                    tryVerify(() => core.preferences.theme===theme);
                    settings.width=w;
                    settings.height=h;
                    wait(450);
                    grabImage(settings.contentItem).save(dir+"/settings-"+theme+"-"+w+".png");
                }
            }
            settings.width=800;
            settings.height=510;
            for (const [label, part] of [["Моноширинный",1],["Размер текста",1],["Тема",0],["Непрозрачность фона",0]]) {
                search.text=label;
                compare(settings.results[0][1],label);
                search.accepted();
                compare(search.text,"");
                tryCompare(settings,"lastTarget",label);
                compare(settings.stylePart,part);
            }
            settings.movePage(1);
            compare(settings.stylePart,1);
            settings.movePage(-1);
            compare(settings.stylePart,0);
            findChild(settings.contentItem,"category-2").click();
            tryCompare(settings,"section",1);
            const applications = findChild(rail, "category-" + Nav.category(25));
            compare(applications.text, "Приложения");
            verify(Nav.category(25) !== Nav.category(3));
            for (const [section, keyword, group] of [[3,"CalDAV",3], [26,"Скриншотер",3], [21,"OCR",3],
                                                    [25,"лаунчер",25], [25,"Системный трей",25], [14,"Автозапуск",25],
                                                    [27,"Steam",25], [28,"OpenRouter",25], [28,"OpenCode",25]]) {
                if (section === 25) applications.click();
                const title = Nav.pages[section][0];
                tryVerify(() => !!button(title));
                button(title).click();
                tryCompare(settings,"section",section);
                compare(Nav.category(section),Nav.category(group));
                compare(Nav.find(keyword,false)[0][0],section);
            }
            for (const [id, section, label] of [[24,3,"Календарь CalDAV"],[10,25,"Панель задач"],[29,28,"OpenCode в острове"]]) {
                settings.openPage(id);
                tryCompare(settings,"section",section);
                tryCompare(settings,"lastTarget",label);
                verify(!button(Nav.pages[id][0]));
            }
            verify(Nav.category(30) !== Nav.category(25));
            compare(Nav.find("Naomi", false)[0][0], 30);
            const naomi = findChild(rail, "category-" + Nav.category(30));
            compare(naomi.text, "Наоми");
            naomi.click();
            tryCompare(settings, "section", 30);
            tryCompare(rail, "width", rail.compactWidth);
            verify(list.visible && search.visible && settings.results.length === 2);
            verify(!findChild(settings.contentItem, "naomiSystemPrompt"));
            compare(Nav.find("История диалогов", false)[0][0], Nav.naomiChat);
            button("Общение").click();
            tryCompare(settings, "section", Nav.naomiChat);
            tryVerify(() => !!findChild(settings.contentItem, "naomiSystemPrompt"));
            button("Облик Наоми").click();
            tryCompare(settings, "section", 30);
            tryCompare(active, "y", naomi.mapToItem(active.parent,0,0).y);
            tryVerify(() => button("Карго")?.selected && !!button("Ирис") && button("Топ")?.selected && !!button("Майка"));
            verify(!Nav.find("Наоми курсор", false).length);
            verify(!Nav.find("Наоми взгляд", false).length);
            compare(Nav.find("Верх Наоми", false)[0][1], "Одежда");
            compare(Nav.find("Naomi топ", false)[0][1], "Одежда");
            compare(Nav.find("Наоми карго", false)[0][1], "Одежда");
            compare(Nav.find("Naomi iris", false)[0][1], "Одежда");
            if (dir) {
                for (const [theme,w,h,size] of [["dark",800,510,14],["light",1240,860,14],
                                                ["dark",800,510,17],["light",1240,860,17]]) {
                    core.send({v:1,op:"set",key:"preferences",value:{theme:theme,text_size:size,naomi_headphones:size === 17,naomi_ears:theme === "dark"}});
                    tryVerify(() => core.preferences.theme === theme && Tokens.body === size
                        && core.preferences.naomi_headphones === (size === 17) && core.preferences.naomi_ears === (theme === "dark"));
                    settings.width = w;
                    settings.height = h;
                    button("Карго").click();
                    tryVerify(() => !!button("Майка"));
                    const upper = size === 17 || theme === "light" ? "Майка" : "Топ";
                    button(upper).click();
                    tryVerify(() => button(upper)?.selected);
                    wait(250);
                    const suffix = theme + "-" + w + (size === 17 ? "-large" : "") + ".png";
                    grabImage(settings.contentItem).save(dir + "/naomi-" + suffix);
                    button("Ирис").click();
                    tryVerify(() => button("Ирис")?.selected && !button("Топ") && !button("Майка"));
                    wait(200);
                    grabImage(settings.contentItem).save(dir + "/naomi-iris-" + suffix);
                    button("Наоми 3D").click();
                    tryVerify(() => !!button("Eclipse") && !button("Ирис"));
                    settings.openPage(30, "Гардероб 3D");
                    tryCompare(settings, "lastTarget", "Гардероб 3D");
                    wait(200);
                    grabImage(settings.contentItem).save(dir + "/naomi-wardrobe-" + suffix);
                    button("Наоми 2,5D").click();
                    tryVerify(() => !!button("Ирис") && !button("Eclipse"));
                    settings.openPage(30, "На рабочем столе");
                    tryCompare(settings, "lastTarget", "На рабочем столе");
                }
                core.send({v:1,op:"set",key:"preferences",value:{naomi_base:true,text_size:14}});
                tryVerify(() => core.preferences.naomi_base && !button("Карго") && !button("Ирис"));
                wait(250);
                grabImage(settings.contentItem).save(dir+"/naomi-base.png");
                core.send({v:1,op:"set",key:"preferences",value:{naomi_base:false,naomi_headphones:false,naomi_ears:true}});
                tryVerify(() => button("Ирис")?.selected);
                button("Карго").click();
                tryVerify(() => button("Майка")?.selected);
            }
            for (const [query, target] of [["Наоми майка", "Одежда"], ["Наоми снять комплект", "Базовый образ"],
                                           ["Наоми ирис", "Одежда"], ["Наоми музыка", "Наушники"],
                                           ["Наоми кошачьи уши", "Ушки"], ["Naomi Nova", "Гардероб 3D"],
                                           ["Наоми мята", "Акцент 3D"]]) {
                search.text = query;
                compare(settings.results[0][0], 30);
                compare(settings.results[0][1], target);
                search.accepted();
                tryCompare(settings, "lastTarget", target);
            }
            verify(button("Наоми 2,5D").selected && !button("Eclipse"));
            button("Наоми 3D").click();
            tryVerify(() => button("Наоми 3D").selected);
            settings.openPage(30, "Базовый образ");
            tryCompare(settings, "lastTarget", "Базовый образ");
            verify(button("Наоми 3D").selected && !button("Карго"));
            button("Наоми 2,5D").click();
            tryVerify(() => button("Наоми 2,5D").selected);
            findChild(settings.contentItem,"category-1").click();
            tryCompare(settings,"section",0);
            button("Шрифты и размеры").click();
            tryCompare(settings,"stylePart",1);
            tryVerify(() => findChild(settings.contentItem,"fontChoice-mono").visible);
            settings.openPage(Nav.home);
            tryVerify(() => !!button("Светлая"));
            const profile = findChild(settings.contentItem, "profileInfo");
            waitForRendering(profile);
            mouseClick(profile, 25, 30);
            mouseClick(profile, profile.width - 10, 30);
            compare(settings.section, Nav.home);
            for (const [label, target] of [["Раскладки",11],["Сеть",16],["Мониторы",4],["Обои",2],
                                           ["Звук",Nav.audio],["Уведомления",9],["Приватность",26]]) {
                settings.openPage(Nav.home);
                tryVerify(() => !!button("Светлая"));
                const action = find(settings.contentItem, obj => obj.text === label && !!obj.click && !obj.iconPath);
                verify(!!action);
                action.click();
                tryCompare(settings,"section",target);
            }
            settings.openPage(0, "", 1);
            settings.openPage(11, "", 1);
            settings.openPage(Nav.account);
            settings.openPage(Nav.home);
            compare(settings.recent.length, 3);
            compare(settings.recent.map(r => r.index).join(), "11,0,26");
            compare(findChild(settings.contentItem, "recent-1").text, "Шрифты и размеры");
            findChild(settings.contentItem, "recent-1").click();
            compare(settings.section, 0);
            compare(settings.stylePart, 1);
            findChild(settings.contentItem, "settingsBack").click();
            compare(settings.section, Nav.home);
            compare(settings.recent.map(r => r.index).join(), "0,11,26");
            findChild(settings.contentItem, "recent-1").click();
            compare(settings.section, 11);
            verify(button("Мышь").selected);
            settings.close();
            tryCompare(settings,"visible",false);
            compare(settings.recent.length, 0);
            checkBack(search);
            checkNaomiPrompt();
            checkPrivacy();
            console.log("HOME_PASS");
        }
    }
}
