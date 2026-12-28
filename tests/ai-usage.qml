pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import Quickshell
import "services"
import "modules"
import "design"
import "settings"

ShellRoot {
    AiUsageService { id: usage; executable: Quickshell.env("HOME") + "/backend"; badgeVisible: false }
    Window {
        id: win
        visible: true
        width: 480
        height: 458
        Image { anchors.fill: parent; source: "assets/dusk.png"; fillMode: Image.PreserveAspectCrop }
        Glass {
            anchors.centerIn: parent
            width: 440
            height: 418
            AiUsageView {
                id: view
                anchors.fill: parent
                anchors.margins: 16
                service: usage
            }
        }
        AiUsageSettings {
            id: settings
            visible: false
            width: 460
            link: CoreLink {}
        }
        Timer { interval: 100; running: true; onTriggered: test.runChecks() }
        TestCase {
            id: test
            when: false
            function capture(name) {
                const dir = Quickshell.env("SORAE_TEST_SHOTS");
                wait(100);
                if (!dir) return;
                let ok = false;
                win.contentItem.grabToImage(result => {ok = result.saveToFile(dir + "/" + name + ".png");});
                tryVerify(() => ok);
            }
            function runChecks() {
                compare(usage.percent, "");
                usage.minutes = 0;
                usage.badgeVisible = true;
                usage.openMenus = 1;
                wait(50);
                compare(usage.busy, false);
                compare(usage.codex, null);
                usage.openMenus = 0;
                usage.minutes = 1;
                compare(usage.interval, 60000);
                tryCompare(usage, "busy", true);
                usage.refresh(false);
                tryCompare(usage, "busy", false);
                compare(usage.percent, "68%");
                compare(view.windows.length, 2);
                compare(view.limited, true);
                capture("usage");
                usage.refresh(false);
                compare(usage.busy, false);
                usage.refresh(true, true);
                tryCompare(usage, "busy", true);
                tryCompare(usage, "busy", false);
                compare(usage.percent, "43%");
                compare(view.windows.length, 1);
                compare(usage.openrouter.remaining, 31.4);
                usage.openrouter = {daily: 1, weekly: 2, monthly: 3};
                compare(view.limited, false);
                capture("unlimited");
                usage.openrouter = {error: "Укажите ключ OpenRouter в настройках"};
                usage.codex = {error: "Войдите в Codex CLI"};
                compare(usage.percent, "");
                capture("error");
                usage.refresh(true);
                tryCompare(usage, "percent", "68%");
                tryCompare(usage, "busy", false);
                compare(usage.percent, "68%");
                settings.visible = true;
                tryCompare(settings.link, "ready", true);
                const frequency = findChild(settings,"aiUsageInterval");
                compare(frequency.current,5);
                frequency.chosen(15);
                tryCompare(frequency,"current",15);
                const badge = findChild(settings,"aiUsagePercent");
                badge.click();
                tryCompare(settings.link,"aiUsagePercent",false);
                const field = findChild(settings,"openRouterKey");
                field.text = "test-only";
                field.accepted();
                tryCompare(field, "text", "");
                tryCompare(field, "enabled", true);
                console.log("AI_USAGE_PASS");
                Qt.quit();
            }
        }
    }
}
