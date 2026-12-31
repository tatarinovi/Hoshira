import QtQuick
import QtTest
import Quickshell
import "settings"
import "design"
import "Fixture.js" as Fixture

ShellRoot {
    Window {
        id: win
        visible: true
        width: 570
        height: 860
        color: Tokens.panel

        QtObject {
            id: model
            property bool ready: false
            property bool busy: false
            property var draft: Fixture.root
            function read(obj, path, fallback) {
                const keys = typeof path === "string" ? path.split(".") : path;
                return keys.reduce((v,k) => v?.[k], obj) ?? fallback;
            }
            function merge(base, local) {
                if (!local || typeof local !== "object") return local ?? base;
                const obj = Object.assign({}, base);
                for (const key of Object.keys(local)) obj[key] = merge(base?.[key], local[key]);
                return obj;
            }
            function get(path, fallback) {
                if (fallback === undefined) throw Error("Нет значения по умолчанию");
                return merge(inherited(path, undefined), local(path, undefined)) ?? fallback;
            }
            function local(path, fallback) { return read(draft, path, fallback); }
            function inherited(path, fallback) { return read(Fixture.base, path, fallback); }
            function has(path) { return local(path, undefined) !== undefined; }
            function set(path, value) {
                if (!Array.isArray(path)) throw Error("Нужен путь из сегментов");
                const next = JSON.parse(JSON.stringify(draft));
                let obj = next;
                for (const k of path.slice(0,-1)) {
                    if (!obj[k]) obj[k] = {};
                    obj = obj[k];
                }
                const last = path[path.length-1];
                if (value === undefined) delete obj[last];
                else obj[last] = value;
                draft = next;
            }
            function reset(path) { set(path, undefined); }
        }
        UmbrielShortcuts {
            id: page
            width: parent.width
            source: model
            link: ({executable: "/tmp/test path/hoshira"})
            shortcutTarget: "Super+Q"
        }
        Timer {
            interval: 160
            running: true
            onTriggered: {
                try { test.check(); }
                catch (e) { console.error(e, e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function button(item, text) {
                if (!item.visible) return null;
                if (item.text === text && item.click) return item;
                for (const child of item.children) {
                    const found = button(child, text);
                    if (found) return found;
                }
                return null;
            }
            function click(text) {
                const b = button(page, text);
                verify(!!b && b.enabled, text + " · " + editor()?.issue);
                b.click();
            }
            function field(name) { return findChild(page, "umbriel" + name); }
            function editor() { return field("ShortcutEditor"); }
            function snapshot() { console.log("SHORTCUT_DRAFT " + JSON.stringify(model.draft)); }
            function shot(name) {
                const dir = Quickshell.env("HOSHIRA_SHORTCUT_SHOTS");
                wait(45);
                if (dir) grabImage(win.contentItem).save(dir + "/" + name + ".png");
            }
            function check() {
                const initial = JSON.stringify(Fixture.base);
                verify(!page.editing);
                model.ready = true;
                tryVerify(() => editor()?.entry.key === "Mod+Q");
                compare(page.entries.length, Object.keys(Fixture.base.keybinds).length + 3);
                verify(!button(page, "Удалить"));
                verify(!editor().repeating);
                field("Chord").text = "super+q";
                verify(!!editor().duplicate);
                field("Chord").text = "Mod+Q";
                shot("include");
                for (let i=0; i<page.catalog.length; i+=10)
                    console.log("SHORTCUT_CATALOG " + JSON.stringify(page.catalog.slice(i,i+10).map(a => a.action)));
                click("Действие");
                field("ChoiceSearch").text = "обзор окон";
                tryCompare(editor(), "choosing", true);
                compare(editor().results.length, 1);
                editor().choose(editor().results[0]);
                click("В черновик");
                compare(model.get(["keybinds","Mod+Q"],null).action,"overview-toggle spread");
                snapshot();
                shot("list");
                field("ShortcutSearch").text = "обзор окон";
                compare(page.matches.length,1);
                click("Из подключённых файлов");
                compare(page.matches.length,0);
                click("Локальные");
                compare(page.matches.length,1);
                click("Обзор окон");
                field("Chord").text = "Mod+q";
                verify(!!editor().duplicate);
                click("Вернуть исходное назначение");
                verify(!model.has(["keybinds","Mod+Q"]));
                compare(model.get(["keybinds","Mod+Q"],null).action,"window-close");
                page.shortcutTarget = "Mod+B";
                tryVerify(() => editor()?.entry.key === "Mod+B");
                field("Chord").text = "Shift+Super+escape";
                verify(!button(page,"В черновик").enabled && !!editor().duplicate);
                field("Chord").text = "Mod+WheelDown";
                verify(!!editor().issue);
                field("Chord").text = "Ctrl+Super+G";
                verify(editor().duplicate.global);
                field("Chord").text = "Mod+Shift+B";
                field("Cooldown").text = "3600001";
                verify(!button(page,"В черновик").enabled);
                field("Cooldown").text = "3600000";
                field("Repeat").edited(true);
                field("Locked").edited(true);
                shot("edit");
                click("В черновик");
                verify(!model.has(["keybinds","Mod+B"]));
                const bind = model.get(["keybinds","Mod+Shift+B"],null);
                compare(bind.release,"overview-close");
                verify(bind.repeat && bind.allow_when_locked && bind.cooldown_ms === 3600000);
                snapshot();
                page.shortcutTarget = "Mod+Shift+B";
                tryVerify(() => editor()?.entry.key === "Mod+Shift+B");
                click("Удалить");
                verify(!model.has(["keybinds","Mod+Shift+B"]));
                page.shortcutTarget = "submap[resize],Mod+Q";
                tryVerify(() => editor()?.entry.key === page.shortcutTarget);
                verify(!editor().duplicate);
                field("Cooldown").text = "120";
                click("В черновик");
                const layer = model.get(["keybinds",page.shortcutTarget],null);
                verify(!layer.action && layer.release === "submap reset" && layer.submap === "reset");
                snapshot();
                click("Добавить");
                click("Программа");
                field("ChoiceSearch").text = "Тестовая программа";
                tryVerify(() => editor().results.length === 1);
                editor().choose(editor().results[0]);
                field("Chord").text = "Mod+A";
                click("В черновик");
                const app = model.get(["keybinds","Mod+A"],null);
                compare(app.action,"spawn '/tmp/test path/hoshira' open-app org.example.Test --focus");
                verify(!app.repeat);
                verify(page.entries.some(row => row.name === "Открыть Тестовая программа"));
                snapshot();
                page.shortcutTarget = "Mod+A";
                tryVerify(() => editor()?.mode === 1);
                click("Отмена");
                click("Добавить");
                click("Команда");
                click("Записать");
                keyClick(Qt.Key_T, Qt.ControlModifier);
                compare(field("Chord").text, "Ctrl+T");
                click("Записать");
                keyClick(Qt.Key_Escape);
                verify(!editor().recording);
                compare(field("Chord").text, "Ctrl+T");
                field("Command").text = "printf '%s' 'hello world'";
                field("Chord").text = "Mod+Ctrl+WheelLeft";
                click("В черновик");
                compare(model.get(["keybinds","Mod+Ctrl+WheelLeft"],null).action,"spawn printf '%s' 'hello world'");
                snapshot();
                page.shortcutTarget = "Mod+Ctrl+G";
                tryVerify(() => editor()?.globalBinding);
                field("Chord").text = "";
                click("Отключить");
                compare(model.local(["global_shortcuts","org.example.App","toggle.overlay"],null),"");
                snapshot();
                click("Приложения");
                click("org.example.App · toggle.overlay");
                click("Вернуть исходное назначение");
                compare(model.get(["global_shortcuts","org.example.App","toggle.overlay"],null),"Mod+Ctrl+G");
                page.shortcutTarget = "XF86AudioMute";
                tryVerify(() => editor()?.entry.key === page.shortcutTarget);
                verify(editor().locked);
                field("Command").text = "printf 'private'";
                verify(!editor().locked);
                click("В черновик");
                verify(!model.get(["keybinds","XF86AudioMute"],null).allow_when_locked);
                snapshot();
                page.shortcutTarget = "Mod+Shift+Escape";
                tryVerify(() => editor()?.entry.key === page.shortcutTarget);
                verify(editor().inhibited);
                field("Cooldown").text = "240";
                click("В черновик");
                const inhibit = model.get(["keybinds","Mod+Shift+Escape"],null);
                verify(inhibit.allow_when_inhibited && !inhibit.repeat && inhibit.cooldown_ms === 240);
                snapshot();
                for (const [key, query, action] of [["Alt", "лупа двойное", "tap"], ["Mod+F8", "переключить лупу", "toggle"]]) {
                    click("Добавить");
                    field("ChoiceSearch").text = query;
                    tryVerify(() => editor().results.length === 1);
                    editor().choose(editor().results[0]);
                    field("Chord").text = key;
                    click("В черновик");
                    const lens = model.get(["keybinds",key],null);
                    compare(lens.action, "spawn '/tmp/test path/hoshira' magnifier " + action);
                    verify(!lens.repeat);
                    snapshot();
                }
                page.shortcutTarget = "Mod+F12";
                tryVerify(() => !!page.notice);
                verify(!page.editing);
                compare(JSON.stringify(Fixture.base),initial);
                console.log("SHORTCUT_PASS");
            }
        }
    }
}
