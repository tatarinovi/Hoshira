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
                console.log("NOTIFICATION_FILTERS_PASS");
                Qt.quit();
            }
        }
    }
}
