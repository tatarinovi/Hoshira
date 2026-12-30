pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "services"
import "modules"
import "settings"
import "design"

ShellRoot {
    CoreLink { id: core }
    Notices { id: service; link: core }
    Window {
        id: win
        visible: true
        property bool settings: false
        width: settings ? 732 : 454
        height: Math.ceil(settings ? alerts.implicitHeight + 40 : Math.max(240, inbox.implicitHeight + 72))
        color: Tokens.panel
        Rectangle { anchors.fill: parent; color: Tokens.panel }
        Image {
            visible: !win.settings
            anchors.fill: parent
            source: "assets/dusk.png"
            fillMode: Image.PreserveAspectCrop
        }
        Glass {
            visible: !win.settings
            anchors.fill: parent
            anchors.margins: 20
            NotificationCenter {
                id: inbox
                anchors.fill: parent
                anchors.margins: 16
                notices: service
            }
        }
        Alerts {
            id: alerts
            link: core
            visible: win.settings
            x: 20
            y: 20
            width: win.width - 40
        }
        Timer {
            interval: 100
            running: true
            onTriggered: test.runChecks()
        }
        TestCase {
            id: test
            when: false
            function capture(name) {
                const dir = Quickshell.env("HOSHIRA_TEST_SHOTS");
                if (!dir) return;
                wait(160);
                let saved = false;
                win.contentItem.grabToImage(image => saved = image.saveToFile(dir + "/" + name + ".png"));
                tryVerify(() => saved);
            }
            function find(root, text) {
                if (!root.visible) return null;
                if (root.text === text && root.click && root.enabled) return root;
                for (const child of root.children) {
                    const found = find(child, text);
                    if (found) return found;
                }
                return null;
            }
            function click(name) {
                const target = find(inbox, name);
                verify(!!target, name);
                target.click();
            }
            function runChecks() {
                tryCompare(core, "ready", true);
                tryCompare(service, "own", true);
                tryCompare(inbox, "count", 0);
                tryCompare(service, "banner", "");
                for (const [key, app, icon, summary, body] of [
                    ["a","Почта","mail-unread","Билеты на поезд","Маршрут и посадочные талоны во вложении."],
                    ["b","Команда","system-users","Северный парк","Встречаемся у главного входа в 18:30."],
                    ["c","Команда","system-users","Вера","Я добавила фотографии в общий альбом."],
                    ["d","Календарь","view-calendar","Встреча с командой","Обсудить планы на следующую неделю."]
                ]) {
                    core.send({v:1, op:"notify", key, app, icon, summary, body});
                    wait(15);
                }
                tryCompare(inbox, "total", 4);
                click("Отложить уведомление");
                compare(inbox.snoozeKey, "d");
                capture("notification-center");
                click("Завтра в 09:00");
                tryCompare(inbox, "total", 3);
                tryCompare(inbox, "laterCount", 1);
                click("Отложенные · 1");
                tryCompare(inbox, "total", 1);
                capture("notification-snooze");
                click("Вернуть сейчас");
                tryCompare(inbox, "total", 4);
                compare(inbox.later, false);
                click("Тишина на…");
                click("1 час");
                tryCompare(service, "temporary", true);
                verify(service.quiet);
                compare(core.quiet, false);
                capture("notification-quiet");
                click("Завершить");
                tryCompare(service, "quiet", false);
                // Reminders contain text only and respect current privacy, game and sender policies.
                const sample = core.notices[0];
                core.sharing = true;
                service.remind(sample);
                compare(service.banner, "");
                core.sharing = false;
                core.gameActive = true;
                service.remind(sample);
                compare(service.banner, "");
                core.gameActive = false;
                const rules = {};
                rules[sample.app] = {history:true, banner:false, sound:false};
                core.setOption("notice_rules", rules);
                tryVerify(() => !!core.preferences.notice_rules[sample.app]);
                service.remind(sample);
                compare(service.banner, "");
                win.settings = true;
                alerts.selected = sample.app;
                capture("notification-settings");
                console.log("NOTIFICATION_CENTER_PASS");
                Qt.quit();
            }
        }
    }
}
