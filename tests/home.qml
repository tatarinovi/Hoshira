import QtQuick
import QtTest
import Quickshell
import "services"
import "settings"
import "settings/Navigation.js" as Nav
import "design"

ShellRoot {
    CoreLink { id: core }
    Binding { target: Tokens; property: "prefs"; value: core.preferences }
    SettingsWindow {
        id: settings
        link: core
        indicators: StatusService { link: core }
    }
    Timer {
        interval: 100
        running: true
        onTriggered: {
            try { test.checkPage() }
            catch (e) { console.error(e.stack) }
            Qt.quit()
        }
    }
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
        function button(label) {
            return find(settings.contentItem, obj => obj.text === label && !!obj.click && obj.enabled);
        }
        function checkPage() {
            tryCompare(core, "ready", true);
            compare(Nav.pages[0][3], "StylePage");
            compare(Nav.pages[16][3], "NetworkPage");
            settings.present();
            tryCompare(settings, "section", Nav.home);
            tryVerify(() => !!button("Светлая"));
            const picture = () => find(settings.contentItem, obj => obj.objectName === "homeWallpaper");
            tryVerify(() => picture()?.status === Image.Ready);
            const path = Quickshell.env("HOME") + "/Вечер #1 %.png";
            core.send({v:1,op:"set",key:"wallpapers",value:{"*":path}});
            tryVerify(() => picture()?.source.toString().includes("%23") && picture().status === Image.Ready);
            tryVerify(() => !!core.account.avatar.toString());
            wait(280);
            if (Quickshell.env("SORAE_HOME_SHOT"))
                grabImage(settings.contentItem).save(Quickshell.env("SORAE_HOME_SHOT"));
            button("Светлая").click();
            tryVerify(() => core.preferences.theme === "light");
            button("Акцент #8bd3ff").click();
            tryVerify(() => core.preferences.accent === "#8bd3ff");
            core.send({v:1,op:"set",key:"preferences",value:{auto_accent:true,auto_tint:true}});
            tryVerify(() => !!button("Из обоев"));
            verify(!button("Акцент #8bd3ff"));
            settings.width=800;
            settings.height=510;
            button("Из обоев").click();
            tryCompare(settings,"section",0);
            verify(core.preferences.auto_accent && core.preferences.auto_tint);
            settings.openPage(Nav.home);
            tryVerify(() => !!button("Светлая"));
            const profile = findChild(settings.contentItem, "profileInfo");
            mouseClick(profile, 25, 30);
            mouseClick(profile, profile.width - 10, 30);
            compare(settings.section, Nav.home);
            for (const [label, target] of [["Раскладки",11],["Сеть",16],["Мониторы",4]]) {
                settings.openPage(Nav.home);
                tryVerify(() => !!button("Светлая"));
                const action = find(settings.contentItem, obj => obj.text === label && !!obj.click && !obj.iconPath);
                verify(!!action);
                action.click();
                tryCompare(settings,"section",target);
            }
            core.openKeyboardSettings();
            tryCompare(settings,"section",11);
            core.openNetworkSettings();
            tryCompare(settings,"section",16);
            console.log("HOME_PASS");
        }
    }
}
