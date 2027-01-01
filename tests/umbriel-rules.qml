import QtQuick
import QtTest
import Quickshell
import "settings"

ShellRoot {
    QtObject {
        id: mock
        property bool ready: false
        property bool busy: false
        property var vendor: [{match:{title:"^pip$"},default_floating:true}]
        property var original: [{match:{app_id:"^org\\.test$",custom:2},default_position:{x:1,y:2,custom:3},custom:[4]}]
        property var rows: original
        function has(path) { return rows !== null }
        function local(path, fallback) { return rows ?? fallback }
        function inherited(path, fallback) { return vendor }
        function set(path,value) {
            if (path !== "window_rule" || !Array.isArray(value)) throw Error("Неверный путь")
            rows = value
        }
        function reset(path) {
            if (path !== "window_rule") throw Error("Неверный сброс")
            rows = null
        }
    }
    Window {
        id: frame
        width: 620
        height: 900
        visible: true
        UmbrielWindowRules {
            id: page
            width: parent.width
            source: mock
            link: ({desktop:{windows:[{app_id:"org.music+",title:"A [B]"}]}})
            ruleTarget: "org.game"
        }
        Timer {
            interval: 60
            running: true
            onTriggered: {
                try { test.exercise(); console.log("UMBRIEL_RULES_PASS"); }
                catch (e) { console.error(e, e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function find(item, check) {
                if (!item.visible) return null;
                if (check(item)) return item;
                for (const child of item.children) {
                    const found = find(child,check);
                    if (found) return found;
                }
                return null;
            }
            function click(label) {
                const item = find(page, o => !!o.click && (o.text === label || o.Accessible.name === label));
                if (!item || !item.enabled) throw Error(label);
                item.click();
                wait(5);
            }
            function edit(path, value) {
                const field = find(page,o => o.objectName === path);
                if (!field) throw Error(path);
                field.forceActiveFocus();
                field.text = value;
                field.textEdited();
                wait(5);
            }
            function exercise() {
                const original = JSON.stringify(mock.original);
                mock.ready = true;
                tryVerify(() => page.creating);
                compare(page.app,"org.game");
                compare(mock.rows.length,1);
                click("Игра");
                click("Добавить в список");
                compare(mock.rows.length,2);
                compare(mock.rows[1].match.app_id,"^org\\.game$");
                compare(mock.rows[1].default_fullscreen,true);
                click("Плавающее окно · Нет");
                compare(mock.rows[1].default_floating,false);
                click("Сбросить — Плавающее окно");
                verify(!("default_floating" in mock.rows[1]));
                edit("default_workspace","3");
                compare(mock.rows[1].default_workspace,3);
                click("Условия");
                click("Открытые окна  ·  1");
                click("С заголовком");
                compare(mock.rows[1].match.app_id,"^org\\.music\\+$");
                compare(mock.rows[1].match.title,"^A \\[B\\]$");
                click("Исключить · Заголовок");
                const exclude = new RegExp(mock.rows[1].match.title);
                verify(!exclude.test("A [B]") && exclude.test("A [C]"));
                click("Ещё одно условие · ID приложения");
                edit("match.app_id.1","^other$");
                compare(mock.rows[1].match.app_id,["^org\\.music\\+$","^other$"]);
                click("Раскладка · Стопка");
                click("Раскладка · Прокрутка");
                compare(mock.rows[1].match.layout,["stacking","scrolling"]);
                click("Размер и позиция");
                edit("default_position.y","-30");
                compare(mock.rows[1].default_position,{x:0,y:-30});
                click("Оформление");
                edit("opacity","0,65");
                compare(mock.rows[1].opacity,0.65);
                edit("opacity","2");
                compare(mock.rows[1].opacity,0.65);
                click("Поведение");
                click("HDR · Авто");
                compare(mock.rows[1].hdr,"auto");
                click("Tearing");
                click("Разрешить tearing · Да");
                compare(mock.rows[1].tearing,true);
                click("Разрешить tearing · Нет");
                compare(mock.rows[1].tearing,false);
                click("Сбросить — Разрешить tearing");
                verify(!("tearing" in mock.rows[1]));
                compare(mock.rows[1].hdr,"auto");
                click("Заголовок");
                click("Кнопки · Закрыть");
                compare(mock.rows[1].title_bar_buttons,["close"]);
                click("Цвета заголовка");
                edit("title_bar_close","#123456");
                compare(mock.rows[1].title_bar_close,"#123456");
                click("Выше в списке");
                compare(mock.rows[0].hdr,"auto");
                click("Удалить правило");
                click("Удалить?");
                compare(mock.rows.length,1);
                click("org.test  ·  custom");
                edit("match.title.0","Test");
                click("Размер и позиция");
                edit("default_position.x","8");
                compare(mock.rows[0].default_position,{x:8,y:2,custom:3});
                compare(mock.rows[0].match.custom,2);
                compare(mock.rows[0].custom,[4]);
                compare(JSON.stringify(mock.original),original);
                click("Удалить правило");
                click("Удалить?");
                compare(mock.rows,null);
                click("Заголовок · pip");
                click("Дополнить в основном файле");
                compare(mock.rows,[{match:{title:"^pip$"}}]);
                click("Условия");
                edit("match.title.0","changed");
                compare(mock.vendor[0].match.title,"^pip$");
                mock.rows = [];
                wait(10);
                click("Вернуть подключённые правила");
                compare(mock.rows,null);
                mock.rows = [{match:{app_id:"^org\\.test$"}}];
                page.ruleTarget = "org.test";
                tryCompare(page,"editing",0);
                frame.width = 420;
                wait(30);
                verify(page.implicitHeight > 100);
            }
        }
    }
}
