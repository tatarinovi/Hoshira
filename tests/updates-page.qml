import QtQuick
import QtTest
import Quickshell
import "settings"
import "services"
import "modules/island"
import "design"

ShellRoot {
    CoreLink {
        id: core
        executable: Quickshell.env("HOME")+"/backend"
        ready: true
        coreApi: requiredApi
    }
    WeatherService { id: weatherData; city: "" }
    FileShelf { id: files }
    Window {
        visible: true
        width: 402; height: 92
        color: Tokens.panel
        DynamicIsland {
            id: island
            x: 25; y: 25
            packageProgress: core.updates.progress
            onOpenUpdates: win.show()
            shelf: files
            weather: weatherData
            availableWidth: 680; availableHeight: 422; compactLimit: 352
            outputName: "TEST"
            atTop: true
            timeText: "10:30"
            now: new Date()
            online: core.ready
            errorMessage: ""
            searching: false
            launcher: null
            media: QtObject {
                signal beat(real strength)
                property real cpu: 0
                property var players: []
                property real position: 0
                property bool controlsVisible: false
                property bool playing: false
                property string currentLine: ""
                property real lineProgress: 0
                property bool monitoring: false
                property real energy: 0
            }
        }
    }
    Window {
        id: win
        visible: true
        width: 734
        height: 780
        color: Tokens.panel
        Updates {
            id: page
            link: core
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 15
        }
        Timer { interval: 230; running: true; onTriggered: test.runChecks() }
        TestCase {
            id: test
            when: false
            readonly property var service: core.updates
            function click(name) {
                const target = findChild(win.contentItem,name);
                console.log(name);
                verify(!!target);
                tryVerify(() => target.visible && target.enabled);
                wait(36);
                mouseClick(target);
            }
            function check() {
                service.check();
                tryCompare(service,"busy",false);
                verify(!service.issue);
            }
            function runChecks() {
                tryVerify(() => !!service.sources.pacman && !service.busy);
                verify(!service.canUpgrade("system"));
                verify(!service.canUpgrade("hoshira"));
                check();
                verify(!service.aur && !service.canUpgrade("all"));
                verify(service.canUpgrade("system") && service.canUpgrade("hoshira"));
                const shot = Quickshell.env("HOSHIRA_TEST_SHOTS");
                if (shot) {
                    wait(150);
                    let done = false;
                    win.contentItem.grabToImage(r => done = r.saveToFile(shot+"/updates.png"));
                    tryVerify(() => done);
                }
                click("showAll-pacman");
                click("showAll-pacman");
                click("upgradeHoshira");
                click("cancelUpgrade");
                verify(!service.note);
                click("upgradeHoshira");
                click("confirmUpgrade");
                tryVerify(() => service.canUpgrade("system") && service.note.includes("завершено"));
                const card = findChild(page,"packageProgress");
                const counter = findChild(page,"upgradeCount");
                const phase = findChild(page,"upgradePhase");
                const pkg = findChild(page,"upgradePackage");
                const fill = findChild(page,"upgradeFill");
                const indicator = findChild(island,"islandActivity");
                const count = findChild(indicator,"activityValue");
                const stage = findChild(indicator,"activityPhase");
                verify(!card.visible && !indicator.visible);
                click("upgradeSystem");
                click("confirmUpgrade");
                tryVerify(() => card.visible && phase.text.includes("polkit"));
                verify(!counter.visible && !service.canUpgrade("system"));
                tryCompare(phase,"text","Загрузка пакетов");
                compare(pkg.text,"linux-cachyos");
                compare(counter.text,"2 из 8");
                tryCompare(fill,"portion",0.25);
                if (shot) {
                    let done = false;
                    win.contentItem.grabToImage(r => done = r.saveToFile(shot+"/progress.png"));
                    tryVerify(() => done);
                }
                win.hide();
                tryVerify(() => indicator.visible && !win.visible);
                compare(count.text,"2/8");
                compare(stage.text,"Загрузка");
                if (shot) {
                    let done = false;
                    island.grabToImage(r => done = r.saveToFile(shot+"/island.png"));
                    tryVerify(() => done);
                }
                tryCompare(count,"text","81%");
                mouseClick(indicator);
                tryVerify(() => win.visible);
                tryCompare(counter,"text","81%");
                tryCompare(fill,"portion",0.81);
                tryCompare(phase,"text","Установка пакетов");
                verify(!counter.visible && !fill.visible && !pkg.text);
                compare(count.text, "");
                compare(stage.text, "Установка");
                tryVerify(() => service.canUpgrade("system") && service.note.includes("завершено"));
                verify(!card.visible && !indicator.visible);
                core.preferences = {update_aur:true, update_interval_hours:6};
                check();
                verify(service.canUpgrade("all"));
                click("group-aur");
                click("upgradeSystem");
                const popup = findChild(page,"upgradeReview");
                compare(popup.target,"all");
                const confirm = findChild(page,"confirmUpgrade");
                verify(!confirm.enabled);
                service.upgrade("all");
                verify(!service.busy);
                const consent = findChild(page,"allowAurBuilds");
                consent.edited(true);
                verify(confirm.enabled);
                popup.target = "system";
                popup.target = "all";
                verify(!confirm.enabled);
                consent.edited(true);
                click("confirmUpgrade");
                tryCompare(phase,"text","Сборка пакетов AUR");
                compare(pkg.text,"aur-package-1");
                compare(stage.text, "Сборка AUR");
                verify(!counter.visible);
                tryVerify(() => service.canUpgrade("all") && service.note.includes("завершено"));
                verify(!card.visible && !indicator.visible);
                tryVerify(() => service.sources.pacman?.state === "error",4000);
                verify(!service.canUpgrade("system") && !service.canUpgrade("all"));
                core.preferences = {update_interval_hours:0, update_aur:false};
                verify(!service.schedule && !service.canUpgrade("all"));
                console.log("UPDATES_PAGE_PASS");
                Qt.quit();
            }
        }
    }
}
