pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "modules"
import "services"
ShellRoot {
    Window {
        visible: true
        width: 400
        height: 230
        PhoneCards {
            id: cards
            property int opened: 0
            anchors.centerIn: parent
            width: 360
            anonymous: false
            phoneLink: PhoneLink { executable: Quickshell.env("HOME") + "/mock" }
            onOpenSettings: opened++
        }
        TestCase {
            id: checks
            when: false
            Timer { interval: 150; running: true; onTriggered: {
                try { checks.exercise(); } catch (e) { console.error(e.stack); Qt.exit(1); }
            } }
            function exercise() {
                if (Quickshell.env("HOSHIRA_OFF") === "1") {
                    wait(200);
                    compare(cards.count,0);
                    console.log("PHONE_OFF_PASS");
                    Qt.exit(0);
                    return;
                }
                tryCompare(cards, "count", 2);
                const online = cards.children[0], offline = cards.children[1];
                verify(findChild(online,"phonePing").visible); verify(findChild(online,"phoneRing").visible);
                compare(online.title, "Pixel");
                verify(online.status.includes("0 %"));
                verify(!findChild(offline,"phonePing").visible);
                verify(!findChild(offline,"phoneRing").visible);
                cards.anonymous = true;
                compare(online.title, "Телефон");
                mouseClick(findChild(online,"phoneDetails"));
                compare(cards.opened,1);
                mouseClick(findChild(online,"phonePing"));
                tryVerify(() => !online.phone.busy); verify(!online.phone.failed);
                mouseClick(findChild(online,"phoneRing"));
                tryVerify(() => !online.phone.busy); verify(!online.phone.failed);
                online.phone.restricted = false;
                verify(!findChild(online,"phoneRing").visible);
                online.phone.devices = [];
                tryCompare(cards,"count",0);
                console.log("PHONE_CARD_PASS");
                Qt.exit(0);
            }
        }
    }
}
