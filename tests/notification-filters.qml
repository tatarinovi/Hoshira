import QtQuick
import Quickshell
import QtTest
import "services"
import "modules"

ShellRoot {
    CoreLink { id: core }
    Notices { id: notifications; link: core }
    Window {
        visible: true
        width: 382
        height: 428
        NotificationCenter {
            id: inbox
            anchors.fill: parent
            notices: notifications
        }
        Timer { interval: 100; running: true; onTriggered: test.runChecks() }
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
            function click(text) {
                const item = find(inbox, obj => obj.text === text && obj.click);
                verify(!!item, text);
                item.click();
            }
            function runChecks() {
                tryCompare(core, "ready", true);
                for (const [key, app, body] of [["a","Чат","Полёт на завтра"],["b","Чат","Полёт на пятницу"],
                                               ["c","Чат","Другой текст"],["d","Почта","Полёт"]])
                    core.send({v:1,op:"notify",key,app,icon:"org.telegram.desktop",summary:"Сборка",body});
                tryCompare(inbox, "count", 4);
                wait(100);
                const icon = find(inbox, obj => obj.objectName === "noticeGroupIcon");
                verify(!!icon);
                compare(icon.entry.icon, "org.telegram.desktop");
                if (Quickshell.iconPath("org.telegram.desktop", true)) tryCompare(icon, "status", Image.Ready);
                const field = find(inbox, obj => obj.placeholderText === "Поиск по уведомлениям");
                verify(!!field);
                field.text = "ПОЛЕТ сборка";
                tryCompare(inbox, "count", 3);
                click("Чат");
                tryCompare(inbox, "count", 2);
                click("Удалить найденные · Чат");
                compare(inbox.pendingRemoval.entries.length,2);
                click("Отмена");
                compare(inbox.total,4);
                click("Удалить найденные · Чат");
                core.send({v:1,op:"notify",key:"e",app:"Чат",summary:"Сборка",body:"Полёт сегодня"});
                tryCompare(inbox,"count",3);
                click("Удалить");
                tryCompare(inbox,"count",1);
                compare(inbox.groups[0].entries[0].key,"e");
                click("Удалить уведомление");
                tryCompare(inbox, "total", 2);
                compare(inbox.count, 0);
                verify(!!find(inbox, obj => obj.text === "Совпадений нет"));
                inbox.visible = false;
                inbox.visible = true;
                tryCompare(inbox, "count", 2);
                compare(field.text, "");
                compare(inbox.sender, "");
                click("Очистить все");
                tryCompare(inbox, "total", 0);
                const longBody = "Строка сообщения. ".repeat(32);
                core.send({v:1,op:"notify",key:"long",app:"Чат",summary:"Проверка",body:longBody});
                tryCompare(inbox, "count", 1);
                tryVerify(() => !!find(inbox, obj => obj.text === longBody));
                const preview = find(inbox, obj => obj.text === longBody);
                tryCompare(preview, "lineCount", 2);
                verify(preview.truncated);
                mouseClick(preview, 12, 8);
                tryVerify(() => preview.lineCount > 5 && !preview.truncated);
                console.log("NOTIFICATION_FILTERS_PASS");
                Qt.quit();
            }
        }
    }
}
