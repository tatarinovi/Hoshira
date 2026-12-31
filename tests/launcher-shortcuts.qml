pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "services"
import "services/LauncherTools.js" as Tools
import "settings"
import "modules/launcher"

ShellRoot {
    CoreLink { id: core }
    SettingsWindow {
        id: settings
        link: core
        indicators: StatusService {}
        section: 6
    }
    Window {
        visible: true
        width: 640
        height: 360
        QtObject {
            id: apps
            readonly property var link: core
            property bool recentOnly: true
            property bool pending: false
            property string query: ""
            property bool closed: false
            property var results: [{entry:{name:"Firefox", id:"firefox"}, icon:""}]
            property string launched: ""
            function launch(result) { launched = result.entry.id }
            function close() {closed = true}
        }
        Launcher { id: launcher; service: apps; atTop: true; anchors.fill: parent }
        Timer {
            interval: 120
            running: true
            onTriggered: {
                try { test.check() }
                catch(e) { console.error(e.stack) }
                Qt.quit()
            }
        }
        TestCase {
            id: test
            when: false
            function check() {
                const field = findChild(launcher, "launcherQuery");
                launcher.forceActiveFocus();
                tryCompare(field, "activeFocus", true);
                const appsBefore = apps.results;
                apps.results = [];
                const mode = findChild(launcher,"launcherMode");
                const all = findChild(launcher,"launcherAll");
                launcher.Window.window.width = 320;
                tryVerify(() => mode.visible && all.visible);
                compare(all.text,"Показать все приложения");
                field.text = "editor";
                compare(all.text,"Искать во всех приложениях");
                keyClick(Qt.Key_Tab);
                tryCompare(mode, "activeFocus", true);
                keyClick(Qt.Key_Return);
                verify(!apps.recentOnly && field.activeFocus && field.text === "editor");
                keyClick(Qt.Key_Tab,Qt.ControlModifier);
                verify(apps.recentOnly && all.visible);
                all.click();
                verify(!apps.recentOnly && field.activeFocus && field.text === "editor");
                launcher.Window.window.width = 640;
                mode.click();
                apps.results = [...appsBefore,{entry:{name:"Editor",id:"editor"},icon:""}];
                keyClick(Qt.Key_Down);
                keyClick(Qt.Key_Return);
                compare(apps.launched, "editor");
                apps.results = appsBefore;
                field.text = "ffx";
                compare(Tools.calculate("0,1+0.2").copy, "0.3");
                compare(Tools.calculate(" -(1+2) × 3 + 12 ÷ 4 ").copy, "-6");
                for (const invalid of ["", "()", "1 2", "3/0", "1..2", "99999999999999999", "Math.random()", "1;Qt.quit()"])
                    verify(!!Tools.calculate(invalid).error, invalid);
                field.text = "=2560/2";
                keyClick(Qt.Key_Return);
                tryVerify(() => Quickshell.clipboardText === "1280");
                apps.closed = false;
                field.text = "=1/0";
                keyClick(Qt.Key_Return);
                verify(!apps.closed);
                compare(Quickshell.clipboardText, "1280");
                field.text = ":лиса";
                compare(launcher.results[0].copy, "🦊");
                keyClick(Qt.Key_F1);
                keyClick(Qt.Key_F1);
                compare(field.text, ":лиса");
                const resultRow = () => findChild(launcher, "launcherResult0");
                tryVerify(() => !!resultRow());
                mouseClick(resultRow());
                tryVerify(() => Quickshell.clipboardText === "🦊");
                compare(apps.query, "ffx");
                apps.closed = false;
                field.text = "/герцовка";
                compare(launcher.results[0].target[1], "Частота");
                launcher.accept();
                tryCompare(settings, "section", 4);
                tryCompare(settings, "lastTarget", "Частота");
                compare(apps.query, "ffx");
                apps.closed = false;
                settings.hide();
                launcher.Window.window.requestActivate();
                field.forceActiveFocus();
                field.text = "ffx";
                mouseClick(findChild(launcher, "shortcutMode"));
                tryCompare(launcher,"shortcuts",true);
                tryVerify(() => launcher.results.length === 4);
                field.text = "super+v";
                compare(launcher.results.length, 1);
                field.text = "print";
                compare(launcher.results.length, 2);
                keyClick(Qt.Key_F1);
                compare(field.text, "ffx");
                verify(apps.recentOnly);
                compare(launcher.results[0].entry.name, "Firefox");
                keyClick(Qt.Key_F1);
                field.text = "запись";
                tryVerify(() => launcher.results.length === 1);
                compare(launcher.results[0].key, "Shift+Print");
                compare(apps.query, "ffx");
                keyClick(Qt.Key_Return);
                tryCompare(apps, "closed", true);
                tryVerify(() => findChild(settings.contentItem, "shortcutPage")?.editing === "Shift+Print");
                const page = findChild(settings.contentItem, "shortcutPage");
                compare(page.matches.length, 1);
                compare(page.matches[0].key, "Shift+Print");
                page.openRule("org.test.App");
                tryCompare(settings, "section", 12);
                const rules = () => findChild(settings.contentItem, "rulesPage");
                tryVerify(() => rules()?.creating && !rules()?.picking);
                compare(rules().values.app, "^org\\.test\\.App$");
                console.log("SHORTCUTS_PASS");
            }
        }
    }
}
