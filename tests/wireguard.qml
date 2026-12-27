import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"

ShellRoot {
    CoreLink { id: core }
    WireGuard { id: vpn; link: core }
    Throne { id: rawline }
    NGate { id: ng; executable: core.executable }
    Window {
        visible: true
        width: 650
        height: 720
        NetworkPage { id: network; width: parent.width; wireguard: vpn; throne: rawline; ngate: ng }
        Timer {
            interval: 100
            running: true
            onTriggered: {
                try { test.check(); } catch (e) { console.error(e.stack); }
                Qt.quit();
            }
        }
        TestCase {
            id: test
            when: false
            function check() {
                tryCompare(core, "ready", true);
                tryCompare(vpn, "busy", false);
                verify(vpn.available && vpn.canChoose && !vpn.canToggle);
                compare(vpn.profiles.length, 2);
                compare(vpn.profiles[0].name, "Demo: Test\\Lab");
                const uuid = vpn.profiles[0].uuid;
                vpn.choose(uuid);
                tryVerify(() => core.preferences.wireguard_uuid === uuid && vpn.canToggle);
                verify(!vpn.active);
                vpn.toggle();
                vpn.toggle();
                tryVerify(() => !vpn.busy && vpn.active);
                const home = Quickshell.env("HOME");
                vpn.importProfile(home + "/bad.conf");
                tryCompare(vpn, "busy", false);
                verify(!!vpn.error && vpn.active);
                vpn.importProfile(home + "/network # 1/wg0.conf");
                tryVerify(() => !vpn.busy && vpn.selectedName === "wg0");
                compare(vpn.profiles.length, 3);
                verify(!vpn.error && !vpn.active && vpn.profiles[0].active);
                vpn.choose(uuid);
                tryCompare(vpn, "active", true);
                vpn.toggle();
                tryCompare(vpn, "busy", false);
                verify(!vpn.available && !vpn.canToggle && !!vpn.error);
                tryCompare(rawline, "busy", false);
                verify(rawline.needsKey);
                const field = findChild(network, "rawlineKey");
                const save = findChild(network, "rawlineSave");
                compare(field.echoMode, TextInput.Password);
                field.text = "X".repeat(43);
                save.click();
                tryCompare(field, "text", "");
                tryVerify(() => !rawline.busy && rawline.available);
                const background = findChild(network,"rawlineBackground");
                const startup = findChild(network,"rawlineAutostart");
                verify(background.visible && startup.visible && startup.checkedState && background.checkedState);
                startup.click();
                tryCompare(rawline,"busy",false);
                verify(!startup.checkedState && background.checkedState && rawline.available);
                background.click();
                tryCompare(rawline,"busy",false);
                verify(!background.checkedState && !rawline.available && !rawline.error);
                startup.click();
                tryCompare(rawline,"busy",false);
                verify(startup.checkedState && !background.checkedState);
                background.click();
                tryCompare(rawline,"busy",false);
                verify(background.checkedState && rawline.available);
                console.log("WIREGUARD_PASS");
            }
        }
    }
}
