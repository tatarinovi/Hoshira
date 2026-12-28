import QtQuick
import QtTest
import Quickshell
import "settings"
import "services"
import "design"

ShellRoot {
    CoreLink {
        id: core
        executable: Quickshell.env("HOME")+"/backend"
        ready: true
        coreApi: requiredApi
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
                verify(!service.canUpgrade("sorae"));
                check();
                verify(!service.aur && !service.canUpgrade("all"));
                verify(service.canUpgrade("system") && service.canUpgrade("sorae"));
                const shot = Quickshell.env("SORAE_TEST_SHOTS");
                if (shot) {
                    wait(150);
                    let done = false;
                    win.contentItem.grabToImage(r => done = r.saveToFile(shot+"/updates.png"));
                    tryVerify(() => done);
                }
                click("showAll-pacman");
                click("showAll-pacman");
                click("upgradeSorae");
                click("cancelUpgrade");
                verify(!service.note);
                click("upgradeSorae");
                click("confirmUpgrade");
                tryVerify(() => service.canUpgrade("system") && service.note.includes("завершено"));
                click("upgradeSystem");
                click("confirmUpgrade");
                tryVerify(() => service.canUpgrade("system") && service.note.includes("завершено"));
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
                tryVerify(() => service.canUpgrade("all") && service.note.includes("завершено"));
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
