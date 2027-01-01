import QtQuick
import QtTest
import "theme"
Window {
    id: screen
    width: 1440; height: 900
    visible: true
    property QtObject sddm: QtObject {
        readonly property bool canPowerOff: true
        property bool canReboot: false
        property int restarts: 0
        property int shutdowns: 0
        function powerOff() { shutdowns++; }
        function reboot() { restarts++; }
        property int count: 0
        signal loginFailed()
        function login(name, value, session) {
            if (name === "demo" && value === "a" && session === 1) count++;
            loginFailed();
        }
    }
    property ListModel userModel: ListModel {
        property string lastUser: ""
        ListElement { name: "demo" }
        ListElement { name: "another" }
    }
    property QtObject keyboard: QtObject { property var layouts: [{shortName:"ru"}]; property int currentLayout: 0 }
    property ListModel sessionModel: ListModel {
        property int lastIndex: 0
        ListElement { name: "Niri" }
        ListElement { name: "Plasma (Wayland)" }
    }
    Main { id: login; anchors.fill: parent }
    Item { id: relay }
    TestCase {
        id: test
        when: false
        function exercise() {
            const form = login.children.find(o => o.username !== undefined);
            tryVerify(() => form.accent.toString() === "#548721" && form.tint.toString() === "#233265");
            if (Qt.application.arguments.length > 2) {
                let saved = false;
                const target = Qt.application.arguments[Qt.application.arguments.length-1];
                if (target.endsWith(".png")) {
                    verify(login.grabToImage(image => { saved = image.saveToFile(target); }));
                    tryVerify(() => saved);
                }
            }
            compare(form.username, "demo");
            verify(form.unit >= 0.74 && form.unit <= 1.04);
            screen.userModel.lastUser = "another";
            compare(form.username, "another");
            screen.userModel.lastUser = "";
            compare(form.username, "demo");
            verify(form.activeFocus);
            const selector = findChild(login, "sessionSelector");
            compare(selector.displayText, "Niri");
            keyClick(Qt.Key_A);
            mouseClick(selector);
            tryVerify(() => selector.popup.opened);
            verify(selector.popup.y + selector.popup.height < 0);
            const file = Qt.application.arguments[Qt.application.arguments.length - 1];
            if (file.endsWith(".png")) {
                let saved = false;
                verify(screen.contentItem.grabToImage(image => { saved = image.saveToFile(file.slice(0,-4) + "-menu.png"); }));
                tryVerify(() => saved);
            }
            mouseClick(selector.popup.contentItem.itemAtIndex(1));
            tryVerify(() => !selector.popup.visible);
            compare(selector.currentIndex, 1);
            mouseClick(selector);
            tryVerify(() => selector.popup.opened);
            keyClick(Qt.Key_Up);
            compare(selector.highlightedIndex, 0);
            keyClick(Qt.Key_Escape);
            tryVerify(() => !selector.popup.visible);
            compare(selector.currentIndex, 1);
            tryVerify(() => form.activeFocus);
            keyClick(Qt.Key_Return);
            compare(screen.sddm.count, 1);
            verify(!form.busy && !!form.statusText);
            keyClick(Qt.Key_Return);
            compare(screen.sddm.count, 1);
            const button = findChild(login, "powerButton");
            const menu = findChild(login, "powerMenu");
            mouseClick(button);
            tryVerify(() => menu.opened);
            compare(menu.currentIndex, 1);
            verify(!menu.itemAt(0).enabled && menu.itemAt(1).activeFocus);
            keyClick(Qt.Key_Escape);
            tryVerify(() => !menu.visible && form.activeFocus);
            compare(screen.sddm.shutdowns, 0);
            screen.sddm.canReboot = true;
            button.forceActiveFocus(Qt.TabFocusReason);
            keyClick(Qt.Key_Return);
            tryVerify(() => menu.opened);
            compare(menu.currentIndex, 0);
            if (file.endsWith(".png")) {
                let saved = false;
                verify(screen.contentItem.grabToImage(image => { saved = image.saveToFile(file.slice(0,-4) + "-power.png"); }));
                tryVerify(() => saved);
            }
            keyClick(Qt.Key_Down);
            compare(menu.currentIndex, 1);
            keyClick(Qt.Key_Return);
            tryCompare(screen.sddm, "shutdowns", 1);
            tryVerify(() => !menu.visible);
            mouseClick(button);
            tryVerify(() => menu.opened);
            keyClick(Qt.Key_Return);
            tryCompare(screen.sddm, "restarts", 1);
            tryVerify(() => !menu.visible);
            form.forwardKeysFrom(relay);
            relay.forceActiveFocus();
            keyClick(Qt.Key_A);
            keyClick(Qt.Key_Return);
            compare(screen.sddm.count, 2);
            console.warn("SDDM_PASS");
            Qt.exit(47);
        }
    }
    Timer { interval: 420; running: true; onTriggered: { try { test.exercise(); } catch(e) { console.error(e.stack);Qt.exit(1); } } }
}
